#!/usr/bin/env bash
# Register this workspace's own Frends MCP server in Claude Code, for one tenant.
# Run it yourself in a terminal, from the workspace folder. It asks for the MCP token without
# showing it, so the token never reaches Claude or the conversation.
#
# Usage:
#   bash frends-mcp-connect.sh <tenant>              # https://<tenant>.frendsapp.com/mcp
#   bash frends-mcp-connect.sh --url <mcp-url>       # an MCP URL on another host
#   bash frends-mcp-connect.sh --replace <tenant>    # replace the registration, e.g. a new token
#
# The server is registered as "frends" with local scope: Claude Code keeps it, token included,
# in ~/.claude.json under this folder only. Workspaces for other tenants do not see it.
set -euo pipefail

NAME="frends"
URL=""
REPLACE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --url) URL="${2:?--url needs a URL}"; shift 2 ;;
    --replace) REPLACE=1; shift ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    -*) echo "ERROR: unknown argument $1" >&2; exit 2 ;;
    *)
      [[ "$1" =~ ^[a-z0-9-]+$ ]] || { echo "ERROR: tenant '$1' is not the <tenant> part of <tenant>.frendsapp.com" >&2; exit 2; }
      URL="https://$1.frendsapp.com/mcp"; shift ;;
  esac
done

[[ -n "$URL" ]] || { sed -n '2,12p' "$0"; exit 2; }
[[ "$URL" == https://* ]] || { echo "ERROR: the MCP URL must start with https://" >&2; exit 2; }

if [[ ! -t 0 ]]; then
  echo "ERROR: run this in your own terminal, not through Claude or the ! prefix." >&2
  echo "       It asks for the MCP token, which must not end up in the conversation." >&2
  exit 1
fi

command -v claude >/dev/null || { echo "ERROR: the claude command is not on your PATH" >&2; exit 1; }

if [[ ! -f CLAUDE.md || ! -d .claude ]]; then
  echo "ERROR: run this from the workspace root (the folder with CLAUDE.md and .claude/)." >&2
  exit 1
fi

# Look before asking for the token. A GET on the MCP endpoint answers 405 once MCP is enabled.
code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$URL" || true)
case "$code" in
  405|401|200) ;;
  000) echo "WARNING: $URL did not answer. Check the URL, VPN or SSL inspection." >&2 ;;
  404) echo "WARNING: $URL answers 404. Is Frends MCP enabled for this tenant? Frends Support turns it on." >&2 ;;
  *)   echo "WARNING: $URL answers $code; 405 was expected." >&2 ;;
esac

# claude mcp get prints the headers, token included: only its exit code is used.
if claude mcp get "$NAME" </dev/null >/dev/null 2>&1; then
  if [[ $REPLACE -eq 0 ]]; then
    echo "ERROR: a server named '$NAME' is already registered here. Use --replace to change it." >&2
    exit 1
  fi
  claude mcp remove "$NAME" --scope local </dev/null >/dev/null
  echo "removed the earlier '$NAME' registration for this folder"
fi

# A terminal in line mode takes at most 1024 characters per line on macOS (MAX_CANON) and drops
# the rest, Enter included, so a pasted token hangs `read -s`. Read without line mode and echo.
saved_tty=$(stty -g)
restore_tty() { stty "$saved_tty" 2>/dev/null || true; }
trap restore_tty EXIT
trap 'restore_tty; echo; exit 130' INT TERM
printf 'MCP token for %s (paste it, then press Enter; input hidden): ' "$URL"
stty -echo -icanon min 1 time 0
IFS= read -r token
restore_tty
echo
token="${token//[$'\r\t ']/}"
token="${token#Bearer}"
[[ -n "$token" ]] || { echo "ERROR: no token entered" >&2; exit 1; }
echo "received a token of ${#token} characters"

claude mcp add --transport http --scope local "$NAME" "$URL" \
  --header "Authorization: Bearer $token" </dev/null
unset token

echo "registered '$NAME' for $(pwd)"
echo "  url: $URL"
echo "Next: start Claude Code in this folder; /mcp lists '$NAME' as connected."
