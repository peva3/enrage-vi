param(
    [string]$Target = 'C:\Games\GTA-VI\Vodka'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$version = '0.3.0'
$url = "https://github.com/dazacode/phone-kit/releases/download/v$version/dazacode.phone-kit-$version.zip"
$expectedSha = '85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539'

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

New-Item -ItemType Directory -Force -Path $hostDir | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'plugins\phone-kit.asi') -Destination (Join-Path $pluginsDir 'phone-kit.asi') -Force
Copy-Item -LiteralPath (Join-Path $root 'plugins\PhoneKit\phone-kit-host.exe') -Destination (Join-Path $hostDir 'phone-kit-host.exe') -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts\phone_kit_runtime.luau') -Destination (Join-Path $scriptsDir 'phone_kit_runtime.luau') -Force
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
