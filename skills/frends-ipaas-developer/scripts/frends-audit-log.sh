#!/usr/bin/env bash
# Read the tenant's audit trail via the Frends Platform API. Read-only: it changes nothing.
#
# Usage:
#   bash scripts/frends-audit-log.sh [--from <ISO date>] [--to <ISO date>] [--user <username>]
#        [--action <Controller.Action>] [--page N] [--size N] [--raw]
#   GET /api/v1/audit-log
#
# Examples:
#   --from 2026-12-01 --action Process.Deploy     who deployed what since 1 December
#   --user someone@example.com --size 200         the last 200 actions of one user
# Who changed a Process through MCP, the API or the Control Panel shows up here, with the request
# parameters as JSON. --action takes the {Controller}.{Action} names from the role-based access
# control reference. --size is at most 200 (default 30).
#
# The route is off by default, even when the Platform API is enabled: Frends Support turns it on per
# tenant (`Flags:EnableFrendsApiAuditLogRoute`). Until then the call returns HTTP 404, and this
# script says so. Entries are kept 60 days; configuration changes until the element is deleted.
# STATUS: from docs.frends.com/reference/frends-platform-api/audit-trail-log-api (read 2026-12-02).
# Not in the conclusion tenant's OpenAPI document; there the call returned HTTP 403 while every other
# route worked with the same token (6.4.0.1164, 2026-12-02), so a disabled route can answer 403 as
# well as 404. Not yet run against an enabled tenant. The response shape follows the docs example (`items`); `data` is
# accepted too.
# OPTIONAL-ROUTE: GET /api/v1/audit-log
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/frends-common.sh"

usage() { sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; }
FROM="" TO="" USER_NAME="" ACTION="" PAGE="1" SIZE="50" RAW="false"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --from) FROM="$2"; shift 2;;
    --to) TO="$2"; shift 2;;
    --user) USER_NAME="$2"; shift 2;;
    --action) ACTION="$2"; shift 2;;
    --page) PAGE="$2"; shift 2;;
    --size) SIZE="$2"; shift 2;;
    --raw) RAW="true"; shift;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1" >&2; exit 2;;
  esac
done
[[ "$SIZE" =~ ^[0-9]+$ && "$SIZE" -ge 1 && "$SIZE" -le 200 ]] || { echo "ERROR: --size must be 1 to 200" >&2; exit 2; }

load_env
require_tools curl jq

iso() { [[ "$1" == *T* ]] && echo "$1" || echo "${1}T00:00:00Z"; }
uri() { jq -rn --arg v "$1" '$v|@uri'; }
QS="PageNumber=${PAGE}&PageSize=${SIZE}"
[[ -n "$FROM" ]] && QS="${QS}&startDateTimeUtc=$(uri "$(iso "$FROM")")"
[[ -n "$TO" ]] && QS="${QS}&endDateTimeUtc=$(uri "$(iso "$TO")")"
[[ -n "$USER_NAME" ]] && QS="${QS}&userName=$(uri "$USER_NAME")"
[[ -n "$ACTION" ]] && QS="${QS}&actionName=$(uri "$ACTION")"

frends_api GET "audit-log?${QS}"
if [[ "$RESPONSE_CODE" == "404" || "$RESPONSE_CODE" == "403" ]]; then
  echo "Read audit log failed (HTTP ${RESPONSE_CODE}). The audit log route is probably not enabled on" >&2
  echo "this tenant: ask Frends Support to set Flags:EnableFrendsApiAuditLogRoute. If other scripts" >&2
  echo "also fail with 403, it is an access problem instead: stop and check the app role and" >&2
  echo "IP allowlisting before retrying. Do not retry this call in a loop." >&2
  exit 1
fi
expect_ok "Read audit log" || exit 1
if [[ "$RAW" == "true" ]]; then echo "$RESPONSE_BODY" | jq '.'; else
  echo "$RESPONSE_BODY" | jq -r '(.items // .data // [])[] |
    "\(.timestamp // .timestampUtc // "")\t\(.userName // "")\t\(.actionName // "")\t\(.parameters // {} | tostring | .[0:160])"'
  echo "$RESPONSE_BODY" | jq -r '"Total: \(.totalCount // .paging.totalCount // "?") (page \(.pageNumber // .paging.currentPage // "?"))"' >&2
fi
log_activity "audit-log" "success" "$RESPONSE_CODE"
