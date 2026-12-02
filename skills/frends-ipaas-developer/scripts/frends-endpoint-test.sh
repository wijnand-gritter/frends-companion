#!/usr/bin/env bash
# Call an HTTP or API trigger on an Agent Group to test it, without hand-written curl.
#
# Usage:
#   bash scripts/frends-endpoint-test.sh --path <route> [--method GET|POST|PUT|PATCH|DELETE]
#        [--agent-group <id> | --base-url https://host] [--body '<json>' | --body-file <file>]
#        [--key-env <ENV_VAR_NAME> --key-header <header name> [--key-prefix "Apikey "]]
#        [--query 'a=1&b=2'] [--timeout 60] [--retries 1] [--full] [--confirm]
#
# Without --confirm it is a dry run: it prints the URL, method, headers (the key masked) and body,
# and calls nothing. With --confirm it runs the Process behind the endpoint, so use it only on the
# person's confirmation, as for frends-deploy.sh run.
#
# - The Agent URL comes from the Agent Group (default FRENDS_DEV_AGENT_GROUP_ID): its first Agent's
#   `url` over HTTPS. Use --base-url for a load balancer or a gateway Agent.
# - --path is the trigger route, e.g. api/orders/v1/orders (a leading slash is fine).
# - The API key is read from the .env variable that --key-env names and is sent through a header
#   file, so it never appears on a command line or in the output. API key header names are set per
#   API Policy, so --key-header has no default: copy it from the policy.
# - Cold start: a 502, 503 or 504, or a client timeout, is retried --retries times after 10 s.
# - Output: status, time, the response headers that matter and the body (cut at 2,000 characters
#   unless --full). Exit 0 on 2xx, 1 otherwise.
# STATUS: added 2026-12-02 (frends-companion 0.14.0); dry run checked on 6.4.0.1164, a confirmed call
# not yet run.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/frends-common.sh"

ROUTE="" METHOD="GET" AG="" BASE="" BODY="" BODY_FILE="" KEY_ENV="" KEY_HEADER="" KEY_PREFIX=""
QUERY="" TIMEOUT="60" RETRIES="1" FULL="false" CONFIRM="false"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --path) ROUTE="$2"; shift 2;;
    --method) METHOD="$(echo "$2" | tr '[:lower:]' '[:upper:]')"; shift 2;;
    --agent-group) AG="$2"; shift 2;;
    --base-url) BASE="${2%/}"; shift 2;;
    --body) BODY="$2"; shift 2;;
    --body-file) BODY_FILE="$2"; shift 2;;
    --key-env) KEY_ENV="$2"; shift 2;;
    --key-header) KEY_HEADER="$2"; shift 2;;
    --key-prefix) KEY_PREFIX="$2"; shift 2;;
    --query) QUERY="$2"; shift 2;;
    --timeout) TIMEOUT="$2"; shift 2;;
    --retries) RETRIES="$2"; shift 2;;
    --full) FULL="true"; shift;;
    --confirm) CONFIRM="true"; shift;;
    *) echo "Unknown arg: $1" >&2; exit 2;;
  esac
done
[[ -z "$ROUTE" ]] && { echo "ERROR: --path <route> required (see --help)" >&2; exit 2; }
[[ "$METHOD" =~ ^(GET|POST|PUT|PATCH|DELETE)$ ]] || { echo "ERROR: unsupported --method $METHOD" >&2; exit 2; }
[[ -n "$KEY_ENV" && -z "$KEY_HEADER" ]] && { echo "ERROR: --key-env needs --key-header (the API Policy's header name)" >&2; exit 2; }
[[ -n "$BODY" && -n "$BODY_FILE" ]] && { echo "ERROR: use --body or --body-file, not both" >&2; exit 2; }
[[ -n "$BODY_FILE" && ! -f "$BODY_FILE" ]] && { echo "ERROR: --body-file not found: $BODY_FILE" >&2; exit 2; }
[[ "$TIMEOUT" =~ ^[0-9]+$ && "$RETRIES" =~ ^[0-9]+$ ]] || { echo "ERROR: --timeout and --retries take whole numbers" >&2; exit 2; }

load_env
require_tools curl jq

if [[ -z "$BASE" ]]; then
  AG="${AG:-${FRENDS_DEV_AGENT_GROUP_ID:-}}"
  [[ -z "$AG" ]] && { echo "ERROR: give --agent-group <id> or --base-url, or set FRENDS_DEV_AGENT_GROUP_ID" >&2; exit 2; }
  frends_api GET "agent-groups/${AG}"
  expect_ok "Read Agent Group ${AG}" || exit 1
  HOST="$(echo "$RESPONSE_BODY" | jq -r '.data.agentDetails[0].url // empty')"
  [[ -z "$HOST" ]] && { echo "ERROR: Agent Group ${AG} reports no Agent URL; use --base-url" >&2; exit 1; }
  [[ "$HOST" == http* ]] && BASE="${HOST%/}" || BASE="https://${HOST%/}"
fi
URL="${BASE}/${ROUTE#/}"
[[ -n "$QUERY" ]] && URL="${URL}?${QUERY#\?}"

KEY=""
if [[ -n "$KEY_ENV" ]]; then
  [[ "$KEY_ENV" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || { echo "ERROR: --key-env takes a variable name" >&2; exit 2; }
  KEY="${!KEY_ENV:-}"
  [[ -z "$KEY" ]] && { echo "ERROR: ${KEY_ENV} is not set in .env" >&2; exit 2; }
fi
[[ -n "$BODY_FILE" ]] && BODY="$(cat "$BODY_FILE")"

echo "${METHOD} ${URL}"
[[ -n "$KEY_HEADER" ]] && echo "${KEY_HEADER}: ${KEY_PREFIX}**** (from ${KEY_ENV})"
[[ -n "$BODY" ]] && echo "Body: $(echo "$BODY" | head -c 300)"
if [[ "$CONFIRM" != "true" ]]; then
  echo "Dry run: nothing called. Add --confirm to call the endpoint (this runs the Process)."
  exit 0
fi

ssl_flag=""; [[ "${FRENDS_VERIFY_SSL:-true}" == "false" ]] && ssl_flag="-k"
HDRS="$(mktemp)"; OUT="$(mktemp)"; trap 'rm -f "$HDRS" "$OUT"' EXIT
attempt=0
while :; do
  attempt=$((attempt + 1))
  args=(-s $ssl_flag --max-time "$TIMEOUT" -A "$FRENDS_USER_AGENT" -X "$METHOD" -D "$HDRS" -o "$OUT"
        -w '%{http_code} %{time_total}')
  [[ -n "$BODY" ]] && args+=(-H "Content-Type: application/json" --data-binary @-)
  rc=0
  _xt=""; [[ $- == *x* ]] && _xt=1; set +x
  if [[ -n "$KEY" ]]; then
    RES="$(printf '%s' "$BODY" | curl "${args[@]}" -H @<(printf '%s: %s%s\n' "$KEY_HEADER" "$KEY_PREFIX" "$KEY") "$URL")" || rc=$?
  else
    RES="$(printf '%s' "$BODY" | curl "${args[@]}" "$URL")" || rc=$?
  fi
  [[ -n "$_xt" ]] && set -x
  CODE="${RES%% *}"; SECS="${RES##* }"
  if [[ $rc -eq 28 || "$CODE" =~ ^(502|503|504)$ ]] && (( attempt <= RETRIES )); then
    echo "Attempt ${attempt}: ${CODE:-timeout}; the Agent may be starting the Process. Retrying in 10 s." >&2
    sleep 10; continue
  fi
  break
done
if [[ $rc -ne 0 && $rc -ne 28 ]]; then
  echo "ERROR: curl exit ${rc}: cannot reach ${BASE}. Check the URL, VPN or proxy (exit 35: SSL inspection)." >&2
  exit 1
fi
[[ $rc -eq 28 ]] && { echo "ERROR: no answer within ${TIMEOUT} s." >&2; exit 1; }

echo "Status: ${CODE} in ${SECS} s (attempt ${attempt})"
grep -i -E '^(content-type|location|x-correlation-id|retry-after|www-authenticate):' "$HDRS" || true
if [[ "$FULL" == "true" ]]; then cat "$OUT"; else head -c 2000 "$OUT"; fi
echo
case "$CODE" in
  401|403) echo "Hint: check the API Policy on this route and the key header name (${KEY_HEADER:-none sent})." >&2;;
  404) echo "Hint: check the route, that the Process is deployed to this Agent Group and its trigger is active." >&2;;
esac
log_activity "endpoint-test" "$([[ "$CODE" =~ ^2 ]] && echo success || echo failure)" "$CODE"
[[ "$CODE" =~ ^2 ]]
