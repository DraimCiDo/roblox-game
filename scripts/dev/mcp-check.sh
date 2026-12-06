#!/usr/bin/env bash
# Checks the Studio MCP chain: bridge binary, wrapper, and a real list_roblox_studios call.
# UNVERIFIED: the JSON-RPC handshake below was not run on this machine yet.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
wrapper="$HOME/.local/bin/roblox-studio-mcp"
[ -x "$wrapper" ] || { echo "missing wrapper: $wrapper" >&2; exit 1; }
echo "wrapper: ok"
studio_running && echo "studio: running" || echo "studio: NOT running (list will be empty)"

out="$( { printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"mcp-check","version":"0"}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"list_roblox_studios","arguments":{}}}'
  sleep 4; } | timeout 10 "$wrapper" 2>/dev/null || true)"
echo "$out" | grep -q '"id":2' || { echo "bridge: no answer to list_roblox_studios" >&2; exit 2; }
echo "bridge answered:"; echo "$out" | grep '"id":2' | cut -c1-400
