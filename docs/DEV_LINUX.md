# Dev automation on Linux (CachyOS, Vinegar)

Scripts live in `scripts/dev/`. Studio runs through the Vinegar flatpak (`org.vinegarhq.Vinegar`).

| Script | What it does | Status |
|---|---|---|
| `rojo.sh status/start/stop/restart/build` | One `rojo serve` on port 34872; `build` writes `build/game.rbxl` | checked: status, build, dry run |
| `studio.sh status/start [file]/stop` | Start Studio via Vinegar (optionally with a built `.rbxl`); `stop` asks for confirmation | Vinegar CLI calls unverified |
| `rojo-plugin-settings.sh [--apply]` | Sets `Rojo_confirmationBehavior=Never`, `Rojo_autoReconnect=true` in the plugin `settings.json`; dry run by default, refuses while Studio runs, keeps a backup | checked: status, build, dry run |
| `mcp-check.sh` | Checks the MCP wrapper and calls `list_roblox_studios` over stdio | unverified |

## What cannot be done by command
- **Script Injection**: stored in the Wine registry (Qt binary format). Enable it once by hand.
- **Enable Studio Access to API Services**: a universe setting on the Roblox site, not in the place file. Whether Open Cloud can set it is not confirmed.
- The first Rojo connection to a new place may still need one click.

## Notes
- Open the built `build/game.rbxl` instead of a live Team Create place.
- Never close Studio with unsaved work; `studio.sh stop` asks first.
