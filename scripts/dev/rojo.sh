#!/usr/bin/env bash
# Usage: rojo.sh status | start | stop | restart | build
# Keeps exactly one `rojo serve` for this project and builds build/game.rbxl.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

pids() { pgrep -f "rojo serve --port $ROJO_PORT" || true; }

status() {
  local p; p="$(pids | tr '\n' ' ')"
  if [ -z "${p// }" ]; then echo "rojo: not running"; return 1; fi
  if curl -fs -m 3 "http://127.0.0.1:$ROJO_PORT/api/rojo" >/dev/null; then
    echo "rojo: serving on :$ROJO_PORT (pids: $p)"
  else
    echo "rojo: process exists but port $ROJO_PORT does not answer (pids: $p)"; return 2
  fi
}

start() {
  if status >/dev/null 2>&1; then echo "rojo already running"; return 0; fi
  [ -z "$(pids)" ] || { echo "stale rojo process; run: rojo.sh restart" >&2; return 1; }
  nohup rojo serve --port "$ROJO_PORT" default.project.json >"${TMPDIR:-/tmp}/rojo-serve.log" 2>&1 &
  for _ in $(seq 1 20); do status >/dev/null 2>&1 && { status; return 0; }; sleep 0.5; done
  echo "rojo did not come up; see ${TMPDIR:-/tmp}/rojo-serve.log" >&2; return 1
}

stop() { local p; p="$(pids)"; [ -z "$p" ] || kill $p; echo "rojo stopped"; }

case "${1:-status}" in
  status) status ;;
  start) start ;;
  stop) stop ;;
  restart) stop; sleep 1; start ;;
  build) mkdir -p build && rojo build default.project.json -o build/game.rbxl && echo "built build/game.rbxl" ;;
  *) echo "usage: $0 status|start|stop|restart|build" >&2; exit 64 ;;
esac
