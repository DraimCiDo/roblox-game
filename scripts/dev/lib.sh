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
studio_running() { pgrep -f 'RobloxStudioBeta\.exe' >/dev/null 2>&1; }

# Ask on the terminal; refuse when there is no terminal (agents must not auto-confirm).
confirm() {
  if [ ! -t 0 ]; then echo "No terminal to confirm on; refusing: $1" >&2; return 1; fi
  read -r -p "$1 [y/N] " reply
  [ "$reply" = "y" ] || [ "$reply" = "Y" ]
}
