#!/usr/bin/env bash
# Read-only check of the Studio MCP chain: wrapper, bridge, connected Studios, open place.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
[ -x "$HOME/.local/bin/roblox-studio-mcp" ] || { echo "missing wrapper: ~/.local/bin/roblox-studio-mcp" >&2; exit 1; }
echo "wrapper: ok"
studio_running && echo "studio process: running" || echo "studio process: NOT running"
found=0
while IFS=$'\t' read -r id name; do
  [ -n "$id" ] || continue; found=1
  if studio_place_open "$id"; then echo "mcp: $name ($id) place open"; else echo "mcp: $name ($id) connected, NO place open"; fi
done < <(mcp_studios 10)
[ "$found" = 1 ] || { echo "mcp: no Studio connected" >&2; exit 2; }
