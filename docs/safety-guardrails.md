# Safety Guardrails and Validators

> Goal: make enRAGE VI a good guest in GTA VI's story mode. The mod should never take over mission scripts, random events, scripted encounters, player control, time/weather, wanted state, or entities it did not create.

**Honest limit:** no static check proves a mod cannot conflict with a closed-source game. These guardrails remove the known risky paths, make the mod fail closed (pause and clean up) when the base game is busy, and give a repeatable checklist for live playtesting. They do not replace the in-game safety checks in [manual-test-checklist.md](manual-test-checklist.md).

## What enRAGE VI is allowed to touch

| Surface | Allowed behavior |
| --- | --- |
| Own world state | Records, grudges, crews, hideouts, memorials, chronicle, newspapers, cooldowns, recruits and settings, persisted only under its own `enRAGE VI` save-blob names |
| Own spawned actors | Nemesis, squad allies and recruited companions spawned through VISE `npc_director` with `mission_entity = true`; cleaned up only through the directors that created them |
| Read-only game queries | Player, clock, nearby ped, model, health, mission/cutscene/fade/control state, vehicle state, mission-entity flag, damage attribution |
| Own companion setup | Group membership, config flag 222, relationship group only on a companion handle returned by our own spawn callback |
| UI | VISE overlay (name card, toasts, F8 panel, reader panel), native hint box only outside busy states, and the GRUDGE handset app while it is open |
| Phone input patch | `PAD::IS_CONTROL_PRESSED`, `PAD::ENABLE_CONTROL_ACTION`, `PAD::DISABLE_CONTROL_ACTION` only, applied only while a phone-kit app is open and released when it closes or on script unload |

Everything else is out of bounds by policy and by validator: no mission-flow calls, no player/ped/vehicle/world setters, no entity deletes, no time/weather/wanted/pause changes, no global control disabling.

## Runtime guardrails

### 1. Composite `game_busy` gate

`evi_runtime.luau` default `game_busy` hook returns busy when any of these is true:

- `vise.story.is_mission_active()` (story mission)
- `ANIMSCENE::_IS_CUTSCENE_PLAYING()` (cutscene)
- `CAMERA::IS_SCREEN_FADED_OUT()`, `CAMERA::IS_SCREEN_FADING_IN()`, `CAMERA::IS_SCREEN_FADING_OUT()` (transitions/loading/fade)
- `PLAYER::IS_PLAYER_CONTROL_ON(playerIndex)` is false (pause/frontend/control taken away)
- `PLAYER::IS_PLAYER_PLAYING(playerIndex)` is false (player dead/not playing)

The hook validates the local player handle first; offline test hosts without a valid player handle fail open so unit tests can inject hooks.

When the gate becomes busy, the runtime logs `[evi] safety gate: paused (<reason>)`, then:

- aborts any active encounter (`aborted`, short cooldown, no hate change);
- deletes our spawned encounter cast (nemesis + squad allies) and dismisses/deletes our companions through their own directors;
- removes our interaction prompt;
- clears ambient tracking, tracking labels, name card and any pending prompt;
- suppresses native hint writes, ambient speech and name-tag drawing;
- blocks actions that spawn or target peds (`trigger_ambush`, `call_recruit`, `simulate_*`), logging `safety gate blocked action: ...`.

When the base game is free again it logs `[evi] safety gate: clear` and normal mod behavior resumes. GRUDGE phone actions and the F4 menu share these guards.

### 2. Ambient adoption eligibility

`_poll_ambient` only considers a nearest ped when `ped_eligible(handle)` passes and the handle is not one of our own actors (player, active nemesis, squad ally, companion). The default guard rejects:

- player peds (`PED::IS_PED_A_PLAYER`);
- non-human peds (`PED::IS_PED_HUMAN`);
- mission or scripted/random-event peds (`ENTITY::IS_ENTITY_A_MISSION_ENTITY`);
- peds already in a vehicle (`PED::IS_PED_IN_ANY_VEHICLE`);
- peds already dead when first seen;
- peds already in combat with the player when first seen (`PED::IS_PED_IN_COMBAT`).

Eligibility is re-checked every poll. If a tracked ambient ped becomes a mission entity or enters a vehicle, tracking is dropped immediately and no deed is recorded.

### 3. Damage attribution

Assault/killing adoption no longer accepts any health drop blindly:

- The default `damaged_by_player` hook calls `ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY(ped, playerPed, true, false)`.
- An explicit `false` suppresses assault and prevents adopting a ped that died from an external cause (car crash, police, script, another NPC).
- If the native call is unavailable (offline test host or hook returns `nil`), the runtime falls back to the injected health-drop signal used by tests.
- Once the player has already adopted a tracked ped, its death still records the killing deed even if the damage-flag latch has cleared.

### 4. Vehicle guard

Automatic encounters are deferred while `PED::IS_PED_IN_ANY_VEHICLE(playerPed, false, false, false)` is true. Manual ambush and recruit-call actions are rejected with a toast/log until the player is back on foot. The default `_default_spawn`, `_default_spawn_ally` and `_default_spawn_companion` paths also refuse to spawn while busy or in a vehicle.

### 5. Owned actors and cleanup

- Spawns go through `npc_director` with `mission_entity = true` and are tracked by our own `Director` instances.
- Cleanup uses `Director:cleanup("delete")`, which claims/deletes only handles tracked by that director.
- Encounter cleanup runs on resolution, abort, busy gate, reset, reload and script unload.
- Companion cleanup runs on dismiss, busy gate, reset, reload and script unload.
- Native hints are never written during busy states, so a mission tutorial hint cannot be overwritten.
- F8 debug overlay remains off by default; the bottom-left persistent F8 hint was removed.

### 6. Persistence budget

The story-save payload uses VISE save blobs with one manifest plus chunks. `evi_persist.luau` enforces:

- `MAX_CHUNKS <= 15` (plus manifest = <= 16 blob names);
- `MAX_CHUNK_BYTES <= 3500` (under VISE's 4096-byte per-name limit);
- manifest magic, chunk count, total length and checksum verified on load.

## Static validator

`scripts/validate-safety.ps1` runs without extra dependencies and fails on any violation:

| Check | What it rejects |
| --- | --- |
| Native allowlist | Any `NAMESPACE::NAME` string in `mod/enrage_vi.luau` or `mod/lib/evi_*.luau` not on the 29-native audited allowlist |
| Forbidden patterns | Player/ped/entity mutation, entity deletes, mission-flow calls, time/weather/pause/wanted/shock-event changes, unaudited `vise.story.*` calls |
| Pure-core isolation | `vise` or native references inside `evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_persist`, `evi_presenter`, `evi_speech`, `evi_json`; native calls inside `evi_phone` |
| Guarded native wrapper | `evi_runtime.luau` must have exactly one direct `native.call` invocation (inside `native_call`) |
| Safety implementation markers | Required gate/eligibility hooks and audited safety natives must remain present in `evi_runtime.luau` |
| Save budget | `MAX_CHUNKS`, `MAX_CHUNK_BYTES` and `BASE_NAME` limits in `evi_persist.luau` |
| Phone input patch | Only `PAD::IS_CONTROL_PRESSED`, `PAD::ENABLE_CONTROL_ACTION`, `PAD::DISABLE_CONTROL_ACTION`; required block/back-held/control markers; installer still invokes the patch |

Run it directly:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1
```

It is also wired into:

- `scripts/run-tests.ps1` — runs after the offline test suite; a safety failure fails the test command.
- `scripts/package.ps1` — refuses to build `dist\enrage-vi-poc.zip` if safety validation fails.

## Automated safety tests

`mod/tests/safety_guardrails.test.luau` adds 4 offline tests:

1. Busy gate aborts active encounter, deletes our cast/companions, removes prompt, suppresses hints/adoption, blocks spawning/targeting actions, logs transitions, and resumes after clear.
2. Ambient guard excludes mission entities, own companions, vehicles, already-fighting peds and peds that become mission entities while tracked.
3. Damage attribution ignores external damage/death, falls back to health-drop when no native signal is available, and records player-caused one-shot kills.
4. Vehicle guard defers automatic encounters, blocks action/phone spawning while in a vehicle, and resumes on foot.

Existing runtime tests continue to cover mission abort, encounter cleanup, prompts, companions, speech and persistence.

## Live verification checklist

Run the **Base-game safety checks (S1-S8)** in [manual-test-checklist.md](manual-test-checklist.md) on a throwaway/backed-up save before sharing the build. Look for `[evi] safety gate: paused (...)` / `clear` lines in `Vodka\vise.log` and confirm missions, cutscenes, random events, wanted state and scripted encounters behave normally.

## Known limits and follow-up hardening

- A random event is only guaranteed to be skipped if its peds are marked as mission entities by the game. If a scripted event uses unprotected ambient peds, the vehicle/combat/eligibility guards reduce but cannot eliminate false adoption.
- The mod deliberately dismisses recruited companions when a mission/cutscene/busy state starts; recruits remain in the roster and can be called again afterwards.
- Static validation proves the allowlist and boundaries; it does not prove runtime behavior in the game. Live safety tests remain required before public release.
- If a new native or VISE API is needed, add it to `scripts/validate-safety.ps1` only with a documented reason and an offline test for the new path.
