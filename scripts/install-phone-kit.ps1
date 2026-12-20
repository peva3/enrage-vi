param(
    [string]$Target = ''
)

$ErrorActionPreference = 'Stop'
$version = '0.3.0'
$url = "https://github.com/dazacode/phone-kit/releases/download/v$version/dazacode.phone-kit-$version.zip"
$expectedSha = '85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539'

if ([string]::IsNullOrWhiteSpace($Target)) {
    $repoRoot = Split-Path -Parent $PSScriptRoot
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($env:VODKA_DIR)) { $candidates += $env:VODKA_DIR }
    if (-not [string]::IsNullOrWhiteSpace($env:LARP_DIR)) { $candidates += $env:LARP_DIR }
    $candidates += (Join-Path $repoRoot 'Vodka')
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

$pluginsDir = Join-Path $Target 'plugins'
$hostDir = Join-Path $pluginsDir 'PhoneKit'
$scriptsDir = Join-Path $Target 'scripts'
$sdkDir = Join-Path $scriptsDir 'phone_kit\sdk'
$missing = @()
if (-not (Test-Path -LiteralPath (Join-Path $Target 'vise_core.dll'))) { $missing += 'vise_core.dll' }
if (-not (Test-Path -LiteralPath (Join-Path $scriptsDir 'lib\npc_director.luau'))) { $missing += 'scripts\lib\npc_director.luau' }
if ($missing.Count -gt 0) {
    throw "VISE is not installed in '$Target' (missing: $($missing -join ', ')). Install the VISE runner bundle first."
}

$work = Join-Path $env:TEMP "enrage-vi-phone-kit-$version"
$zip = Join-Path $work "dazacode.phone-kit-$version.zip"
$extract = Join-Path $work 'extracted'
if (Test-Path -LiteralPath $work) {
    Remove-Item -Recurse -Force -LiteralPath $work
}
New-Item -ItemType Directory -Force -Path $work | Out-Null

Write-Host "Downloading phone-kit $version from GitHub..."
try {
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -Headers @{ 'User-Agent' = 'enrage-vi-installer' }
} catch {
    throw "Could not download phone-kit $version from $url. Check your connection or install it manually from the release page. Error: $($_.Exception.Message)"
}

$actualSha = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
if ($actualSha -ne $expectedSha) {
    throw "phone-kit $version SHA-256 mismatch: expected $expectedSha, got $actualSha. Refusing to install."
}
Expand-Archive -LiteralPath $zip -DestinationPath $extract -Force
$root = Join-Path $extract 'dazacode.phone-kit'
$required = @(
    'plugins\phone-kit.asi',
    'plugins\PhoneKit\phone-kit-host.exe',
    'scripts\phone_kit_runtime.luau',
    'scripts\phone_kit\sdk\phone-kit.js',
    'scripts\phone_kit\sdk\phone-kit.css'
)
foreach ($rel in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $rel))) {
        throw "phone-kit archive is missing $rel"
    }
}

function Copy-IfChanged([string]$Source, [string]$Dest, [switch]$LockedWhenRunning) {
    if (Test-Path -LiteralPath $Dest) {
        $same = (Get-FileHash -Algorithm SHA256 -LiteralPath $Source).Hash -eq (Get-FileHash -Algorithm SHA256 -LiteralPath $Dest).Hash
        if ($same) {
            return
        }
    }
    try {
        Copy-Item -LiteralPath $Source -Destination $Dest -Force
    } catch {
        if ($LockedWhenRunning) {
            throw "Cannot update '$Dest' while the game is running. Close GTA VI/VODKA and run this installer again. ($($_.Exception.Message))"
        }
        throw
    }
}

New-Item -ItemType Directory -Force -Path $hostDir | Out-Null
Copy-IfChanged (Join-Path $root 'plugins\phone-kit.asi') (Join-Path $pluginsDir 'phone-kit.asi') -LockedWhenRunning
Copy-IfChanged (Join-Path $root 'plugins\PhoneKit\phone-kit-host.exe') (Join-Path $hostDir 'phone-kit-host.exe') -LockedWhenRunning
Copy-Item -LiteralPath (Join-Path $root 'scripts\phone_kit_runtime.luau') -Destination (Join-Path $scriptsDir 'phone_kit_runtime.luau') -Force
$patchScript = Join-Path $PSScriptRoot 'patch-phone-kit-input.ps1'
if (Test-Path -LiteralPath $patchScript) {
    & $patchScript -Path (Join-Path $scriptsDir 'phone_kit_runtime.luau')
} else {
    Write-Warning "patch-phone-kit-input.ps1 not found; PS5 controller input for the phone app will not work under VISE 0.9.1 + Kerosene."
}
New-Item -ItemType Directory -Force -Path $sdkDir | Out-Null
Copy-Item -Path (Join-Path $root 'scripts\phone_kit\sdk\*') -Destination $sdkDir -Recurse -Force
foreach ($lic in @('LICENSE-MIT', 'LICENSE-APACHE', 'NOTICE.md')) {
    $from = Join-Path $root $lic
    if (Test-Path -LiteralPath $from) {
        Copy-Item -LiteralPath $from -Destination (Join-Path $hostDir $lic) -Force
    }
}
# Remove any Mark-of-the-Web alternate data stream from the downloaded framework files.
foreach ($f in @(
    (Join-Path $pluginsDir 'phone-kit.asi'),
    (Join-Path $hostDir 'phone-kit-host.exe'),
    (Join-Path $scriptsDir 'phone_kit_runtime.luau')
)) {
    Unblock-File -LiteralPath $f -ErrorAction SilentlyContinue
}

Write-Host "Installed phone-kit $version into $Target"
Write-Host "  plugins: $pluginsDir\phone-kit.asi + PhoneKit\phone-kit-host.exe"
Write-Host "  scripts: $scriptsDir\phone_kit_runtime.luau + phone_kit\sdk\"
Write-Host "A Windows WebView2 runtime is required (Microsoft Edge WebView2 Runtime is present on Windows 11)."
