# AGENTS.md — инструкция для ИИ-агентов

Этот файл читают все ИИ-агенты проекта (Codex, Claude Code, Cursor, Copilot и др.).
Он — **главный источник правил**. `CLAUDE.md` лишь подключает его и добавляет детали для Claude.
Если правило здесь противоречит твоим привычкам — следуй правилу здесь.

---

## 1. Проект в двух словах

- Игра для **Roblox**. Язык — **Luau** (строгий режим, `--!strict`).
- Код живёт в Git (GitHub), в Studio попадает через **Rojo** (`default.project.json`).
- Инструменты закреплены в `rokit.toml`: Rojo (синхронизация/сборка), StyLua (формат), Selene (линтер), Wally (пакеты).
- Дизайн игры: `docs/GDD.md`. Архитектура: `docs/ARCHITECTURE.md`. Процесс: `docs/WORKFLOW.md`.

## 2. Золотые правила

1. **Файлы в `src/` — источник истины.** Никогда не создавай и не редактируй скрипты прямо в Studio (в том числе через MCP). Studio — только для запуска, осмотра и работы с картой.
2. **Сервер авторитетен.** Клиенту нельзя доверять ничего: деньги, урон, позиции, покупки решает сервер. Каждый аргумент Remote валидируется (скилл `new-remote`).
3. **Маленькие изменения.** Одна задача = одна ветка = один PR. Не делай попутный рефакторинг.
4. **Не гадай о дизайне.** Если механика не описана в `docs/GDD.md` или задаче — спроси человека, а не придумывай. Технические решения по мелочам принимай сам и упоминай их в PR.
5. **Never call work verified without evidence.** Run `scripts/check` and other checks only when the approved plan lists them; report what was not checked (no tools, no Studio) plainly.
6. **Никогда не выдумывай API Roblox.** Если не уверен в существовании метода/свойства — сверься с документацией (create.roblox.com/docs) или спроси.

## 3. Структура

```
src/
  server/            → ServerScriptService.Server
    Main.server.luau     entry point
    Services/            loaded automatically (Loader)
    Gameplay/ Economy/ World/ Visuals/ Network/   plain modules by domain
    Config/              server-only loot, balance and rules
  client/            → StarterPlayer.StarterPlayerScripts.Client
    Main.client.luau     entry point
    Controllers/         loaded automatically (Loader)
    UI/ Visuals/ Audio/  plain modules by domain
  shared/            → ReplicatedStorage.Shared (visible to server and client!)
    Catalog.luau         read API and rules over Config
    Config/              editable content (no secrets); Config/Texts/ for player-visible strings
    Network/Remotes.luau the only registry of remotes
    Models/ Types.luau Loader.luau Util/
tests/               Lune checks (link check, rules snapshot)
Packages/            Wally packages (generated: do not edit or commit)
docs/                docs, GDD, decisions (ADR); docs/CONFIG.md says what to edit where
.claude/skills/      step-by-step instructions for typical tasks (for all agents)
```

Жизненный цикл модуля: `Loader` делает `require` всех детей папки → `:Init()` у всех → `:Start()` у всех (каждый в своём потоке). Подробно — скилл `new-module`.

## 4. Команды

| Действие | Команда |
|---|---|
| Установить инструменты | `rokit install` |
| Установить пакеты | `wally install` |
| Живая синхронизация со Studio | `rojo serve` (+ плагин Rojo в Studio → Connect) |
| Sourcemap для luau-lsp | `rojo sourcemap default.project.json -o sourcemap.json` |
| Форматировать | `stylua src` |
| Полная проверка (как в CI) | `./scripts/check.sh` или `./scripts/check.ps1` |
| Собрать place-файл | `rojo build default.project.json -o build/game.rbxl` |
| Пересобрать оформление карты в `assets/` | `lune run scripts/map/build.luau` |
| Link check and rules snapshot | `lune run tests/requires.luau`, `lune run tests/snapshot.luau`, `lune run tests/perktree.luau`, `lune run tests/mop.luau`, `lune run tests/pipes.luau`, `lune run tests/saverecord.luau`, `lune run tests/monetization.luau`, `lune run tests/daily.luau`, `lune run tests/startprotection.luau`, `lune run tests/admin.luau` |
| Progression pace | `lune run scripts/balance.luau` |

## 5. Стиль кода

- Первая строка каждого файла — `--!strict`. Типы у параметров и возвращаемых значений публичных функций.
- Именование: `PascalCase` — модули, типы, методы сервисов; `camelCase` — локальные переменные и функции; `SCREAMING_SNAKE_CASE` — константы.
- Расширение файлов — `.luau`. Скрипты: `*.server.luau`, `*.client.luau`; модули — просто `*.luau`.
- Сервисы Roblox получаем через `game:GetService("...")` в начале файла. Никаких `game.Workspace`, `workspace.X.Y` без `WaitForChild` на клиенте.
- Только `task.wait/spawn/delay/defer`. Запрещены устаревшие `wait()`, `spawn()`, `delay()`.
- Никаких глобальных переменных и `_G` / `shared`.
- Состояние модуля — локальные переменные модуля, публичный API — методы таблицы.
- Comments are not allowed in code. Messages and identifiers are in English.
- Каждая таблица вида `{ [Player]: ... }` чистится в `Players.PlayerRemoving`.
- Player-visible strings go to `shared/Config/Texts/`, tunable numbers to the configs listed in `docs/CONFIG.md`.
- Ошибки, которые надо видеть, — `warn(...)` с префиксом `[ИмяМодуля]`. Отладочные `print` в PR не оставлять.

## 6. Безопасность и данные

- Всё в `src/shared/` и `ReplicatedStorage` видно эксплойтерам. Секреты, формулы наград, античит — только в `src/server/`.
- Сохранения — только через `PlayerDataService`. Изменение схемы → скилл `datastore-change`. **Никогда** не меняй `DataStoreName` без решения команды.
- Ключи API, cookies, токены в репозиторий не коммитить. Если нашёл — сообщи человеку.
- Не вставляй код и модели из Toolbox / сторонних источников без согласования.

## 7. Git и PR

- Работа ведётся в ветках: `feat/<кратко>`, `fix/<кратко>`, `chore/...`, `docs/...`. В `main` напрямую не пушить. GitHub это технически не запрещает (бесплатный тариф), поэтому правило абсолютное: хук `.githooks/pre-push` не обходить (`--no-verify` запрещён).
- Commits use Conventional Commits in English: `feat(shop): add Robux purchase`.
- Запрещено: `git push --force` в общие ветки, `git reset --hard` без просьбы, переписывание чужой истории, коммит `Packages/`, `*.rbxl`, `sourcemap.json`.
- PRs follow `.github/pull_request_template.md` (Problem / Changes / Verification / Risks); put the Studio reproduction steps under Verification.
- Агент не мержит PR сам. Мерж — после ревью человека и зелёного CI.
- Новые зависимости (Wally) — только после согласования с командой.
- Мерж только Squash and merge; заголовок PR становится сообщением коммита — пиши его в стиле Conventional Commits.
- Labels `area:*`, `data-schema`, `documentation`, `chore` are applied automatically by changed files. Tasks labeled `ai:ready` may be taken; do not take `needs-design` or `blocked`. The `ai:made` label is not applied unless the owner asks.

## 8. Скиллы (пошаговые инструкции)

Перед типовой задачей открой и выполни соответствующий файл. Claude Code подгружает их автоматически; **Codex и другие агенты — читают вручную**.

| Задача | Файл |
|---|---|
| Новый сервис или контроллер | `.claude/skills/new-module/SKILL.md` |
| Сетевое взаимодействие клиент↔сервер | `.claude/skills/new-remote/SKILL.md` |
| Изменение сохраняемых данных | `.claude/skills/datastore-change/SKILL.md` |
| Проверка перед коммитом / PR | `.claude/skills/pre-pr-check/SKILL.md` |
| Работа со Studio через MCP | `.claude/skills/studio-mcp/SKILL.md` |

Нашёл повторяющийся процесс без скилла — предложи человеку добавить новый.

## 9. MCP

- `Roblox_Studio` — встроенный MCP-сервер Roblox Studio: осмотр места, выполнение Luau, плейтест, Output, имитация ввода, генерация ассетов. Каждый вызов требует `studio_id` (из `list_roblox_studios`). Правила — скилл `studio-mcp` (в частности: `multi_edit` не применять к скриптам из `src/`), настройка — `docs/MCP.md`.
- GitHub — через `gh` CLI (issues, PR, CI-статус).
- Если MCP недоступен, не притворяйся, что проверил. Опиши человеку шаги ручной проверки.

## 10. Работа нескольких агентов одновременно

- Один агент = одна задача = одна ветка (лучше — отдельный `git worktree`).
- Перед началом: `git fetch && git status` — убедись, что ветка свежая и рабочая копия чистая.
- Не трогай файлы вне своей задачи. Конфликт в общих файлах (`Remotes.luau`, `Types.luau`, `GameConfig.luau`) — добавляй, не переписывай чужое.
- Studio открыт один на машину: плейтест через MCP одновременно запускает только один агент.

## 11. Формат отчёта агента

По завершении задачи кратко:
1. Что сделано (файлы).
2. Как проверено (команды, плейтест) — и **что не проверено**.
3. Принятые решения и открытые вопросы для человека.

## 12. Обновление этого файла

Правила меняются через PR в `AGENTS.md`. Если человек дал тебе в чате постоянное правило для проекта — предложи внести его сюда.

<!-- ai-rules:start -->
## Working rules

- Reply in the owner's language, minimal: result only, no narration, recap or filler.
- Code, commits, PRs and repo files are in English. Never write comments or docstrings in code.
- Read only what the task needs: search symbols with rg, read bounded ranges, skip vendored, build, generated and large asset files, and open no docs unrelated to the task.
- Code task: change code and its tests only. Docs task: change docs only.
- Smallest complete change: no refactors, extra features or unrequested abstractions.
- Never guess APIs, signatures or commands; verify them in the repository. Run the project's checks after changes, report only failures, never call unrun checks verified.
- Commits: author and committer `DraimCiDo <53317146+DraimCiDo@users.noreply.github.com>`, set in repository-local config only. No AI attribution, `Co-authored-by`, session links or "Generated with/by" lines in commits, PRs or comments; CI guard rejects them.
- Ask before: merge, release or deploy, destructive operations, new dependencies, schema or saved-data format changes.
<!-- ai-rules:end -->
