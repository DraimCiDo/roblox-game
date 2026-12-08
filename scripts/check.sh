#!/usr/bin/env bash
# Та же проверка, что в CI. Запускать перед каждым коммитом/PR.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> StyLua";  stylua --check src
echo "==> Selene";  selene src
mkdir -p build
echo "==> Rojo";    rojo build default.project.json -o build/check.rbxl
for t in requires snapshot perktree mop pipes saverecord monetization; do echo "==> Lune: $t"; lune run "tests/$t.luau"; done
echo "OK: все проверки пройдены"
