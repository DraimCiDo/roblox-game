# Own models in the new place: what the code reads

Companion to `docs/NEW_PLACE.md`. The team builds the map, the containers and the dropped items by hand; this file lists what the code **actually** expects from such models. Everything below is read from the source (file names in brackets); nothing was run in Studio.

**Short version**

| What | Does the code pick up a hand-made model? |
|---|---|
| Map (lab, sectors, hall) | Yes, if the names and counts below match. |
| Containers (box, crate, safe, cargo, secret) | **No.** Every container is built from parts in code (`server/Visuals/Containers/`) and its opening animation is tied to those parts. There is no hook to substitute a model. |
| Dropped items | **Only through a Roblox asset id**, and only by editing the `ASSETS` table in code. UI icons and collection shelves ignore it. |

Supporting hand-made containers or a different item pipeline is new code, not a model-naming question; it needs a decision (see the last section).

## 1. Map

Put the model in `Workspace`, named exactly `CORPA — испытательная лаборатория` (em dash). The server waits 10 s for it, then fails with `[World] Lab model not found` (`World.Build`). Scripts are not read from the map; do not copy any.

Direct children of the lab model (the server uses `FindFirstChild` / `GetChildren` on the model itself, not deep search, unless noted):

| Child | Count | Notes |
|---|---|---|
| `Сектор 01` … `Сектор 06` (class `Model`) | 6 | `Config.MaxPlayers` is 6. A missing sector is an assert. |
| `Указатель сектора 01` … `06` | 6 | sign in front of each sector; the server writes the owner name on its front face. |
| `Терминал рейтинга` | 2 | exactly two; the left one (smaller X) becomes the lobby ranking, the right one the global ranking. |
| `Светильник перехода`, `Светильник подхода` | any | the server adds a SurfaceLight. Optional. |
| `Перекрытие` | 0–1 | found with `FindFirstChild`; `Decor` clears terrain under it. Optional. |

Parts that must be direct children of each `Сектор 0N`, with the class `Part` (a `MeshPart` or `UnionOperation` with the same name does not count: `requirePart` / `authoredParts` check `IsA("Part")`):

| Part | Count | Notes |
|---|---|---|
| `SpawnLocation` | 1 | any `SpawnLocation` child; the entrance. |
| `Табло сектора` | 1 | owner name, both sides. |
| `Заказы`, `Склад`, `Коллекции` | 1 each | stations; the server adds a prompt on their −Z face. `Заказы` must contain `Матовый экран заказа`; `Коллекции` must contain `Панель каталогизации`. |
| `Пульт добычи`, `Индикация шлюза` | 1 each | |
| `Створка шлюза` | 4 | two lower, two upper (sorted by Y), each pair sorted by X. |
| `Опора над шахтой` | 1 | the pad height is taken from its top face. |
| `Точка входа в трубу`, `Верхняя точка подачи`, `Нижняя точка отвода` | 1 each | container route. |
| `Сигнал подачи`, `Сигнал отвода` | 1 each | |
| `Витрина 1` … `Витрина 8` | 1 each | slots follow `Containers.DisplaySizes`: six small, one large, one car. |
| `Складской модуль` | 10 | sorted by Y, then by Z relative to the spawn. |
| `Затвор Backrooms` (2), `Лампа Backrooms` (any) | optional | |
| `Светильник рабочей зоны`, `Рассеиватель витрин`, `Рассеиватель сервисного поста` | any | lights are added by the server. |
| `Панель экспозиции`, `Панель заказов`, `Панель склада` | optional | zone captions. |

Sizes, orientation (front is −Z) and the exact table are in `assets/README.md` ("Контракт сектора"); the list above is what `World.luau` asserts. Items worth knowing:

- Kit meshes (`Decor`) are made at run time from invisible placeholders carrying the attribute `KitPiece` (`server/World/Decor.luau`). Move the map as `.rbxm` (not via clipboard), otherwise the attributes are lost. Kit asset ids are in `server/Config/Kit.luau`; they load only if the new experience has the same owner.
- Do not leave a `Baseplate` part under the hall.
- Other tags: `CorpaLoot` and `MopMarker` are added by code; do not tag anything by hand.
- StreamingEnabled must stay off.

How to check a hand-made map without Studio: export `.rbxlx`, run `python scripts/export-studio-scene.py <file>.rbxlx`, then `lune run scripts/map/check.luau` (it reads `assets/CorpaLab.rbxm`, so it only checks your map after the export step overwrites it). In Studio: Play and look for `[World]` errors in Output.

## 2. Containers

Five kinds, in this order: `box`, `crate`, `safe`, `cargo`, `secret` (`shared/Config/Containers.luau`), plus one variant of each. `Containers.build` creates a new `Model` per order and fills it with parts; the animations (`boxStep`, `crateBreak`, `safeOpen`, `cargoUnlock`, `secretCharge`) move those specific parts by name and hinge data.

What this means for a hand-made container:

- A model placed in the map or in `ServerStorage` is **not** read. No folder, name or tag makes the code use it.
- The container appears at `Pad` (`sector pad = centre of the lower shutters, top of Опора над шахтой`), pivot height `CONTAINER_PIVOT_HEIGHT` (`server/World/Delivery.luau`), and is scaled while it travels through the pipe.
- Per-container behaviour that any replacement would have to reproduce: a `ProximityPrompt` / `ClickDetector` on interactive parts (enabled only at stage `sealed`, see `World.Sync`), the `Applied` / `Collapsed` / `Releasing` model attributes, and loot positions relative to the container (`loot.X`, `loot.Z`).

So the container models the team made can be used today only as visual reference. Using them in the game needs new code (section 4).

## 3. Dropped items

Item keys are fixed in `shared/Config/Items.luau` (38 keys: `ball`, `trash`, `bell` … `prism`). The key is saved in player data: **never rename it**. Each has `Size`: `small`, `large` or `car`. Names, size class and key are the only per-item data; prices and drop weights are in `server/Config/Loot.luau`.

How a model is chosen (`server/World/Items.luau`, `server/World/ItemAssets.luau`):

1. If `Workspace` has the Boolean attribute `UseStoreModels = true`, the server calls `InsertService:LoadAsset(id)` for every id in the `ASSETS` table in `ItemAssets.luau` (30 items; `rover`, `coupe`, `robot`, `crateGem`, `diamond`, `core`, `concept`, `anomaly`, `prism` have no id).
2. Otherwise, or when loading fails, the built-in procedural model from `shared/Models/ItemModels/` is used.

To use a hand-made item model today:

- Upload it to Roblox as a **Model** asset the server can load (same owner as the experience, or public) and replace the number for its key in `ASSETS`. This is a code edit; the id is not read from any config file or from the place.
- Everything is flattened on load (`prepare`): all `BasePart` descendants are moved into one new `Model`; scripts, sounds, joints, constraints, `ProximityPrompt`, `ClickDetector`, `Humanoid` are deleted; parts become `Anchored`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless`. Names, hierarchy, `PrimaryPart` and attachments/effects other than the ones above are not kept in any meaningful way; the pivot is reset.
- The model is scaled so its **longest side** equals 1.7 studs (`small`), 3.4 (`large`) or 5.5 (`car`), centred on X/Z with the base on Y = 0. Build it in any size; only the proportions and the choice of `small`/`large`/`car` matter.
- Orientation is not changed, and stands rotate the model so that its −Z side faces the aisle (`World.UpdateDisplays`). Model the front toward −Z (inference from that code; not tried).
- Do not rely on models having their own glow, sound or animation: the server adds a `Highlight` + `PointLight` by quality (`Items.addGlow`), the client floats and spins the model every frame (`LootController`, tag `CorpaLoot`, attributes `Rest`, `Settled`), and the pickup prompt is added to the first `BasePart`.
- The server sets on every item model: `ItemId`, `Quality`; loot also gets `Rest`, `Settled` and the tag `CorpaLoot`. Do not set these yourself.

What still shows the built-in model, even with `UseStoreModels = true`:

- Inventory and display icons on the client (`client/Visuals/ItemPreview.luau`) call `ItemModels.build` directly.
- The mini items on collection shelves for items not yet owned (`server/World/Sector/Collections.luau`).

If the team wants icons to match the hand-made models, that is new code.

## 4. Open decisions (need the owner, not guessed)

1. **Containers.** Options: (a) keep the procedural containers and use the team's models only as an art reference; (b) add a code path that loads a hand-made container model per kind, with a required part-name contract for its lid/walls/locks and a rule for the animation. (b) is a feature, with its own PR, and needs the per-kind part list from the people who built them.
2. **Items.** Options: (a) upload the models and edit `ASSETS` (small change; the models are loaded on the server only); (b) a data-driven folder, for example `ServerStorage.ItemTemplates.<key>` filled in the place, which needs a code change and a rule on who owns the models in the repository.
3. **Icons and collection shelves** for hand-made items (see section 3).
4. Whether the 9 items without an `ASSETS` id (`rover`, `coupe`, `robot`, `crateGem`, `diamond`, `core`, `concept`, `anomaly`, `prism`) get hand-made models too (`docs/ITEMS.md` says their list is temporary).

## 5. Checklist for a hand-made place

1. Map: names and counts from section 1; `Baseplate` removed.
2. Play: no `[World]` / `[Decor]` errors in Output.
3. Containers: the starter box opens and drops loot (still the built-in one).
4. Items: with `UseStoreModels = true` Output shows no `[ItemAssets] Failed to load the model` for the uploaded ids.
5. Two clients (Test → Clients and Servers): own sector each.
