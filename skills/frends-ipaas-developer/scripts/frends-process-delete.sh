#!/usr/bin/env bash
# Delete a Process (or Subprocess) via the Frends Platform API.
#   DELETE /api/v1/processes/{processGuid}   "Delete Process and Undeploy from all Agent Groups"
#
# Usage:
#   bash scripts/frends-process-delete.sh --guid <processGuid>
#       Dry run: shows the Process, its deployments and the templates made from it. Changes nothing.
#   bash scripts/frends-process-delete.sh --guid <processGuid> --confirm "<exact Process name>"
#       Deletes the Process, every version of it, and undeploys it from every Agent Group.
#
# Safety checks, each stops the delete unless its flag is given:
#   --allow-deployed      the Process is deployed to an Agent Group other than
#                         FRENDS_DEV_AGENT_GROUP_ID (Test or Production): the delete undeploys it there.
#   --allow-subprocess    the Process is a Subprocess. Check its callers first, for example with MCP
#                         list_processes (usedSubprocesses): a caller fails at run time without it.
#   --allow-template-source  a Process Template is linked to it or has the same name. The template
#                         keeps working, but you lose the Process to update it from. A template
#                         record does not name its source Process, so the name match is a heuristic.
# --confirm must match the Process name exactly, so a pasted GUID alone never deletes anything.
#
# A delete cannot be undone through the API. Run it only on the person's explicit confirmation,
# naming the Process. To remove one deployment instead, use frends-deploy.sh undeploy.
# STATUS: added from the 6.4.0.1164 OpenAPI document and confirmed live there on 2026-12-02 on a
# throwaway Process deployed to Development: HTTP 204, every version then has isDeleted true and the
# deployment is gone. Unlike frends-deploy.sh undeploy, this also works on Development. A deleted
# Process can still show in MCP list_processes for a while; trust the Platform API.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/frends-common.sh"

GUID="" CONFIRM="" ALLOW_DEPLOYED="false" ALLOW_SUB="false" ALLOW_TPL="false"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --guid) GUID="$2"; shift 2;;
    --confirm) CONFIRM="$2"; shift 2;;
    --allow-deployed) ALLOW_DEPLOYED="true"; shift;;
    --allow-subprocess) ALLOW_SUB="true"; shift;;
    --allow-template-source) ALLOW_TPL="true"; shift;;
    *) echo "Unknown arg: $1" >&2; exit 2;;
  esac
done
[[ "$GUID" =~ ^[0-9a-fA-F-]{36}$ ]] || { echo "ERROR: --guid <processGuid> required (a UUID)" >&2; exit 2; }

load_env
require_tools curl jq
DEV_AG="${FRENDS_DEV_AGENT_GROUP_ID:-}"

# 1. The Process and its versions (oldest first; the last page holds the latest).
frends_api GET "processes?processGuid=${GUID}&PageSize=200"
expect_ok "Look up Process" || exit 1
VERSIONS="$RESPONSE_BODY"
COUNT="$(echo "$VERSIONS" | jq -r '.paging.totalCount // 0')"
[[ "$COUNT" == "0" ]] && { echo "No Process with GUID ${GUID}." >&2; exit 1; }
LATEST="$(echo "$VERSIONS" | jq -c '[.data[] | select(.isDeleted != true)] | last // empty')"
if [[ -z "$LATEST" ]]; then
  echo "Process ${GUID} ($(echo "$VERSIONS" | jq -r '.data[-1].name')) is already deleted. Nothing to do."
  exit 0
fi
NAME="$(echo "$LATEST" | jq -r '.name')"
IS_SUB="$(echo "$LATEST" | jq -r '.isSubprocess // false')"

# 2. Deployments.
frends_api GET "process-deployments?processGuid=${GUID}&PageSize=200"
expect_ok "List deployments" || exit 1
DEPLOYS="$RESPONSE_BODY"
OTHER_AG="$(echo "$DEPLOYS" | jq -r --arg dev "$DEV_AG" '[.data[] | select(($dev == "") or ((.agentGroup.id|tostring) != $dev)) | .agentGroup.displayName] | unique | join(", ")')"

# 3. Templates made from it. A template record does not name its source Process (6.4.0.1164), so
# match templates linked to this GUID and templates with the same name.
frends_api GET "process-templates?processGuid=${GUID}&PageSize=200"
expect_ok "List templates" || exit 1
LINKED="$RESPONSE_BODY"
frends_api GET "process-templates?processTemplateName=$(jq -rn --arg v "$NAME" '$v|@uri')&PageSize=200"
expect_ok "List templates" || exit 1
TEMPLATES="$(jq -rn --argjson a "$LINKED" --argjson b "$RESPONSE_BODY" --arg n "$NAME" \
  '[($a.data[]), ($b.data[] | select(.name == $n))] | map(select(.isDeleted != true)) | unique_by(.id) | map("\(.name) (id \(.id))") | join(", ")')"

echo "Process:     ${NAME}"
echo "GUID:        ${GUID}"
echo "Versions:    ${COUNT} (subprocess: ${IS_SUB})"
echo "Deployments: $(echo "$DEPLOYS" | jq -r '[.data[] | "\(.agentGroup.displayName) v\(.processVersion) triggers \(if .triggersActive then "active" else "inactive" end)"] | if length == 0 then "none" else join("; ") end')"
echo "Templates:   ${TEMPLATES:-none} (linked to it or with the same name)"

BLOCKED=()
[[ -n "$OTHER_AG" && "$ALLOW_DEPLOYED" != "true" ]] && BLOCKED+=("deployed outside Development (${OTHER_AG}): add --allow-deployed")
[[ -z "$DEV_AG" && -n "$OTHER_AG" ]] && BLOCKED+=("FRENDS_DEV_AGENT_GROUP_ID is unset, so every deployment counts as outside Development")
[[ "$IS_SUB" == "true" && "$ALLOW_SUB" != "true" ]] && BLOCKED+=("it is a Subprocess; check its callers, then add --allow-subprocess")
[[ -n "$TEMPLATES" && "$ALLOW_TPL" != "true" ]] && BLOCKED+=("a template is linked to it or has its name (${TEMPLATES}): add --allow-template-source")

if [[ -z "$CONFIRM" ]]; then
  echo
  echo "Dry run: nothing deleted. To delete, add --confirm \"${NAME}\"."
  for b in "${BLOCKED[@]+"${BLOCKED[@]}"}"; do echo "  would stop: $b"; done
  exit 0
fi
if [[ "$CONFIRM" != "$NAME" ]]; then
  echo "ERROR: --confirm \"${CONFIRM}\" does not match the Process name \"${NAME}\". Nothing deleted." >&2
  exit 2
fi
if (( ${#BLOCKED[@]} > 0 )); then
  echo "Stopped, nothing deleted:" >&2
  for b in "${BLOCKED[@]}"; do echo "  - $b" >&2; done
  exit 3
fi

frends_api DELETE "processes/${GUID}"
expect_ok "Delete Process" || exit 1
echo "Deleted Process \"${NAME}\" (${GUID}) and undeployed it from every Agent Group."
log_activity "process-delete" "success" "$RESPONSE_CODE"
