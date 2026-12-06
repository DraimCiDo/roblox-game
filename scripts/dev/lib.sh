#!/usr/bin/env bash
# Shared constants and helpers for scripts/dev (Linux + Vinegar flatpak).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ROJO_PORT="${ROJO_PORT:-34872}"
VINEGAR_APP="org.vinegarhq.Vinegar"
VINEGAR_DATA="$HOME/.var/app/$VINEGAR_APP/data/vinegar"
STUDIO_PREFIX="$VINEGAR_DATA/prefixes/studio"
# 13916111004 is the Rojo plugin id; 2938679255 is the Studio user id.
ROJO_SETTINGS_GLOB="$STUDIO_PREFIX/drive_c/users/*/AppData/Local/Roblox/*/InstalledPlugins/13916111004/settings.json"

vinegar() { flatpak run --command=vinegar "$VINEGAR_APP" "$@"; }

# Studio counts as running when a Roblox Studio exe is alive inside Wine.
studio_running() { pgrep -f '/RobloxStudioBeta\.exe' >/dev/null 2>&1; }

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/roblox-dev"
mkdir -p "$STATE_DIR"
LOG_FILE="$STATE_DIR/up.log"
log() { printf '%s %s\n' "$(date +%H:%M:%S)" "$*" | tee -a "$LOG_FILE" >&2; }

# Prints "id<TAB>name" per connected Studio as reported by the MCP bridge (empty when none).
mcp_studios() {
  python3 "$REPO_ROOT/scripts/dev/mcp_call.py" --timeout "${1:-10}" call list_roblox_studios '{}' 2>/dev/null |
    python3 -c 'import json,sys
r=json.load(sys.stdin)
for s in json.loads(r["content"][0]["text"]).get("studios",[]): print(s["id"]+"\t"+s["name"])' 2>/dev/null || true
}

# Ask on the terminal; refuse when there is no terminal (agents must not auto-confirm).
confirm() {
  if [ ! -t 0 ]; then echo "No terminal to confirm on; refusing: $1" >&2; return 1; fi
  read -r -p "$1 [y/N] " reply
  [ "$reply" = "y" ] || [ "$reply" = "Y" ]
}

# The Vinegar flatpak can only read its own data dir, Documents and Pictures, so place
# files must be copied there before Studio can open them.
stage_place() { # src -> prints the path Studio can read
  local dst="$VINEGAR_DATA/places"; mkdir -p "$dst"
  cp -f "$1" "$dst/$(basename "$1")"; echo "$dst/$(basename "$1")"
}

# True when this Studio id has a place open (MCP answers get_studio_state instead of an error).
studio_place_open() {
  python3 "$REPO_ROOT/scripts/dev/mcp_call.py" --timeout 10 call get_studio_state "{\"studio_id\":\"$1\"}" >/dev/null 2>&1
}
