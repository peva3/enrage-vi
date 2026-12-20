param(
    [string]$Target = 'C:\Games\GTA-VI\Vodka'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$mod = Join-Path $repo 'mod'
$scriptsDir = Join-Path $Target 'scripts'
$libDir = Join-Path $scriptsDir 'lib'

if (-not (Test-Path -LiteralPath (Join-Path $Target 'vise_core.dll'))) {
    throw "VISE is not installed in '$Target' (vise_core.dll missing). Install the VISE runner bundle for VODKA first; see docs/manual-test-checklist.md."
}
if (-not (Test-Path -LiteralPath (Join-Path $libDir 'npc_director.luau'))) {
    throw "VISE shared library '$libDir\npc_director.luau' is missing; install VISE before deploying enRAGE VI."
}

New-Item -ItemType Directory -Force -Path $libDir | Out-Null
Copy-Item -LiteralPath (Join-Path $mod 'enrage_vi.luau') -Destination (Join-Path $scriptsDir 'enrage_vi.luau') -Force
Get-ChildItem -LiteralPath (Join-Path $mod 'lib') -Filter 'evi_*.luau' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $libDir $_.Name) -Force
}
Write-Host "Deployed enRAGE VI scripts into $scriptsDir"
Write-Host "  entry: $scriptsDir\enrage_vi.luau"
Write-Host "  libs:  $libDir\evi_*.luau"
