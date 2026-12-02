#!/usr/bin/env bash
# Read certificates via the Frends Platform API (6.4 and later). Read-only: it changes nothing.
#
# Subcommands:
#   list   [--agent-group <internal name>] [--name <name>] [--purpose HttpsServer|ClientAuthentication|ClientCertificateIssuer]
#          [--expiring-days N] [--raw]
#              GET /api/v1/certificates
#          --expiring-days N shows only certificates that expire within N days (or have expired) and
#          exits 1 when there is at least one, so a scheduled check can alert on it.
#   show   --guid <certificateGuid>          GET /api/v1/certificates/{certificateGuid}
#          Includes the install status per Agent.
#   usages --guid <certificateGuid>          GET /api/v1/certificates/{certificateGuid}/usages
#          The deployed Process versions that depend on the certificate: check them before you
#          replace or delete one (a certificate in use cannot be deleted).
#
# --agent-group takes the Agent Group's internal name (`internalName` in frends-agentgroups.sh
# list --raw, for example Default), not its display name. The API needs one (HTTP 400 without it,
# seen on 6.4.0.1164), so without --agent-group the script lists every Agent Group in turn.
# Upload, activate, distribute, revoke and delete stay in the Control Panel: this script does not
# call them. See references/concepts/certificates.md.
# STATUS: added from the 6.4.0.1164 OpenAPI document (2026-12-02).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/frends-common.sh"

usage() { sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; }
CMD="${1:-}"; shift || true
AG="" NAME="" PURPOSE="" DAYS="" GUID="" RAW="false"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --agent-group) AG="$2"; shift 2;;
    --name) NAME="$2"; shift 2;;
    --purpose) PURPOSE="$2"; shift 2;;
    --expiring-days) DAYS="$2"; shift 2;;
    --guid) GUID="$2"; shift 2;;
    --raw) RAW="true"; shift;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1" >&2; exit 2;;
  esac
done
[[ "$CMD" == "-h" || "$CMD" == "--help" || -z "$CMD" ]] && { usage; [[ -z "$CMD" ]] && exit 2 || exit 0; }
[[ -n "$DAYS" && ! "$DAYS" =~ ^[0-9]+$ ]] && { echo "ERROR: --expiring-days takes a whole number" >&2; exit 2; }

load_env
require_tools curl jq

uri() { jq -rn --arg v "$1" '$v|@uri'; }

case "$CMD" in
  list)
    QS=""
    [[ -n "$NAME" ]] && QS="${QS}&name=$(uri "$NAME")"
    [[ -n "$PURPOSE" ]] && QS="${QS}&purpose=${PURPOSE}"
    if [[ -n "$AG" ]]; then GROUPS_LIST="$AG"; else
      frends_api GET "environments"
      expect_ok "List Environments" || exit 1
      GROUPS_LIST=$(echo "$RESPONSE_BODY" | jq -r '[.data[].agentGroups[]?.internalName] | unique[]')
    fi
    BODY='{"data":[]}'
    while IFS= read -r G; do
      [[ -z "$G" ]] && continue
      frends_api GET "certificates?agentGroupName=$(uri "$G")${QS}"
      expect_ok "List certificates for Agent Group ${G}" || exit 1
      BODY=$(jq -n --argjson a "$BODY" --argjson b "$RESPONSE_BODY" '{data: ($a.data + ($b.data // []))}')
    done <<< "$GROUPS_LIST"
    if [[ -n "$DAYS" ]]; then
      LIMIT=$(( $(date -u +%s) + DAYS * 86400 ))
      BODY=$(echo "$BODY" | jq --argjson limit "$LIMIT" '.data |= map(select(
        (.notAfterUtc | sub("\\.[0-9]+"; "") | sub("Z?$"; "Z") | fromdateiso8601) <= $limit))')
    fi
    if [[ "$RAW" == "true" ]]; then echo "$BODY" | jq '.'; else
      echo "$BODY" | jq -r '.data // [] | sort_by(.notAfterUtc)[] |
        "\(.notAfterUtc[0:10])\t\(.name)\t\(.purpose)\tAG:\(.agentGroupName)\t\(if .isActive then "active" else "inactive" end)\tguid=\(.certificateGuid)"'
    fi
    if [[ -n "$DAYS" ]]; then
      N=$(echo "$BODY" | jq '.data // [] | length')
      echo "${N} certificate(s) expire within ${DAYS} days or have expired." >&2
      [[ "$N" -gt 0 ]] && exit 1
    fi
    ;;
  show)
    [[ -z "$GUID" ]] && { echo "ERROR: show requires --guid" >&2; exit 2; }
    frends_api GET "certificates/${GUID}"
    expect_ok "Get certificate" || exit 1
    echo "$RESPONSE_BODY" | jq '.'
    ;;
  usages)
    [[ -z "$GUID" ]] && { echo "ERROR: usages requires --guid" >&2; exit 2; }
    frends_api GET "certificates/${GUID}/usages"
    expect_ok "List certificate usages" || exit 1
    if [[ "$RAW" == "true" ]]; then echo "$RESPONSE_BODY" | jq '.'; else
      echo "$RESPONSE_BODY" | jq -r '.data // [] | if length == 0 then "No deployed Process uses this certificate." else .[] |
        "\(.processName)\tv\(.version)\t\(.environment)\tAG:\(.agentGroupName)\t\(.kind)" end'
    fi
    ;;
  *)
    usage; exit 2;;
esac
log_activity "certificates-${CMD}" "success" "$RESPONSE_CODE"
