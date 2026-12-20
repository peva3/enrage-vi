param(
    [switch]$SkipZip
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$mod = Join-Path $repo 'mod'
$dist = Join-Path $repo 'dist'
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
Copy-Item -LiteralPath (Join-Path $repo 'README.md') -Destination (Join-Path $stage 'README.md')
Copy-Item -LiteralPath (Join-Path $repo 'docs\manual-test-checklist.md') -Destination (Join-Path $stage 'MANUAL_TEST_CHECKLIST.md')

$installText = @"
enRAGE VI POC - install into a VISE-enabled VODKA folder
========================================================

1. Install VISE for VODKA (once), for example with VISE's vise-manage.py:
   python vise-manage.py install --target "C:\Games\GTA-VI\Vodka" --bundle VISE-Runner-Bundle-0.9.1-windows-x64.zip
   python vise-manage.py doctor --target "C:\Games\GTA-VI\Vodka"

2. Copy the scripts from this folder into the VODKA/VISE scripts folder:
   - scripts\enrage_vi.luau        -> <Vodka>\scripts\enrage_vi.luau
   - scripts\lib\evi_*.luau        -> <Vodka>\scripts\lib\evi_*.luau
   Do not delete VISE's own scripts\lib files (npc_director.luau, menu_bridge.luau, world_nav.luau, ...).

3. Start GTA VI through VODKA (or its launcher). In game:
   - F8 toggles the enRAGE VI debug overlay.
   - F4 opens VISE Menu; open "Extensions & Custom Menus" -> "enRAGE VI" for debug actions.

From the repository root, scripts\install-to-vodka.ps1 automates step 2.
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
