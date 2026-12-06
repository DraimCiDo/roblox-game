#!/usr/bin/env bash
# One entry point: bring up Rojo, build the place, open it in Studio, verify MCP.
# Idempotent: safe to call from any thread at any time. Never closes a running Studio on its own.
#
# Usage: up.sh [--no-build] [--place FILE] [--restart] [--wait SECONDS]
# Exit:  0 ready | 1 failed (see log) | 3 Studio is stuck and needs the owner's confirmation
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

build=1; place="$REPO_ROOT/build/game.rbxl"; restart=0; wait_s=180
while [ $# -gt 0 ]; do
  case "$1" in
    --no-build) build=0 ;;
    --place) place="$(realpath "$2")"; shift ;;
    --restart) restart=1 ;;
    --wait) wait_s="$2"; shift ;;
    *) echo "usage: $0 [--no-build] [--place FILE] [--restart] [--wait S]" >&2; exit 64 ;;
  esac
  shift
done

# One run at a time; a second caller waits for the first and then finds everything ready.
exec 9>"$STATE_DIR/up.lock"
flock -w 300 9 || { log "another up.sh is still running"; exit 1; }

# 1. Rojo
if ! "$REPO_ROOT/scripts/dev/rojo.sh" status >/dev/null 2>&1; then
  log "rojo not healthy; restarting"
  "$REPO_ROOT/scripts/dev/rojo.sh" restart >>"$LOG_FILE" 2>&1 || { log "FAIL: rojo did not start"; exit 1; }
fi
log "rojo: ok (:$ROJO_PORT)"

# 2. Build
if [ "$build" = 1 ]; then
  "$REPO_ROOT/scripts/dev/rojo.sh" build >>"$LOG_FILE" 2>&1 || { log "FAIL: rojo build (see $LOG_FILE)"; exit 1; }
  log "build: ok ($place)"
fi
[ -f "$place" ] || { log "FAIL: place file missing: $place"; exit 1; }

# 3. Studio + MCP
wait_mcp() { # seconds; prints studio names, returns 0 when a Studio has a place open
  local end=$((SECONDS + $1)) line id
  while [ $SECONDS -lt $end ]; do
    while IFS=$'\t' read -r id line; do
      [ -n "$id" ] && studio_place_open "$id" && { echo "$line"; return 0; }
    done < <(mcp_studios 8)
    sleep 3
  done
  return 1
}

start_studio() {
  nohup flatpak run "$VINEGAR_APP" studio "$(stage_place "$place")" >"$STATE_DIR/studio.log" 2>&1 &
  log "studio: launching $(basename "$place") (staged into the Vinegar data dir)"
}

if studio_running; then
  if names="$(wait_mcp 45)"; then
    log "studio: running, MCP connected: $names"
    log "note: Studio was already open; its place was not switched (would risk unsaved work)"
  else
    log "studio: process exists but MCP sees no Studio with an open place (stuck, still loading, or sitting on the start page)"
    if [ "$restart" = 1 ] && "$REPO_ROOT/scripts/dev/studio.sh" stop; then
      sleep 5; start_studio
    else
      log "NEEDS OWNER: restarting Studio may lose unsaved work. Ask the owner, then run: scripts/dev/up.sh --restart"
      exit 3
    fi
  fi
else
  start_studio
fi

if ! names="$(wait_mcp "$wait_s")"; then
  log "FAIL: no Studio with an open place within ${wait_s}s. Studio log: $STATE_DIR/studio.log"
  log "If Studio sits on the start page, open the staged file once by hand: File > Open from File > $(stage_place "$place")"
  exit 1
fi
log "READY: rojo :$ROJO_PORT | studio: $names | mcp: ok"
