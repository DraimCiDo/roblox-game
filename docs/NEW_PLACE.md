# Moving the game into a fresh place

Use this to get a clean place (new Baseplate or a new published experience) with every mechanic: orders and containers, perks, mopping, saves, UI. Scripts **and** the lab map, terrain and lighting live in Git (`src/`, `assets/*.rbxm`) and reach Studio through Rojo, so nothing is copied by hand unless you changed the map in Studio after the last export (see the last section).

The server creates the rest at start-up: `ReplicatedStorage.Remotes`, the mopping station, the `Мытьё полов` folder, kit meshes (`Decor`), boards, effects, containers and loot. The `CorpaLoot` and `MopMarker` tags are set by code. In Edit mode the kit meshes are not visible; press Play.

Not verified in Studio: the steps follow the repository and its docs.

For hand-made maps, containers and item models see `docs/NEW_PLACE_MODELS.md`: it lists what the code reads and what it does not.

## Tools

Versions are pinned in `rokit.toml`: Rojo 7.7.1 (the Studio plugin must be the same version), Lune 0.11.1, StyLua 2.1.0, Selene 0.28.0. There are no Wally packages. Install with `rokit install`, then `rojo plugin install` (see `docs/SETUP.md`). `rojo serve` listens on port 34872. If `rojo plugin install` cannot find the Studio plugins folder (for example under Wine/Vinegar), install the plugin by hand and check its version.

## Option A: build a ready place file (recommended)
1. `git pull` on `main`, then `rokit install`.
2. `rojo build default.project.json -o build/game.rbxl` (`build/` is not committed).
3. Open `build/game.rbxl` in Studio. It holds `ServerScriptService.Server`, `ReplicatedStorage.Shared`, `StarterPlayerScripts.Client`, the lab model `CORPA — испытательная лаборатория`, terrain and lighting.
4. File → Save to Roblox As… and pick a **new** experience, or save locally.
5. Apply the settings below and run the checks.

For later code edits run `rojo serve` in the project root and Plugins → Rojo → Connect; edit files in `src/`, never scripts in Studio.

## Option B: live sync into a new empty Baseplate
1. In Studio create a Baseplate and delete the `Baseplate` part and the default `SpawnLocation` (the map has its own spawns and the part would overlap the hall).
2. `rojo serve`, then Plugins → Rojo → Connect. Rojo fills the same services as option A, including the map.
3. File → Save to keep the result.

## Option C: your own hand-made map
Use this only if the map in your test place differs from `assets/`.
1. In the old place save the model `CORPA — испытательная лаборатория` as `.rbxm` (right click → Save to File). Do not use the clipboard: the `KitPiece` attributes on the placeholders must survive or the kit meshes will not appear. Copy Terrain and Lighting separately. Do not copy scripts.
2. Put the model in Workspace of the new place with exactly that name; the server waits 10 s for it.
3. Check the sector contract (`assets/README.md`). `lune run scripts/map/check.luau` only reads `assets/CorpaLab.rbxm`; for your map export a `.rbxlx` and run `python scripts/export-studio-scene.py <file>.rbxlx` first.
4. Do **not** `rojo serve` the default project: it also syncs `assets/*.rbxm` over Workspace, Terrain and Lighting. Use a local, uncommitted project file with only the code trees (`ReplicatedStorage`, `ServerScriptService`, `StarterPlayer`), and `rojo serve` that file.

## Settings to repeat in the new place
- Game Settings → Security → **Enable Studio Access to API Services** (DataStore; works only in a published place).
- Game Settings → Places → max players **6** (`MaxPlayers` in `GameConfig`; the map has six sectors).
- Leave StreamingEnabled off; the client code is not written for streaming (not tested).
- The kit meshes load by `rbxassetid` from `src/server/Config/Kit.luau`. The new experience must belong to the same account or group as those assets, otherwise `Decor` warns and meshes are missing. Sounds are public Roblox assets.
- Optional Workspace attributes (Boolean, absent by default): `UseCloudDataInStudio` (real DataStore in Studio) and `UseStoreModels` (on by default; set false to skip loading item models from the Creator Store; needs the experience setting Allow Loading Third Party Assets).
- The game has no passes, badges or developer products yet, so nothing to recreate there. Team Create is not required.

## Saves
- Data is stored per experience (`PlayerData_v1`, ranking `LifetimeCoinsEarned_v1`), so a new experience starts empty. **Never change `DataStoreName`** without a team decision.
- In Studio, progress lives only in memory unless the place is published (`PlaceId ~= 0`) and `Workspace.UseCloudDataInStudio = true`. Guests (`UserId <= 0`) are always in memory.

## Checks after opening
1. Play: no `[World] Lab model not found`, no red errors, `ReplicatedStorage.Remotes` exists, the `Мытьё полов` folder appears in Workspace.
2. A sector is assigned on join and the spawn is inside it. Open the starter box, collect loot, sell an item at the storage, order the next container at the terminal.
3. Mopping: the station is in the hall near the path to sector 02 (`Rules.Mop.StationOffset`); E takes the mop, F opens upgrades, the bucket rinses it.
4. Perks (P), daily rewards for play time (G), settings (O), the two ranking terminals in the hall.
5. Test → Clients and Servers with 2 clients: separate sectors, other players' loot is hidden.
6. Saves: published place with `UseCloudDataInStudio`, leave with a half-opened container, rejoin, compare balance, items and queue.
7. Optional, no Studio: `./scripts/check.sh` (StyLua, Selene, Rojo build, four Lune tests).

## Hand-made map edits
Edits made in Studio are not in Git. To keep them, follow "Ручная правка в Studio" in `assets/README.md` (export `.rbxlx`, run `scripts/export-studio-scene.py`, then `lune run scripts/map/build.luau`). Anything changed in the old place after the last export (map geometry, terrain, lighting) has to be carried over by hand; scripts that exist only in the old place and not in `src/` do not move.
