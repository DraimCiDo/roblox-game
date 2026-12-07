#!/usr/bin/env bash
# Usage: studio.sh status | start [file.rbxl] | stop
# UNVERIFIED: the Vinegar CLI invocations below were not run on this machine yet.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-status}" in
  status)
    if studio_running; then echo "studio: running"; else echo "studio: not running"; exit 1; fi ;;
  start)
    if studio_running; then echo "studio already running; stop it first" >&2; exit 1; fi
    file="${2:-}"
    [ -z "$file" ] || [ -f "$file" ] || { echo "no such file: $file (run rojo.sh build)" >&2; exit 1; }
    [ -z "$file" ] || file="$(stage_place "$(realpath "$file")")"
    nohup flatpak run "$VINEGAR_APP" studio ${file:+"$file"} >"${TMPDIR:-/tmp}/studio.log" 2>&1 &
    echo "studio launching; log: ${TMPDIR:-/tmp}/studio.log" ;;
  stop)
    studio_running || { echo "studio not running"; exit 0; }
    echo "Closing Studio discards unsaved work in the open place."
    confirm "Save your work first. Stop Studio now?" || { echo "aborted"; exit 1; }
    # `vinegar <word>` starts Studio with <word> as an argument, so do not use `vinegar kill`.
    pkill -TERM -f '/RobloxStudioBeta\.exe'; echo "sent SIGTERM to Studio" ;;
  *) echo "usage: $0 status|start [file]|stop" >&2; exit 64 ;;
esac
