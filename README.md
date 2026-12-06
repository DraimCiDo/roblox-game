# Roblox Game

"Container Opening Simulator" for Roblox, set in the CORPA laboratory. Orders arrive as containers, the player opens them, sorts the loot, sells it and spends coins on perks. Code is Luau (`--!strict`), lives in Git and reaches Roblox Studio through [Rojo](https://rojo.space). The lab map, terrain and lighting are stored in `assets/` and synced the same way.

The game design lives in [docs/GDD.md](docs/GDD.md) and the numbers in [docs/ECONOMY.md](docs/ECONOMY.md).

## Gameplay

- **Orders and containers.** Buy an order, wait for the delivery, break the seal, open the container and collect the loot. Five container types (cardboard box, crate, safe, cargo, secret) unlock as the laboratory level grows with the number of opened containers.
- **Loot.** Items have quality, can be sold, stored in the warehouse or put in the gallery for collections.
- **Safe.** Opened with a three-pin mini-game: stop the pointer in the green zone, each pin is faster and narrower.
- **Perks.** A tree of 42 perks (171 levels) in seven branches. Each level needs its parent perk, coins and a number of opened containers.
- **Mopping.** Side income in the central hall: take the mop, clean dirty spots (normal, big, stubborn and rush), rinse the mop in the bucket and buy mop upgrades. The reward is capped per hour to prevent farming.
- **Also:** daily reward, rankings, drop effects, tutorial hints. Controls: `P` perks, `G` reward, `O` settings.
- Not implemented yet: monetization (Robux purchases).

## Quick start

Requires [Rokit](https://github.com/rojo-rbx/rokit) and Roblox Studio. Full setup from scratch: [docs/SETUP.md](docs/SETUP.md).

```bash
git config core.hooksPath .githooks   # blocks direct pushes to main
rokit install                         # tools pinned in rokit.toml
rojo plugin install                   # Rojo plugin for Studio, same version as the CLI
rojo serve                            # then in Studio: Plugins -> Rojo -> Connect
```

Press Play. Progress lives in memory in Studio unless `Workspace.UseCloudDataInStudio` is set (see [docs/GDD.md](docs/GDD.md)).

To get a standalone place file or to move the game into a new place, see [docs/NEW_PLACE.md](docs/NEW_PLACE.md):

```bash
rojo build default.project.json -o build/game.rbxl
```

## Tools

Versions are pinned in `rokit.toml`: Rojo 7.7.1 (the Studio plugin must match), Lune 0.11.1, StyLua 2.1.0, Selene 0.28.0, Wally 0.3.2. There are no Wally packages at the moment.

## Repository layout

```
src/server/    ServerScriptService.Server   services, gameplay, world, server-only config
src/client/    StarterPlayerScripts.Client  controllers, UI, visuals, audio
src/shared/    ReplicatedStorage.Shared     catalog, content configs, texts, remotes, types
assets/        map, terrain and lighting models (.rbxm), synced by Rojo
tests/         Lune checks
scripts/       check scripts, balance calculator, map builder
docs/          documentation and decisions (ADR)
```

Saves go only through `PlayerDataService`: retries, autosave, a session lock and schema version 3 with migration from older saves. Details are in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Checks

```bash
./scripts/check.sh     # Windows: ./scripts/check.ps1
```

This runs StyLua, Selene, a Rojo build and the Lune tests (`requires`, `snapshot`, `perktree`, `mop`, `saverecord`). The same runs in GitHub Actions for every PR. After an intended content or balance change update the snapshot with `lune run tests/snapshot.luau --update` and review the diff. Progression pace: `lune run scripts/balance.luau`.

## Documentation

| Document | Contents |
|---|---|
| [AGENTS.md](AGENTS.md) | Rules for AI agents (Codex, Claude Code and others), useful for people too |
| [CLAUDE.md](CLAUDE.md) | Additions for Claude Code |
| [docs/SETUP.md](docs/SETUP.md) | Environment setup |
| [docs/WORKFLOW.md](docs/WORKFLOW.md) | Git, branches, PRs, working with AI |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | How the code is organized |
| [docs/CONFIG.md](docs/CONFIG.md) | What to edit where (content, prices, texts) |
| [docs/GDD.md](docs/GDD.md) | Game design document |
| [docs/ECONOMY.md](docs/ECONOMY.md) | Economy, perk tree and progression pace |
| [docs/ITEMS.md](docs/ITEMS.md) | Items and Creator Store references |
| [docs/AUDIO.md](docs/AUDIO.md) | Sounds |
| [docs/NEW_PLACE.md](docs/NEW_PLACE.md) | Moving the game into a new place |
| [docs/MCP.md](docs/MCP.md) | Connecting Roblox Studio to AI through MCP |
| [docs/decisions/](docs/decisions) | Architecture decisions (ADR) |

## Contributing

Work in a branch (`feat/...`, `fix/...`, `docs/...`), never push to `main`, and open a PR following [the template](.github/pull_request_template.md). Scripts are edited only in `src/`, never in Studio. Commits use Conventional Commits in English. Merge is Squash and merge after review and green CI.
