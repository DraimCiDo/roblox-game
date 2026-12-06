# Dev automation on Linux (CachyOS, Vinegar)

Everything lives in `scripts/dev/`. Studio runs through the Vinegar flatpak (`org.vinegarhq.Vinegar`).

## For agents: bring everything up

```bash
scripts/dev/up.sh            # Rojo + build + Studio + MCP check; idempotent
scripts/dev/up.sh --no-build # skip the rojo build
scripts/dev/mcp-check.sh     # read-only status of the MCP chain
```

`up.sh` starts or repairs `rojo serve` (port 34872), builds `build/game.rbxl`, copies it into the Vinegar data dir and opens it in Studio, then waits until MCP reports a Studio with an open place. Output is mirrored to `~/.local/state/roblox-dev/up.log`; Studio output goes to `studio.log` there. Concurrent calls queue on a lock.

| Exit code | Meaning | What to do |
|---|---|---|
| 0 | Ready | Call `list_roblox_studios` and use the `studio_id` |
| 1 | Failed (Rojo, build, or Studio never showed a place) | Read the last lines of `up.log`, fix the cause, call again |
| 3 | Studio runs but MCP sees no open place | Ask the owner. Closing Studio can lose unsaved work. After they agree, run `up.sh --restart` in a terminal and answer `y` |

Rules: never kill Studio yourself and never switch the place of a running Studio without the owner's confirmation. An already running, connected Studio is left alone, even if it has a different place open.

## Scripts
| Script | Purpose |
|---|---|
| `up.sh` | The entry point above |
| `rojo.sh status/start/stop/restart/build` | One `rojo serve`, and `build/game.rbxl` |
| `studio.sh status/start [file]/stop` | Launch Studio via Vinegar; `stop` asks for confirmation on a terminal |
| `mcp-check.sh`, `mcp_call.py` | MCP checks and a minimal stdio client for the bridge |
| `rojo-plugin-settings.sh [--apply]` | Rojo plugin options (`confirmationBehavior=Never`, `autoReconnect=true`); dry run by default, refuses while Studio runs, keeps a backup |

## Why the place is copied
The Vinegar flatpak can only read its own data dir, Documents and Pictures. A path under `~/Projects` is invisible to Studio, so `up.sh` copies the build to `~/.var/app/org.vinegarhq.Vinegar/data/vinegar/places/` first.

## Known limitation: opening the place
Studio starts and MCP connects, but passing the place file on the command line did not open it in tests
(`vinegar studio <path>` and `vinegar studio -task EditFile -localPlaceFile Z:\...` both left Studio on the start page;
Vinegar puts a literal `studio` argument before ours). Until a working launch form is found, open the staged
`~/.var/app/org.vinegarhq.Vinegar/data/vinegar/places/game.rbxl` once with File > Open from File. After that Studio stays up and
`up.sh` only checks it.

## Opening the cloud place ("CONTAINERS TEST")
Do not launch it by URI. `roblox-studio:1+launchmode:edit+task:EditPlace+placeId:...` without a universe id fails with
"We could not open the place [0]. Error fetching latest place version". `vinegar <word>` also passes `<word>` straight to Studio
(`vinegar kill` starts a Studio instead of killing one). After `up.sh` or a restart, pick the place by hand in the Studio start page
(My Experiences / Recent) once; Rojo reconnects on its own.

## One-time manual steps (cannot be done by command)
1. **Script Injection for the Rojo plugin.** Studio asks for it once per plugin and stores the answer in your Roblox account. Open Plugins > Manage Plugins > Rojo and allow script injection. The Rojo plugin already has auto-reconnect and no confirmation dialog.
2. **Enable Studio Access to API Services.** It is a place setting changed in Home > Game Settings > Security, and Roblox docs say these settings are not reachable by scripts. A generated `build/game.rbxl` does not carry it, and this project does not need real DataStore access in Studio, so leave it off.
3. The first Rojo connection to a place may need one click on Connect.

## What was verified
See the PR description; anything not listed there was not run.
