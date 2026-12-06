#!/usr/bin/env python3
"""Minimal MCP stdio client for the Studio bridge.

Usage: mcp_call.py [--timeout S] tools/list
       mcp_call.py [--timeout S] call TOOL '{"json":"args"}'
Prints the result JSON on stdout. Exit: 0 ok, 2 timeout/no answer, 3 tool error.
"""
import json, os, subprocess, sys, threading, queue, time

args = sys.argv[1:]
timeout = 15.0
if args and args[0] == "--timeout":
    timeout = float(args[1]); args = args[2:]
wrapper = os.environ.get("MCP_WRAPPER", os.path.expanduser("~/.local/bin/roblox-studio-mcp"))

p = subprocess.Popen([wrapper], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                     stderr=subprocess.DEVNULL, text=True)
q = queue.Queue()
threading.Thread(target=lambda: [q.put(l) for l in p.stdout], daemon=True).start()

def send(m):
    p.stdin.write(json.dumps(m) + "\n"); p.stdin.flush()

def wait_for(mid):
    end = time.time() + timeout
    while time.time() < end:
        try:
            msg = json.loads(q.get(timeout=0.5))
        except (queue.Empty, ValueError):
            continue
        if msg.get("id") == mid:
            return msg
    return None

def finish(code, out=None):
    if out is not None:
        print(json.dumps(out, ensure_ascii=False))
    try:
        p.stdin.close(); p.terminate()
    except Exception:
        pass
    sys.exit(code)

send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
    "protocolVersion": "2025-06-18", "capabilities": {},
    "clientInfo": {"name": "dev-scripts", "version": "0"}}})
if wait_for(1) is None:
    finish(2)
send({"jsonrpc": "2.0", "method": "notifications/initialized"})

if args[0] == "tools/list":
    send({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
else:
    send({"jsonrpc": "2.0", "id": 2, "method": "tools/call",
          "params": {"name": args[1], "arguments": json.loads(args[2] if len(args) > 2 else "{}")}})
r = wait_for(2)
if r is None:
    finish(2)
if "error" in r or r.get("result", {}).get("isError"):
    finish(3, r)
finish(0, r["result"])
