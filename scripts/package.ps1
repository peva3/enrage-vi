param(
    [switch]$SkipZip
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$mod = Join-Path $repo 'mod'
$dist = Join-Path $repo 'dist'

$safety = Join-Path $PSScriptRoot 'validate-safety.ps1'
if (Test-Path -LiteralPath $safety) {
    & $safety
}
$stage = Join-Path $dist 'enrage-vi-poc'
$scripts = Join-Path $stage 'scripts'
$lib = Join-Path $scripts 'lib'

if (Test-Path $stage) {
    Remove-Item -Recurse -Force $stage
}
New-Item -ItemType Directory -Force -Path $lib | Out-Null

Copy-Item -LiteralPath (Join-Path $mod 'enrage_vi.luau') -Destination (Join-Path $scripts 'enrage_vi.luau')
Get-ChildItem -LiteralPath (Join-Path $mod 'lib') -Filter 'evi_*.luau' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $lib $_.Name)
}
$appSrc = Join-Path $mod 'phone_app\grudge'
$appDst = Join-Path $scripts 'phone_kit\apps\grudge'
if (Test-Path -LiteralPath $appSrc) {
    New-Item -ItemType Directory -Force -Path $appDst | Out-Null
    Copy-Item -Path (Join-Path $appSrc '*') -Destination $appDst -Recurse -Force
}
Copy-Item -LiteralPath (Join-Path $repo 'README.md') -Destination (Join-Path $stage 'README.md')
Copy-Item -LiteralPath (Join-Path $repo 'docs\manual-test-checklist.md') -Destination (Join-Path $stage 'MANUAL_TEST_CHECKLIST.md')
Copy-Item -LiteralPath (Join-Path $repo 'docs\safety-guardrails.md') -Destination (Join-Path $stage 'SAFETY_GUARDRAILS.md')
Copy-Item -LiteralPath (Join-Path $repo 'docs\rdr2-enrage-compatibility-notes.md') -Destination (Join-Path $stage 'RDR2_ENRAGE_COMPATIBILITY.md')
Copy-Item -LiteralPath (Join-Path $repo 'THIRD_PARTY_NOTICES.md') -Destination (Join-Path $stage 'THIRD_PARTY_NOTICES.md')
$thirdPartySrc = Join-Path $repo 'third_party\phone-kit'
$thirdPartyDst = Join-Path $stage 'third_party\phone-kit'
if (Test-Path -LiteralPath $thirdPartySrc) {
    New-Item -ItemType Directory -Force -Path $thirdPartyDst | Out-Null
    Copy-Item -Path (Join-Path $thirdPartySrc '*') -Destination $thirdPartyDst -Recurse -Force
}
$toolsDir = Join-Path $stage 'tools'
New-Item -ItemType Directory -Force -Path $toolsDir | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'install-phone-kit.ps1') -Destination (Join-Path $toolsDir 'install-phone-kit.ps1')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'patch-phone-kit-input.ps1') -Destination (Join-Path $toolsDir 'patch-phone-kit-input.ps1')

$installText = @"
enRAGE VI POC - install into a VISE-enabled VODKA folder
========================================================

1. Install VISE for VODKA (once), for example with VISE's vise-manage.py:
   python vise-manage.py install --target "C:\Games\GTA-VI\Vodka" --bundle VISE-Runner-Bundle-0.9.1-windows-x64.zip
   python vise-manage.py doctor --target "C:\Games\GTA-VI\Vodka"

2. Install the phone-kit dependency (required for the GRUDGE phone app):
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install-phone-kit.ps1 -Target "C:\Games\GTA-VI\Vodka"
   This downloads phone-kit 0.3.0 from its official GitHub release, verifies its SHA-256 and copies
   phone-kit.asi, PhoneKit\phone-kit-host.exe, phone_kit_runtime.luau and the phone-kit SDK into VODKA.
   See THIRD_PARTY_NOTICES.md and third_party\phone-kit\ for license/notice information.

3. Copy the scripts from this folder into the VODKA/VISE scripts folder:
   - scripts\enrage_vi.luau             -> <Vodka>\scripts\enrage_vi.luau
   - scripts\lib\evi_*.luau             -> <Vodka>\scripts\lib\evi_*.luau
   - scripts\phone_kit\apps\grudge\*    -> <Vodka>\scripts\phone_kit\apps\grudge\*
   Do not delete VISE's own scripts\lib files or phone-kit's files (phone_kit_runtime.luau, scripts\phone_kit\sdk\*).

4. Start GTA VI through VODKA (or its launcher). In game:
   - Open the phone (D-pad Up), select the GRUDGE tile and press A/Cross.
   - F8 toggles the enRAGE VI debug overlay.
   - F4 opens VISE Menu; open "Extensions & Custom Menus" -> "enRAGE VI" for fallback actions.
   - Before sharing, run the base-game safety checks S1-S9 in MANUAL_TEST_CHECKLIST.md; see SAFETY_GUARDRAILS.md for how the mod stays out of missions, cutscenes and scripted events.

From the repository root, scripts\install-to-vodka.ps1 automates step 3; scripts\install-phone-kit.ps1 automates step 2.
"@
Set-Content -LiteralPath (Join-Path $stage 'INSTALL.txt') -Value $installText -Encoding ASCII

if (-not $SkipZip) {
    $zip = Join-Path $dist 'enrage-vi-poc.zip'
    if (Test-Path $zip) {
        Remove-Item -Force $zip
    }
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
    $hash = (Get-FileHash -Algorithm SHA256 $zip).Hash.ToLowerInvariant()
    Set-Content -LiteralPath (Join-Path $dist 'enrage-vi-poc.zip.sha256') -Value "$hash  enrage-vi-poc.zip" -Encoding ASCII
    Write-Host "Packaged $zip"
} else {
    Write-Host "Staged $stage"
}
