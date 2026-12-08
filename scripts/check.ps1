# Та же проверка, что в CI. Запускать перед каждым коммитом/PR.
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

Write-Host "==> StyLua"; stylua --check src; if ($LASTEXITCODE) { exit $LASTEXITCODE }
Write-Host "==> Selene"; selene src;         if ($LASTEXITCODE) { exit $LASTEXITCODE }
New-Item -ItemType Directory -Force -Path build | Out-Null
Write-Host "==> Rojo";   rojo build default.project.json -o build/check.rbxl; if ($LASTEXITCODE) { exit $LASTEXITCODE }
foreach ($t in "requires","snapshot","perktree","mop","pipes","saverecord","monetization") { Write-Host "==> Lune: $t"; lune run "tests/$t.luau"; if ($LASTEXITCODE) { exit $LASTEXITCODE } }
Write-Host "OK: все проверки пройдены"
