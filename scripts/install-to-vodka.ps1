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

$appSrc = Join-Path $mod 'phone_app\grudge'
$appDst = Join-Path $scriptsDir 'phone_kit\apps\grudge'
if (Test-Path -LiteralPath $appSrc) {
    New-Item -ItemType Directory -Force -Path $appDst | Out-Null
    Copy-Item -Path (Join-Path $appSrc '*') -Destination $appDst -Recurse -Force
    Write-Host "  app:   $appDst (GRUDGE phone-kit app)"
}
$kitRuntime = Join-Path $scriptsDir 'phone_kit_runtime.luau'
$kitPlugin = Join-Path $Target 'plugins\phone-kit.asi'
$kitHost = Join-Path $Target 'plugins\PhoneKit\phone-kit-host.exe'
if (-not ((Test-Path -LiteralPath $kitRuntime) -and (Test-Path -LiteralPath $kitPlugin) -and (Test-Path -LiteralPath $kitHost))) {
    Write-Warning "phone-kit is not installed in '$Target'. The GRUDGE tile needs it. Run: powershell -NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\install-phone-kit.ps1`" -Target `"$Target`""
} else {
    Write-Host "  phone-kit dependency: present"
}
