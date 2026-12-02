#!/usr/bin/env bash
# Push (import) one or more Processes from an export file.
# POST /api/v1/processes/batch-import   (multipart/form-data: file, importConflict)
#
# Usage:
#   bash scripts/frends-process-push.sh --file <export.json> [--conflict <mode>]
#
# importConflict modes (default Error, the API default; pass NewVersion to update a Process):
#   Error              - fail if the Process GUID already exists
#   UseExisting        - skip Processes that already exist
#   NewVersion         - update the existing Process to the imported one
#   NewActiveElement   - create a new Process with an Activated Trigger
#   NewInactiveElement - create a new Process with a Deactivated Trigger
#
# With --conflict NewVersion the script first compares every Process in the file with its latest
# version on the tenant (process_diff.py, layout included). When none of them changed it skips the
# import, so no empty new version is saved; --force imports anyway. --check only compares and
# reports, and never imports (safe to run without confirmation). After an import it prints the
# new version of each Process.
#
# Run only on the person's explicit confirmation: an import changes the tenant.
# Importing only creates/updates the Process in Development; deploy separately
# with frends-deploy.sh. Import can be slow — timeout is raised accordingly.
# STATUS: checked against the 6.3.2 OpenAPI document. Confirmed live on 6.3.2.5468
# (frends-write-test.sh): --conflict Error and NewVersion, with a generated net10.0 file.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/frends-common.sh"

FILE="" CONFLICT="Error" FORCE="false" CHECK="false"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --file) FILE="$2"; shift 2;;
    --conflict) CONFLICT="$2"; shift 2;;
    --force) FORCE="true"; shift;;
    --check) CHECK="true"; CONFLICT="NewVersion"; shift;;
    *) echo "Unknown arg: $1" >&2; exit 2;;
  esac
done

[[ -z "$FILE" ]] && { echo "ERROR: --file <export.json> is required" >&2; exit 2; }
[[ ! -f "$FILE" ]] && { echo "ERROR: file not found: $FILE" >&2; exit 2; }

load_env
require_tools curl jq python3

GUIDS="$(python3 - "$FILE" <<'PY2'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8-sig"))
for p in d.get("Processes") or []:
    if p.get("UniqueIdentifier"):
        print(p["UniqueIdentifier"])
PY2
)"

# Latest live version of a Process: the API lists versions oldest first, so read the last page.
latest_version() {
  frends_api GET "processes?processGuid=$1&PageSize=200"
  [[ "$RESPONSE_CODE" =~ ^2 ]] || return 1
  local total pages
  total="$(echo "$RESPONSE_BODY" | jq -r '.paging.totalCount // 0')"
  pages=$(( (total + 199) / 200 ))
  if (( pages > 1 )); then frends_api GET "processes?processGuid=$1&PageSize=200&PageNumber=${pages}"; fi
  echo "$RESPONSE_BODY" | jq -r '[.data[] | select(.isDeleted != true and .isNotLatestVersion != true)] | last | .version // empty'
}

if [[ "$CONFLICT" == "NewVersion" && "$FORCE" != "true" && -n "$GUIDS" ]]; then
  CHANGED=0 TMPD="$(mktemp -d)"
  while IFS= read -r G; do
    V="$(latest_version "$G" || true)"
    if [[ -z "$V" ]]; then echo "  $G: not on the tenant yet, will be created"; CHANGED=1; continue; fi
    frends_api --out-file "$TMPD/$G.json" GET "processes/${G}/versions/${V}/export"
    if [[ ! "$RESPONSE_CODE" =~ ^2 ]]; then echo "  $G: could not export v$V, importing anyway"; CHANGED=1; continue; fi
    python3 - "$FILE" "$G" "$TMPD/one.json" <<'PY2'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8-sig"))
one = [p for p in d["Processes"] if p.get("UniqueIdentifier") == sys.argv[2]]
json.dump({"Processes": one}, open(sys.argv[3], "w"))
PY2
    if python3 "$SCRIPT_DIR/process_diff.py" "$TMPD/$G.json" "$TMPD/one.json" --layout > "$TMPD/$G.diff"; then
      echo "  $G: identical to tenant version $V"
    else
      echo "  $G: changed against tenant version $V ($(grep -c '^- ' "$TMPD/$G.diff") difference(s))"; CHANGED=1
    fi
  done <<< "$GUIDS"
  rm -rf "$TMPD"
  if [[ "$CHECK" == "true" ]]; then
    [[ "$CHANGED" == "0" ]] && echo "Check: nothing changed." || echo "Check: an import would save a new version."
    exit 0
  fi
  if [[ "$CHANGED" == "0" ]]; then
    echo "Nothing changed: import skipped, no new version saved. Use --force to import anyway."
    exit 0
  fi
fi

# Long timeout — batch import can be slow.
FRENDS_TIMEOUT="${FRENDS_TIMEOUT:-600}"
frends_api POST "processes/batch-import" \
  -H "Content-Type: multipart/form-data" \
  -F "file=@${FILE}" \
  -F "importConflict=${CONFLICT}"

expect_ok "Import Process(es)" || exit 1
echo "Imported successfully:"
echo "$RESPONSE_BODY" | jq -r '(.data | if type == "array" then .[] else . end) | "  \(.name)  guid=\(.elementIdentifier)  id=\(.id)"' 2>/dev/null || echo "$RESPONSE_BODY"
if [[ -n "$GUIDS" ]]; then
  while IFS= read -r G; do
    V="$(latest_version "$G" || true)"; [[ -n "$V" ]] && echo "  $G: now at version $V"
  done <<< "$GUIDS"
fi
log_activity "process-push" "success" "$RESPONSE_CODE" "$(jq -cn --arg f "$FILE" --arg c "$CONFLICT" '{file:$f,conflict:$c}')"
