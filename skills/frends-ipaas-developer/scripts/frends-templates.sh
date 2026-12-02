#!/usr/bin/env bash
# Work with Process Templates via the Frends Platform API.
# The MCP server has no template tools; this script is the route for templates.
#
# Subcommands:
#   list   [--name <substring>] [--type All|ProcessTemplatesOnly|SubprocessTemplatesOnly] [--deleted] [--raw]
#              Deleted templates stay in the API's list with isDeleted true (a soft delete, seen on
#              6.4.0.1164); list hides them unless --deleted.
#              GET  /api/v1/process-templates
#   export --ids <templateId,...> [--out <file>]
#              GET  /api/v1/process-templates/export?templateIds=..
#   create-process --id <templateId> --name "<process name>" [--description "<text>"]
#                  [--variables '<json array of ProcessVariable>']
#              POST /api/v1/process-templates/{templateId}/create-process
#   create --process-id <processVersionId> --name "<template name>" [--description "<text>"]
#          [--major N --minor N] [--template-tags a,b] [--process-tags a,b] [--link]
#              POST /api/v1/process-templates   (a new template from a Process version)
#   update --guid <templateGuid> --process-id <processVersionId> --name "<template name>"
#          [--description "<text>"] [--major N --minor N] [--template-tags a,b] [--process-tags a,b] [--link]
#              PUT  /api/v1/process-templates   (a new template version from a Process version)
#   delete --ids <templateId,...> --confirm
#              DELETE /api/v1/process-templates?templateIds=..  (without --confirm: shows what it would delete)
#   update-processes --id <templateId> --process-ids <id,...>
#              PUT  /api/v1/process-templates/{templateId}/update-processes
#
# --process-id is the Process version id (`id` in frends-process-list.sh --raw), so the Process
# must be promoted first: a draft has no version id. --link links that Process to the template.
# create-process, create, update, update-processes and delete change the tenant: run them only on the
# person's confirmation.
# A template is portable when its configuration is in Process Variables (#var) rather
# than Environment Variables (#env); see references/process-file-format/templates-and-imports.md.
# STATUS: checked against the 6.3.2 and 6.4.0.1164 OpenAPI documents. list, create and export
# confirmed live on 6.4.0.1164 (2026-12-02): create returns {"data": <templateId>} and the template
# is listed as v0.1 under the Process's name. update, update-processes and create-process not yet run;
# delete confirmed live on 6.4.0.1164: a soft delete, the record stays with isDeleted true. Confirmed live on 6.3.2.5468
# (frends-smoke-test.sh, frends-write-test.sh): list. export and create-process not yet run: the
# test tenant still had no Process Template on 2026-10-09.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/frends-common.sh"

CMD="${1:-}"; shift || true
NAME="" TYPE="" IDS="" ID="" OUT="" DESC="" VARS="null" RAW="false"
CONFIRM="false" DELETED="false" PID="" TGUID="" MAJOR="" MINOR="" TTAGS="" PTAGS="" LINK="false" PIDS=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) NAME="$2"; shift 2;;
    --type) TYPE="$2"; shift 2;;
    --ids) IDS="$2"; shift 2;;
    --id) ID="$2"; shift 2;;
    --out) OUT="$2"; shift 2;;
    --description) DESC="$2"; shift 2;;
    --variables) VARS="$2"; shift 2;;
    --raw) RAW="true"; shift;;
    --process-id) PID="$2"; shift 2;;
    --process-ids) PIDS="$2"; shift 2;;
    --guid) TGUID="$2"; shift 2;;
    --major) MAJOR="$2"; shift 2;;
    --minor) MINOR="$2"; shift 2;;
    --template-tags) TTAGS="$2"; shift 2;;
    --process-tags) PTAGS="$2"; shift 2;;
    --link) LINK="true"; shift;;
    --confirm) CONFIRM="true"; shift;;
    --deleted) DELETED="true"; shift;;
    *) echo "Unknown arg: $1" >&2; exit 2;;
  esac
done

load_env
require_tools curl jq

case "$CMD" in
  list)
    QS="PageSize=200"
    [[ -n "$NAME" ]] && QS="${QS}&processTemplateName=$(jq -rn --arg v "$NAME" '$v|@uri')"
    [[ -n "$TYPE" ]] && QS="${QS}&templateType=${TYPE}"
    frends_api GET "process-templates?${QS}"
    expect_ok "List Process Templates" || exit 1
    if [[ "$DELETED" != "true" ]]; then RESPONSE_BODY=$(echo "$RESPONSE_BODY" | jq '.data |= map(select(.isDeleted != true))'); fi
    if [[ "$RAW" == "true" ]]; then echo "$RESPONSE_BODY" | jq '.'; else
      echo "$RESPONSE_BODY" | jq -r '.data[] | "id=\(.id)\t\(.name)\tv\(.majorVersion).\(.minorVersion)\tguid=\(.uniqueIdentifier)\(if .isSubprocess then "  [subprocess]" else "" end)"'
    fi
    ;;
  export)
    [[ -z "$IDS" ]] && { echo "ERROR: --ids required" >&2; exit 2; }
    QS=$(echo "$IDS" | tr ',' '\n' | sed '/^$/d' | sed 's/^/templateIds=/' | paste -sd'&' -)
    if [[ -z "$OUT" ]]; then mkdir -p active-development/templates; OUT="active-development/templates/templates_$(date -u +%Y%m%dT%H%M%SZ).json"; fi
    frends_api --out-file "$OUT" GET "process-templates/export?${QS}"
    [[ "$RESPONSE_CODE" =~ ^2[0-9][0-9]$ ]] || { echo "ERROR: export failed (HTTP ${RESPONSE_CODE})" >&2; rm -f "$OUT"; exit 1; }
    echo "Exported templates → ${OUT}"
    ;;
  create-process)
    [[ -z "$ID" || -z "$NAME" ]] && { echo "ERROR: create-process requires --id and --name" >&2; exit 2; }
    echo "$VARS" | jq -e . >/dev/null 2>&1 || { echo "ERROR: --variables must be valid JSON" >&2; exit 2; }
    BODY=$(jq -cn --arg n "$NAME" --arg d "$DESC" --argjson v "$VARS" '{name:$n, description:$d, ignoreProcessTags:false, processVariables:$v}')
    frends_api POST "process-templates/${ID}/create-process" -H "Content-Type: application/json" -d "$BODY"
    expect_ok "Create Process from Template" || exit 1
    echo "$RESPONSE_BODY" | jq '.'
    ;;
  create|update)
    [[ -z "$PID" || -z "$NAME" ]] && { echo "ERROR: $CMD requires --process-id and --name" >&2; exit 2; }
    [[ "$CMD" == "update" && -z "$TGUID" ]] && { echo "ERROR: update requires --guid <templateGuid>" >&2; exit 2; }
    tags() { jq -cn --arg v "$1" 'if $v == "" then null else ($v | split(",") | map(select(. != ""))) end'; }
    BODY=$(jq -cn --arg p "$PID" --arg n "$NAME" --arg d "$DESC" --arg g "$TGUID" \
      --arg ma "$MAJOR" --arg mi "$MINOR" --argjson tt "$(tags "$TTAGS")" --argjson pt "$(tags "$PTAGS")" \
      --argjson link "$LINK" '{processId:($p|tonumber), name:$n, description:$d,
        templateTags:$tt, processTags:$pt, linkProcessToCreatedTemplate:$link}
        + (if $g  == "" then {} else {guid:$g} end)
        + (if $ma == "" then {} else {templateMajorVersion:($ma|tonumber)} end)
        + (if $mi == "" then {} else {templateMinorVersion:($mi|tonumber)} end)')
    if [[ "$CMD" == "create" ]]; then frends_api POST "process-templates" -H "Content-Type: application/json" -d "$BODY"
    else frends_api PUT "process-templates" -H "Content-Type: application/json" -d "$BODY"; fi
    expect_ok "$( [[ "$CMD" == create ]] && echo "Create" || echo "Update" ) Process Template" || exit 1
    echo "$RESPONSE_BODY" | jq '.'
    ;;
  delete)
    [[ -z "$IDS" ]] && { echo "ERROR: delete requires --ids <templateId,...>" >&2; exit 2; }
    frends_api GET "process-templates?PageSize=200"
    expect_ok "List Process Templates" || exit 1
    FOUND=$(echo "$RESPONSE_BODY" | jq -r --arg ids "$IDS" '($ids | split(",") | map(select(. != "") | tonumber)) as $want
      | .data[] | select(.isDeleted != true) | select(.id as $i | $want | index($i)) | "id=\(.id)\t\(.name)\tv\(.majorVersion).\(.minorVersion)"')
    WANT=$(echo "$IDS" | tr ',' '\n' | sed '/^$/d' | wc -l | tr -d ' ')
    GOT=$(printf '%s' "$FOUND" | grep -c . || true)
    echo "$FOUND"
    [[ "$GOT" != "$WANT" ]] && { echo "ERROR: ${WANT} id(s) given, ${GOT} found. Nothing deleted." >&2; exit 1; }
    if [[ "$CONFIRM" != "true" ]]; then echo "Dry run: nothing deleted. Add --confirm to delete these templates."; exit 0; fi
    QS=$(echo "$IDS" | tr ',' '\n' | sed '/^$/d' | sed 's/^/templateIds=/' | paste -sd'&' -)
    frends_api DELETE "process-templates?${QS}"
    expect_ok "Delete Process Templates" || exit 1
    echo "Deleted ${GOT} Process Template(s). Processes made from them are not affected."
    ;;
  update-processes)
    [[ -z "$ID" || -z "$PIDS" ]] && { echo "ERROR: update-processes requires --id and --process-ids" >&2; exit 2; }
    BODY=$(jq -cn --arg v "$PIDS" '{processIds: ($v | split(",") | map(select(. != "") | tonumber))}')
    frends_api PUT "process-templates/${ID}/update-processes" -H "Content-Type: application/json" -d "$BODY"
    expect_ok "Update Processes to the template version" || exit 1
    echo "$RESPONSE_BODY" | jq '.'
    ;;
  *)
    echo "Usage: frends-templates.sh <list|export|create-process|create|update|update-processes|delete> [options]" >&2
    exit 2
    ;;
esac
log_activity "templates-${CMD}" "success" "$RESPONSE_CODE"
