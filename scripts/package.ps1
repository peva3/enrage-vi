param(
    [switch]$SkipZip,
    [string]$Version = '0.1.0-alpha.6'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$mod = Join-Path $repo 'mod'
$dist = Join-Path $repo 'dist'

if ([string]::IsNullOrWhiteSpace($Version)) {
    throw 'Version must not be empty.'
}

$safety = Join-Path $PSScriptRoot 'validate-safety.ps1'
if (Test-Path -LiteralPath $safety) {
    & $safety
}

$stageName = "enrage-vi-v$Version"
$stage = Join-Path $dist $stageName
$scripts = Join-Path $stage 'scripts'
$lib = Join-Path $scripts 'lib'

if (Test-Path -LiteralPath $stage) {
    Remove-Item -Recurse -Force -LiteralPath $stage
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

$rootDocs = @(
    'README.md', 'INSTALL.md', 'LICENSE', 'CHANGELOG.md', 'CONTRIBUTING.md',
    'SECURITY.md', 'CODE_OF_CONDUCT.md', 'SUPPORT.md', 'DEEPDIVE.md',
    'THIRD_PARTY_NOTICES.md'
)
foreach ($doc in $rootDocs) {
    $src = Join-Path $repo $doc
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $stage $doc)
    }
}
foreach ($flat in @(
    @('docs\manual-test-checklist.md', 'MANUAL_TEST_CHECKLIST.md'),
    @('docs\safety-guardrails.md', 'SAFETY_GUARDRAILS.md'),
    @('docs\rdr2-enrage-compatibility-notes.md', 'RDR2_ENRAGE_COMPATIBILITY.md')
)) {
    $src = Join-Path $repo $flat[0]
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $stage $flat[1])
    }
}
$docsSrc = Join-Path $repo 'docs'
$docsDst = Join-Path $stage 'docs'
if (Test-Path -LiteralPath $docsSrc) {
    New-Item -ItemType Directory -Force -Path $docsDst | Out-Null
    Copy-Item -Path (Join-Path $docsSrc '*') -Destination $docsDst -Recurse -Force
}

$thirdPartySrc = Join-Path $repo 'third_party\phone-kit'
$thirdPartyDst = Join-Path $stage 'third_party\phone-kit'
if (Test-Path -LiteralPath $thirdPartySrc) {
    New-Item -ItemType Directory -Force -Path $thirdPartyDst | Out-Null
    Copy-Item -Path (Join-Path $thirdPartySrc '*') -Destination $thirdPartyDst -Recurse -Force
}

$toolsDir = Join-Path $stage 'tools'
New-Item -ItemType Directory -Force -Path $toolsDir | Out-Null
foreach ($tool in @('install-phone-kit.ps1', 'install-to-vodka.ps1', 'patch-phone-kit-input.ps1')) {
    $src = Join-Path $PSScriptRoot $tool
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $toolsDir $tool)
    }
}

$installText = @"
enRAGE VI v$Version (ALPHA / WORK IN PROGRESS) - install guide
================================================================

Status: loads in game on VODKA 0.8.1 + VISE 0.9.1 and open for testing.
Back up your Story Mode save before installing. Offline single-player only.

WHAT YOU NEED
- GTA VI Xbox Series build 1.0.2.1 (Story Mode) that you already own.
- A VISE-enabled runner folder (tested: VODKA 0.8.1 on Windows; VISE also
  supports larp-family layers): the folder containing vodka.exe/larp runtime,
  xinput1_4.dll, vise_core.dll, scripts\ and plugins\.
- VISE 0.9.1 installed in that runner folder:
  https://github.com/letilav0/VISE  (use vise-manage.py or Install-VISE.cmd;
  run: python vise-manage.py doctor --target "<RunnerFolder>")
- phone-kit 0.3.0 for the GRUDGE iFruit phone app (our installer downloads it
  from its official GitHub release and verifies its SHA-256).
- Microsoft Edge WebView2 Runtime (usually already present on Windows 11).
- Windows PowerShell for the .ps1 installers.

INSTALL (from this extracted release folder)
1. Close GTA VI / your runner.
2. Run the phone-kit installer (installs phone-kit + PS5 input patch):
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install-phone-kit.ps1 -Target "C:\path\to\Vodka"
3. Run the mod deploy script:
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install-to-vodka.ps1 -Target "C:\path\to\Vodka"
   (If you omit -Target, it tries VODKA_DIR / LARP_DIR, .\Vodka and
    C:\Games\GTA-VI\Vodka.)
4. Start GTA VI through your runner and load your backed-up Story Mode save.

MANUAL COPY (if you prefer not to run scripts)
- Copy scripts\enrage_vi.luau -> <RunnerFolder>\scripts\enrage_vi.luau
- Copy scripts\lib\evi_*.luau -> <RunnerFolder>\scripts\lib\evi_*.luau
- Copy scripts\phone_kit\apps\grudge\* -> <RunnerFolder>\scripts\phone_kit\apps\grudge\
- Run tools\install-phone-kit.ps1 to install phone-kit into the same folder.
  Do not delete VISE's own scripts\lib files or phone-kit runtime/SDK files.

WHERE FILES GO
<RunnerFolder>\
  plugins\phone-kit.asi
  plugins\PhoneKit\phone-kit-host.exe
  scripts\enrage_vi.luau
  scripts\phone_kit_runtime.luau        (from phone-kit installer + patch)
  scripts\lib\evi_*.luau                (10 modules)
  scripts\phone_kit\sdk\phone-kit.js
  scripts\phone_kit\sdk\phone-kit.css
  scripts\phone_kit\apps\grudge\app.json, index.html, icon.png

COMMON LAUNCHERS AND TOOLS
- VODKA 0.8.1 (Windows) is the tested runner; its launcher and vodka.exe use
  the runner folder above.
- larp / LarpCity-family layers: install VISE into that runner folder first,
  then pass its folder with -Target. Linux/Proton builds may need VISE's Linux
  loader steps and manual copies.
- VISE (required): provides the F4 fallback menu, native bridge and save blobs.
- phone-kit 0.3.0 (required for GRUDGE): https://github.com/dazacode/phone-kit
- ViceHook, Kerosene, ViceMenu, VIper Mod Manager, aVIary and Keystone are
  optional community tools and are NOT required by enRAGE VI. Keep the paths
  above intact if another manager organizes your mods.

IN GAME
- D-pad Up opens the phone; focus the GRUDGE tile and press Cross / A.
- Keyboard fallback in GRUDGE: arrows move, Enter selects, Esc/Backspace backs.
- Mouse clicking is not forwarded to phone apps.
- F8 toggles the enRAGE VI debug panel; F4 opens VISE Menu ->
  Extensions & Custom Menus -> enRAGE VI for fallback actions.
- Nearby street peds show nameplates; the nearest named ped gets a GREET
  prompt (press it to greet). F9 antagonizes the nearest named ped.
- Encounters open with a standoff: press the TALK DOWN prompt to de-escalate,
  or F9 to provoke/shake down. F8 shows phase, nerve and settings; toggles for
  Auto ambush, Calm while wanted and Fists-only live in F4 and GRUDGE LAB.
- Watch <RunnerFolder>\vise.log for [evi] and [phone-kit] lines; the first
  named peds log as "named ped: <Name>, <temper> <trade>".

ALPHA NOTES
- This is a work-in-progress alpha release. The alpha.6 encounter flow, wanted-state calm hold and settings toggles, plus the alpha.5 ambient scan,
  nameplates and greet/antagonize flow are offline-tested; live in-game
  verification (including the P1-P9 / S1-S9 / F1-F8 manual checklist) is
  still pending. Please report issues using the GitHub issue templates.
- Never upload game files, saves, VODKA/larp binaries or third-party mod
  binaries in issues. Keep a save backup outside the game folder.
- License: MIT (see LICENSE); third-party notices in THIRD_PARTY_NOTICES.md.
"@
Set-Content -LiteralPath (Join-Path $stage 'INSTALL.txt') -Value $installText -Encoding ASCII

if (-not $SkipZip) {
    $zipName = "$stageName.zip"
    $zip = Join-Path $dist $zipName
    if (Test-Path -LiteralPath $zip) {
        Remove-Item -Force -LiteralPath $zip
    }
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
    Set-Content -LiteralPath (Join-Path $dist "$zipName.sha256") -Value "$hash  $zipName" -Encoding ASCII
    Write-Host "Packaged $zip"
} else {
    Write-Host "Staged $stage"
}
