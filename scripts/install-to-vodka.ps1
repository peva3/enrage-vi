param(
    [string]$Target = ''
)

$ErrorActionPreference = 'Stop'
$scriptDir = $PSScriptRoot
$repo = Split-Path -Parent $scriptDir

if ([string]::IsNullOrWhiteSpace($Target)) {
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($env:VODKA_DIR)) { $candidates += $env:VODKA_DIR }
    if (-not [string]::IsNullOrWhiteSpace($env:LARP_DIR)) { $candidates += $env:LARP_DIR }
    $candidates += (Join-Path $repo 'Vodka')
    $candidates += 'C:\Games\GTA-VI\Vodka'
    foreach ($candidate in $candidates) {
        if ((Test-Path -LiteralPath (Join-Path $candidate 'vise_core.dll'))) {
            $Target = $candidate
            break
        }
    }
    if ([string]::IsNullOrWhiteSpace($Target)) {
        throw "Runner folder not found. Pass -Target `"<folder containing vise_core.dll>`" (for example `"C:\Games\GTA-VI\Vodka`") or set VODKA_DIR / LARP_DIR."
    }
}

$scriptsDir = Join-Path $Target 'scripts'
$libDir = Join-Path $scriptsDir 'lib'

if (-not (Test-Path -LiteralPath (Join-Path $Target 'vise_core.dll'))) {
    throw "VISE is not installed in '$Target' (vise_core.dll missing). Install the VISE runner bundle for your VODKA/larp runner first; see INSTALL.md."
}
if (-not (Test-Path -LiteralPath (Join-Path $libDir 'npc_director.luau'))) {
    throw "VISE shared library '$libDir\npc_director.luau' is missing; install VISE before deploying enRAGE VI."
}

# Source layout can be either a git checkout (mod\...) or an extracted release
# archive (scripts\..., tools\install-to-vodka.ps1).
$modDir = Join-Path $repo 'mod'
if (Test-Path -LiteralPath (Join-Path $modDir 'enrage_vi.luau')) {
    $entrySrc = Join-Path $modDir 'enrage_vi.luau'
    $libSrc = Join-Path $modDir 'lib'
    $appSrc = Join-Path $modDir 'phone_app\grudge'
} else {
    $releaseScripts = Join-Path $repo 'scripts'
    $entrySrc = Join-Path $releaseScripts 'enrage_vi.luau'
    $libSrc = Join-Path $releaseScripts 'lib'
    $appSrc = Join-Path $releaseScripts 'phone_kit\apps\grudge'
    if (-not (Test-Path -LiteralPath $entrySrc)) {
        throw "Could not find enrage_vi.luau in '$modDir' or '$releaseScripts'. Run this script from the repository or an extracted release archive."
    }
}

New-Item -ItemType Directory -Force -Path $libDir | Out-Null
Copy-Item -LiteralPath $entrySrc -Destination (Join-Path $scriptsDir 'enrage_vi.luau') -Force
Get-ChildItem -LiteralPath $libSrc -Filter 'evi_*.luau' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $libDir $_.Name) -Force
}
Write-Host "Deployed enRAGE VI scripts into $scriptsDir"
Write-Host "  entry: $scriptsDir\enrage_vi.luau"
Write-Host "  libs:  $libDir\evi_*.luau"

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
    Write-Warning "phone-kit is not installed in '$Target'. The GRUDGE tile needs it. Run: powershell -NoProfile -ExecutionPolicy Bypass -File `"$scriptDir\install-phone-kit.ps1`" -Target `"$Target`""
} else {
    Write-Host "  phone-kit dependency: present"
}
