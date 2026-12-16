<#
Builds Shadow of Memories for Windows from your own disc image.

  powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 -Disc "D:\path\Shadow of Memories.iso"

Needs: Git, Python 3.10+, and Visual Studio 2022 or later with the
"Desktop development with C++" workload (it brings CMake and Ninja).

Steps, all inside this repository folder:
  1. checks the disc image against the supported dump (skip with -AnyDisc)
  2. clones xboxrecomp v0.19.0 into .\xboxrecomp and applies two patches:
     the Direct3D 11 renderer from the Enter the Matrix recomp (downloaded
     from that project, not included here) and this port's own changes
  3. unpacks the disc into .\game
  4. translates default.xbe to C in port\src\recomp\gen
  5. builds port\build\ShadowOfMemories.exe
  6. copies the exe and the game files to .\out

Nothing from the disc leaves your PC, and none of it belongs in this repo.
#>
param(
  [Parameter(Mandatory=$true)][string]$Disc,
  [switch]$AnyDisc,
  [switch]$SkipRegen
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Known = 'df3853ce7ee4b65ac21aa934985358d154fba122a916f2df1bdc882661220e50'  # Europe (En,Fr,De,Es,It), full ISO
$XbrTag = 'v0.19.0'
$EtmPatch = 'https://raw.githubusercontent.com/jeremybris/enter-the-matrix-recomp/626e53daecd36ef18a6836c1c37b75a39245d3e3/patches/xboxrecomp-etm.patch'

$script:StepNo = 0
function Step($m) {
  # "progress <0..1> <text>" lines are read by launchers (Quiver, RecompLauncher)
  Write-Host ("progress {0:0.00} {1}" -f ($script:StepNo / 7), $m)
  $script:StepNo++
  Write-Host "`n== $m" -ForegroundColor Cyan
}
function Run($exe) {
  & $exe @args
  if ($LASTEXITCODE -ne 0) { throw "$exe failed (exit $LASTEXITCODE)" }
}

# 1. Disc
Step 'Checking the disc image'
if (-not (Test-Path $Disc)) { throw "No file at $Disc" }
$Disc = (Resolve-Path $Disc).Path
$hash = (Get-FileHash -Algorithm SHA256 $Disc).Hash.ToLower()
if ($hash -ne $Known) {
  if (-not $AnyDisc) { throw "This image (SHA-256 $hash) is not the supported European disc. Use -AnyDisc to try it anyway." }
  Write-Warning 'Unsupported disc image: continuing because of -AnyDisc.'
} else { 'Supported disc: Shadow of Memories (Europe) (En,Fr,De,Es,It)' }

# 2. Toolkit
$Xbr = Join-Path $Root 'xboxrecomp'
if (-not (Test-Path $Xbr)) {
  Step "Cloning xboxrecomp $XbrTag"
  Run git clone --quiet --branch $XbrTag https://github.com/sp00nznet/xboxrecomp.git $Xbr
  Step 'Applying the Enter the Matrix D3D11 patch, then this port''s patch'
  $etm = Join-Path $Xbr 'xboxrecomp-etm.patch'
  Invoke-WebRequest -UseBasicParsing $EtmPatch -OutFile $etm
  Run git -C $Xbr apply --whitespace=nowarn $etm
  Remove-Item $etm
  Run git -C $Xbr apply --whitespace=nowarn (Join-Path $Root 'patches\xboxrecomp-som.patch')
} else { Step 'xboxrecomp already present: leaving it as it is' }

# 3. Disc files
$Game = Join-Path $Root 'game'
Push-Location $Xbr
try {
  if (-not (Test-Path (Join-Path $Game 'default.xbe'))) {
    Step 'Unpacking the disc into .\game'
    Run python -m tools.xiso unpack $Disc -o $Game
  }
  $Xbe = Join-Path $Game 'default.xbe'

  # 4. Translate the game's code to C
  $Gen = Join-Path $Root 'port\src\recomp\gen'
  if (-not $SkipRegen -or -not (Test-Path $Gen)) {
    Step 'Translating default.xbe to C (several minutes)'
    $Sections = 'WMVDEC,D3D,D3DX,DSOUND,WMADECXM,WMADEC,XGRPH,XPP,DOLBY'
    Run python -m tools.xbe_parser $Xbe --json (Join-Path $Game 'default_analysis.json')
    Run python -m tools.disasm $Xbe --text-only --extra-sections $Sections --seed-functions (Join-Path $Root 'seeds.json') --force
    python -m tools.func_id $Xbe > (Join-Path $Root 'func_id.log')
    Run python -m tools.abi_analysis $Xbe
    if (Test-Path $Gen) { Remove-Item -Recurse -Force $Gen }
    New-Item -ItemType Directory -Force $Gen | Out-Null
    Run python -m tools.recomp $Xbe --all --split 120 --split-functions 1200 --game-name 'Shadow of Memories' --exclude-manual (Join-Path $Root 'port\src\som_overrides.c') --gen-dir $Gen
  }
} finally { Pop-Location }

# 5. Build
Step 'Building with Visual Studio'
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) { throw 'Visual Studio not found (no vswhere.exe).' }
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio with the C++ workload not found.' }
cmd /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && set" | ForEach-Object {
  if ($_ -match '^([^=]+)=(.*)$') { Set-Item "env:$($matches[1])" $matches[2] }
}
$Port = Join-Path $Root 'port'
$Build = Join-Path $Port 'build'
Run cmake -S $Port -B $Build -G Ninja -DCMAKE_BUILD_TYPE=Release
Run cmake --build $Build

# 6. Output
Step 'Copying the game to .\out'
$Out = Join-Path $Root 'out'
New-Item -ItemType Directory -Force $Out | Out-Null
Copy-Item (Join-Path $Build 'ShadowOfMemories.exe') $Out -Force
if (-not (Test-Path (Join-Path $Out 'game'))) { Copy-Item -Recurse $Game (Join-Path $Out 'game') }
"`nDone: $Out\ShadowOfMemories.exe"
