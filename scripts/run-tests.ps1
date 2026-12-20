param(
    [string]$ViseSdkRoot = $env:VISE_SDK_ROOT
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$mod = Join-Path $repo 'mod'

if ([string]::IsNullOrWhiteSpace($ViseSdkRoot)) {
    $candidates = Get-ChildItem -Path (Join-Path $env:TEMP 'opencode') -Directory -Filter 'vise-sdk' -ErrorAction SilentlyContinue
    foreach ($c in $candidates) {
        $exe = Get-ChildItem -Path $c.FullName -Recurse -Filter 'vise-mod-test.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($exe) {
            $ViseSdkRoot = Split-Path -Parent (Split-Path -Parent $exe.FullName)
            break
        }
    }
}

if ([string]::IsNullOrWhiteSpace($ViseSdkRoot) -or -not (Test-Path (Join-Path $ViseSdkRoot 'bin\vise-mod-test.exe'))) {
    throw "VISE offline SDK not found. Download VISE-Developer-SDK-0.9.1-windows-x64.zip from https://github.com/letilav0/VISE/releases, extract it, and pass -ViseSdkRoot <extracted folder> or set VISE_SDK_ROOT."
}

$exe = Join-Path $ViseSdkRoot 'bin\vise-mod-test.exe'
$lib = Join-Path $ViseSdkRoot 'scripts\lib'
$natives = Join-Path $ViseSdkRoot 'profiles\natives.1.0.2.1.json'
$plugin = Join-Path $ViseSdkRoot 'bin\vise-luau.asi'

Write-Host "Running enRAGE VI offline tests with $exe"
& $exe $mod --lib $lib --natives $natives --plugin $plugin
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

$safety = Join-Path $PSScriptRoot 'validate-safety.ps1'
if (Test-Path -LiteralPath $safety) {
    Write-Host ''
    Write-Host 'Running enRAGE VI safety validation...'
    & $safety
}
exit 0
