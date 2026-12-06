# Moving the game into a fresh place

Use this when you want a clean place (new Baseplate or a new published experience) with all game code, the lab map, terrain and lighting. All scripts and the map come from Git through Rojo, so nothing is copied by hand.

## Option A: build a ready place file (no Studio connection)
1. `git pull` on `main`, then `rokit install` and `wally install`.
2. `rojo build default.project.json -o build/game.rbxl`.
3. Open `build/game.rbxl` in Studio. It already holds `ServerScriptService.Server`, `ReplicatedStorage.Shared`, `StarterPlayerScripts.Client`, the lab model `CORPA — испытательная лаборатория`, terrain and lighting.
4. Save it as your new place (File → Save to Roblox, or Save As).

## Option B: live sync into a new empty place
1. In Studio create a new Baseplate and delete the default `Baseplate` part and `SpawnLocation`, so only the sector spawns are used.
2. `rojo serve`, then Plugins → Rojo → Connect. Rojo fills the same services as in option A.
3. Rojo sync does not write into the open place permanently; use File → Save to keep the result.

## Settings to repeat in the new place
- Game Settings → Security → enable **Studio Access to API Services** (DataStore).
- Publish the place if you test with real DataStore or several players. **Never change `DataStoreName`** in `PlayerDataService` without a team decision, or players lose their saves.
- Game Settings → Avatar/Players: keep what the old place used (max players per server, if you changed it).
- Pass IDs, badges, developer products and group settings belong to the experience, not to the place file, so a new experience needs them recreated and the IDs updated in the config.

## Checks after opening
1. Press Play: Output must show no `[World] Lab model not found` and no red errors; `ReplicatedStorage.Remotes` appears.
2. A sector is assigned on join, the spawn is inside it, the hall and terminals are visible.
3. Mine a container, open it, sell an item, mop a floor, open the perk tree.
4. Run `lune run scripts/map/check.luau` to confirm the sector contract if you edit the map by hand.

## Hand-made map edits
Edits made in Studio are not in Git. To keep them, follow "Ручная правка в Studio" in `assets/README.md` (export `.rbxlx`, then `scripts/export-studio-scene.py`).
