param(
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot)
)

# Static safety gate for enRAGE VI.
# Fails the build/test/package when mod source uses an unaudited game native,
# mutates base-game state, breaks the pure-core boundary, or changes the
# story-save blob budget beyond VISE's documented limits.

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $RepoRoot).Path
$modRoot = Join-Path $root 'mod'
$errors = New-Object System.Collections.Generic.List[string]

# Audited native allowlist. Every entry is read-only or only touches actors
# spawned and owned by this mod (the three companion setup natives below).
$allowedNatives = @{
    'ANIMSCENE::_IS_CUTSCENE_PLAYING' = 'read cutscene state for safety gate'
    'AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE' = 'reuse existing ambient voice contexts'
    'CAMERA::IS_SCREEN_FADED_OUT' = 'read screen fade state for safety gate'
    'CAMERA::IS_SCREEN_FADING_IN' = 'read screen fade state for safety gate'
    'CAMERA::IS_SCREEN_FADING_OUT' = 'read screen fade state for safety gate'
    'CLOCK::GET_CLOCK_HOURS' = 'read in-game hour for day rollover'
    'ENTITY::DOES_ENTITY_EXIST' = 'validate a tracked handle'
    'ENTITY::GET_ENTITY_COORDS' = 'read player/tracked ped position'
    'ENTITY::GET_ENTITY_HEADING' = 'read player heading for spawn offset'
    'ENTITY::GET_ENTITY_HEALTH' = 'read tracked ped health'
    'ENTITY::GET_ENTITY_MODEL' = 'read ambient ped model hash'
    'ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY' = 'attribute damage to the player'
    'ENTITY::IS_ENTITY_A_MISSION_ENTITY' = 'exclude mission/random-event peds from adoption'
    'ENTITY::IS_ENTITY_DEAD' = 'fallback dead check'
    'PED::GET_CLOSEST_PED' = 'find nearby ambient ped for adoption'
    'PED::GET_PED_NEARBY_PEDS' = 'read-only nearby ped list for ambient identity and nameplates'
    'PED::GET_PED_GROUP_INDEX' = 'read player group for recruited companion'
    'PED::GET_PED_RELATIONSHIP_GROUP_HASH' = 'read player relationship group for companion'
    'PED::IS_PED_A_PLAYER' = 'exclude player peds from adoption'
    'PED::IS_PED_DEAD_OR_DYING' = 'read tracked ped death state'
    'PED::IS_PED_HUMAN' = 'exclude non-human peds from adoption'
    'PED::IS_PED_IN_ANY_VEHICLE' = 'exclude vehicle peds and gate vehicle spawning'
    'PED::IS_PED_IN_COMBAT' = 'skip peds already fighting the player'
    'PED::SET_PED_AS_GROUP_MEMBER' = 'own spawned companion joins player group'
    'PED::SET_PED_CONFIG_FLAG' = 'own spawned companion config flag 222'
    'PED::SET_PED_RELATIONSHIP_GROUP_HASH' = 'own spawned companion shares player relationship'
    'PLAYER::GET_PLAYER_INDEX' = 'read local player index for safety gate'
    'PLAYER::GET_PLAYER_WANTED_LEVEL' = 'read wanted level for calm-while-wanted safety hold'
    'PLAYER::IS_PLAYER_PLAYING' = 'read player alive/playing state for safety gate'
    'PLAYER::PLAYER_PED_ID' = 'read local player ped handle'
}

$forbiddenSourcePatterns = @(
    'SET_PLAYER_CONTROL', 'SET_PLAYER_MODEL', 'CHANGE_PLAYER_PED', 'SET_PLAYER_INVINCIBLE',
    'DELETE_PED', 'DELETE_ENTITY', 'SET_ENTITY_AS_MISSION_ENTITY', 'CREATE_PED',
    '_FLOW_RUN', '_FLOW_PASS_NODE', '_START_NEW_STORY_MODE', '_CONTINUE_STORY_MODE',
    'SET_GAME_PAUSED', 'PAUSE_CLOCK', 'SET_CLOCK_TIME', 'SET_WEATHER', 'SET_TIME_SCALE',
    'DISABLE_ALL_CONTROL_ACTIONS', 'CLEAR_PED_TASKS', 'TASK_COMBAT_PED', 'SET_ENTITY_COORDS',
    'SET_ENTITY_HEALTH', 'SUPPRESS_CRIME', 'SET_WANTED', 'ADD_SHOCKING_EVENT',
    'REMOVE_ALL_SHOCKING_EVENTS', 'vise.story.run_flow', 'vise.story.pass_node',
    'vise.story.flow_status'
)

$requiredRuntimeMarkers = @(
    'game_busy', 'ped_eligible', 'damaged_by_player', '_enter_safety_pause',
    '_ambient_eligible', '_is_own_actor', 'SAFETY_BLOCKED_ACTIONS', 'safety gate: paused',
    '_safety_hold', '_start_settle', '_poll_scripted_scene', 'story scene nearby',
    'world jump', 'save_readonly'
)
$requiredSafetyNatives = @(
    'ANIMSCENE::_IS_CUTSCENE_PLAYING', 'ENTITY::IS_ENTITY_A_MISSION_ENTITY',
    'ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY', 'PED::IS_PED_A_PLAYER',
    'PED::IS_PED_HUMAN', 'PED::IS_PED_IN_ANY_VEHICLE', 'PLAYER::IS_PLAYER_PLAYING'
)

function Remove-LuaComments {
    param([string]$Text)
    $t = [regex]::Replace($Text, '(?s)--\[(=*)\[.*?\]\1\]', '')
    $lines = $t -split "`r?`n" | ForEach-Object { [regex]::Replace($_, '--.*$', '') }
    return ($lines -join "`n")
}

function Add-Error {
    param([string]$Message)
    $errors.Add($Message) | Out-Null
}

$runtimePath = Join-Path $modRoot 'lib\evi_runtime.luau'
$entryPath = Join-Path $modRoot 'enrage_vi.luau'
$sourceFiles = @($entryPath)
$sourceFiles += @(Get-ChildItem -LiteralPath (Join-Path $modRoot 'lib') -Filter 'evi_*.luau' | ForEach-Object { $_.FullName })
if (-not (Test-Path -LiteralPath $runtimePath)) {
    Add-Error "missing runtime: $runtimePath"
}
if (-not (Test-Path -LiteralPath $entryPath)) {
    Add-Error "missing entry script: $entryPath"
}

$sourceClean = @{}
$sourceRaw = @{}
foreach ($file in $sourceFiles) {
    if (-not (Test-Path -LiteralPath $file)) { continue }
    $raw = Get-Content -LiteralPath $file -Raw
    $clean = Remove-LuaComments $raw
    $sourceRaw[$file] = $raw
    $sourceClean[$file] = $clean

    # 1. Every native-looking string literal must be on the audited allowlist.
    $matches = [regex]::Matches($clean, '"([A-Z0-9_]+::[A-Za-z0-9_]+)"')
    foreach ($m in $matches) {
        $native = $m.Groups[1].Value
        if (-not $allowedNatives.ContainsKey($native)) {
            Add-Error ("{0}: native '{1}' is not on the safety allowlist" -f $file, $native)
        }
    }

    # 2. Forbidden base-game mutation APIs/patterns.
    foreach ($pattern in $forbiddenSourcePatterns) {
        if ($clean.IndexOf($pattern, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
            Add-Error ("{0}: forbidden base-game mutation pattern '{1}'" -f $file, $pattern)
        }
    }
    if ($clean -match 'vise\.story\.([A-Za-z0-9_]+)' ) {
        foreach ($m in [regex]::Matches($clean, 'vise\.story\.([A-Za-z0-9_]+)')) {
            if ($m.Groups[1].Value -ne 'is_mission_active') {
                Add-Error ("{0}: only vise.story.is_mission_active is allowed (found '{1}')" -f $file, $m.Groups[1].Value)
            }
        }
    }
}

# 3. Pure-core modules must not reference VISE or natives at all.
$pureModules = @('evi_world', 'evi_data', 'evi_rng', 'evi_codec', 'evi_persist', 'evi_presenter', 'evi_speech', 'evi_json', 'evi_settings')
foreach ($name in $pureModules) {
    $path = Join-Path $modRoot ("lib\{0}.luau" -f $name)
    if (-not (Test-Path -LiteralPath $path)) {
        Add-Error ("missing pure module: {0}" -f $path)
        continue
    }
    $clean = Remove-LuaComments (Get-Content -LiteralPath $path -Raw)
    if ($clean -match '\bvise\b') {
        Add-Error ("{0}: pure core module must not reference vise" -f $path)
    }
    if ($clean -match '\b[A-Z0-9_]+::[A-Za-z0-9_]+\b') {
        Add-Error ("{0}: pure core module must not reference game natives" -f $path)
    }
}

# 4. evi_phone may only use VISE events, never natives or game APIs.
$phonePath = Join-Path $modRoot 'lib\evi_phone.luau'
if (Test-Path -LiteralPath $phonePath) {
    $phoneClean = Remove-LuaComments (Get-Content -LiteralPath $phonePath -Raw)
    if ($phoneClean -match '\bvise\.native\b') { Add-Error "evi_phone.luau: must not call vise.native" }
    if ($phoneClean -match '"([A-Z0-9_]+::[A-Za-z0-9_]+)"') { Add-Error "evi_phone.luau: must not embed native names" }
}

# 5. Runtime native calls must go through the single guarded wrapper.
if (Test-Path -LiteralPath $runtimePath) {
    $runtimeClean = $sourceClean[$runtimePath]
    $directCalls = [regex]::Matches($runtimeClean, '\.native\.call\s*,').Count
    if ($directCalls -ne 1) {
        Add-Error ("evi_runtime.luau: expected exactly 1 native.call (inside native_call wrapper), found {0}" -f $directCalls)
    }
    foreach ($marker in $requiredRuntimeMarkers) {
        if ($runtimeClean.IndexOf($marker, [System.StringComparison]::Ordinal) -lt 0) {
            Add-Error ("evi_runtime.luau: required safety marker '{0}' is missing" -f $marker)
        }
    }
    foreach ($native in $requiredSafetyNatives) {
        if ($runtimeClean.IndexOf('"' + $native + '"', [System.StringComparison]::Ordinal) -lt 0) {
            Add-Error ("evi_runtime.luau: required safety native '{0}' is missing" -f $native)
        }
    }
}
if ($sourceClean.ContainsKey($entryPath)) {
    foreach ($marker in @('initial_settle_seconds', 'settle_seconds', 'jump_settle_seconds')) {
        if ($sourceClean[$entryPath].IndexOf($marker, [System.StringComparison]::Ordinal) -lt 0) {
            Add-Error ("enrage_vi.luau: production entry must configure '{0}' so load/settle grace is active in game" -f $marker)
        }
    }
}

# 6. Story-save blob budget: manifest + chunks must stay within VISE's 16 names / 4096 bytes.
$persistPath = Join-Path $modRoot 'lib\evi_persist.luau'
$maxChunks = 0
$maxChunkBytes = 0
if (Test-Path -LiteralPath $persistPath) {
    $persistClean = Remove-LuaComments (Get-Content -LiteralPath $persistPath -Raw)
    if ($persistClean -match 'Persist\.MAX_CHUNKS\s*=\s*(\d+)') { $maxChunks = [int]$Matches[1] } else { Add-Error "evi_persist.luau: MAX_CHUNKS not found" }
    if ($persistClean -match 'Persist\.MAX_CHUNK_BYTES\s*=\s*(\d+)') { $maxChunkBytes = [int]$Matches[1] } else { Add-Error "evi_persist.luau: MAX_CHUNK_BYTES not found" }
    if ($maxChunks -lt 1 -or $maxChunks -gt 15) { Add-Error ("evi_persist.luau: MAX_CHUNKS={0} exceeds 15 chunks (manifest = 16 VISE blob names)" -f $maxChunks) }
    if ($maxChunkBytes -lt 1 -or $maxChunkBytes -gt 3500) { Add-Error ("evi_persist.luau: MAX_CHUNK_BYTES={0} exceeds the 3500-byte safety budget" -f $maxChunkBytes) }
    if ($persistClean -notmatch 'Persist\.BASE_NAME\s*=\s*"([^"]+)"') { Add-Error "evi_persist.luau: BASE_NAME not found" }
    elseif ($Matches[1].Length -gt 64) { Add-Error "evi_persist.luau: BASE_NAME is unexpectedly long" }
} else {
    Add-Error "missing persistence module: $persistPath"
}

# 7. Local phone-kit input patch may only use the three PAD natives it needs.
$patchPath = Join-Path $root 'scripts\patch-phone-kit-input.ps1'
if (-not (Test-Path -LiteralPath $patchPath)) {
    Add-Error "missing phone-kit input patch: $patchPath"
} else {
    $patchRaw = Get-Content -LiteralPath $patchPath -Raw
    $allowedPad = @('PAD::IS_CONTROL_PRESSED', 'PAD::ENABLE_CONTROL_ACTION', 'PAD::DISABLE_CONTROL_ACTION')
    foreach ($m in [regex]::Matches($patchRaw, 'PAD::[A-Z0-9_]+')) {
        if ($allowedPad -notcontains $m.Value) {
            Add-Error ("patch-phone-kit-input.ps1: unaudited PAD native '{0}'" -f $m.Value)
        }
    }
    foreach ($required in @('PAD::IS_CONTROL_PRESSED', 'PAD::ENABLE_CONTROL_ACTION', 'PAD::DISABLE_CONTROL_ACTION', 'block_controls', 'back held')) {
        if ($patchRaw.IndexOf($required, [System.StringComparison]::Ordinal) -lt 0) {
            Add-Error ("patch-phone-kit-input.ps1: expected safety marker '{0}' is missing" -f $required)
        }
    }
    if ($patchRaw -match 'DISABLE_ALL_CONTROL_ACTIONS|SET_PLAYER_CONTROL') {
        Add-Error "patch-phone-kit-input.ps1: forbidden global control mutation"
    }
}

# 8. The phone-kit installer must keep applying the input patch.
$installerPath = Join-Path $root 'scripts\install-phone-kit.ps1'
if (Test-Path -LiteralPath $installerPath) {
    $installer = Get-Content -LiteralPath $installerPath -Raw
    if ($installer.IndexOf('patch-phone-kit-input.ps1', [System.StringComparison]::Ordinal) -lt 0) {
        Add-Error "install-phone-kit.ps1: no longer calls patch-phone-kit-input.ps1"
    }
} else {
    Add-Error "missing phone-kit installer: $installerPath"
}

if ($errors.Count -gt 0) {
    Write-Host ("Safety validation FAILED ({0} issue(s)):" -f $errors.Count) -ForegroundColor Red
    foreach ($e in $errors) { Write-Host (" - {0}" -f $e) -ForegroundColor Red }
    throw "enRAGE VI safety validation failed"
}

Write-Host "OK: safety validation passed"
Write-Host ("  source files checked: {0}" -f $sourceFiles.Count)
Write-Host ("  audited native allowlist: {0} natives (all others rejected)" -f $allowedNatives.Count)
Write-Host ("  pure core modules isolated: {0} + evi_phone" -f $pureModules.Count)
Write-Host ("  save blob budget: <= {0} chunks + manifest, <= {1} bytes/chunk" -f $maxChunks, $maxChunkBytes)
