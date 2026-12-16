# Entry point for ShadowOfMemories.cmd and for launchers (Quiver, RecompLauncher).
#   --prepare --game <disc image>   build the game from your disc (scripts\setup.ps1)
#   --play, or nothing              start the built game
$Root = Split-Path -Parent $PSScriptRoot
$Exe = Join-Path $Root 'out\ShadowOfMemories.exe'
$prepare = $false; $game = $null
for ($i = 0; $i -lt $args.Count; $i++) {
  switch -Regex ($args[$i]) {
    '^--prepare$' { $prepare = $true }
    '^--game$'    { $i++; $game = $args[$i] }
    '^--game=(.+)$' { $game = $matches[1] }
  }
}
if ($prepare) {
  if (-not $game) { Write-Host 'Usage: ShadowOfMemories.cmd --prepare --game "<your disc image>"'; exit 2 }
  & (Join-Path $PSScriptRoot 'setup.ps1') -Disc $game
  if (-not $?) { exit 1 }
  exit 0
}
if (-not (Test-Path $Exe)) {
  Write-Host 'The game is not built yet. Run:'
  Write-Host '  ShadowOfMemories.cmd --prepare --game "<your disc image>"'
  exit 120
}
$p = Start-Process $Exe -WorkingDirectory (Split-Path $Exe) -PassThru -Wait
exit $p.ExitCode
