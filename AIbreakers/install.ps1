$ErrorActionPreference = 'Stop'
$dest = Join-Path $env:LOCALAPPDATA 'AIbreakersAnimation'
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item "$PSScriptRoot\*" $dest -Recurse -Force
$codex = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
foreach ($root in @((Join-Path $HOME '.agents\skills'),(Join-Path $codex 'skills'),(Join-Path $HOME '.claude\skills'))) {
 New-Item -ItemType Directory -Force $root | Out-Null
 Get-ChildItem "$dest\skills" -Directory | ForEach-Object { Copy-Item $_.FullName $root -Recurse -Force }
}
Write-Host "Installed at $dest. Restart Codex and Claude Code. Read README.md."
