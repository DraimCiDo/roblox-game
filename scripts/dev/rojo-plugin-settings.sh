#!/usr/bin/env bash
# Usage: rojo-plugin-settings.sh [--apply]
# Sets Rojo plugin options so it reconnects and syncs without Accept clicks.
# Dry run by default. --apply needs Studio closed (Studio rewrites this file on exit).
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
shopt -s nullglob
files=($ROJO_SETTINGS_GLOB)
[ "${#files[@]}" -gt 0 ] || { echo "Rojo plugin settings.json not found" >&2; exit 1; }
f="${files[0]}"

apply=0; [ "${1:-}" = "--apply" ] && apply=1
if [ "$apply" = 1 ] && studio_running; then
  echo "Studio is running; close it first (it would overwrite the file)." >&2; exit 1
fi

python3 - "$f" "$apply" <<'PY'
import json, shutil, sys, time
path, apply = sys.argv[1], sys.argv[2] == "1"
want = {"Rojo_autoReconnect": True, "Rojo_confirmationBehavior": "Never"}
data = json.load(open(path))
changes = {k: (data.get(k), v) for k, v in want.items() if data.get(k) != v}
if not changes:
    print("already configured"); sys.exit(0)
for k, (old, new) in changes.items():
    print(f"{k}: {old!r} -> {new!r}")
if apply:
    shutil.copy2(path, f"{path}.bak-{int(time.time())}")
    data.update(want)
    json.dump(data, open(path, "w"), separators=(",", ":"))
    print("applied (backup saved next to the file)")
else:
    print("dry run; pass --apply to write")
PY
