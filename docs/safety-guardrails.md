# Safety Guardrails and Validators

> Goal: make enRAGE VI a good guest in GTA VI's story mode. The mod should never take over mission scripts, random events, scripted encounters, player control, time/weather, wanted state, or entities it did not create.

**Honest limit:** no static check proves a mod cannot conflict with a closed-source game. These guardrails remove the known risky paths, make the mod fail closed (pause and clean up) when the base game is busy, and give a repeatable checklist for live playtesting. They do not replace the in-game safety checks in [manual-test-checklist.md](manual-test-checklist.md).

## What enRAGE VI is allowed to touch

| Surface | Allowed behavior |
| --- | --- |
| Own world state | Records, grudges, crews, hideouts, memorials, chronicle, newspapers, cooldowns, recruits and settings, persisted only under its own `enRAGE VI` save-blob names |
| Own spawned actors | Nemesis, squad allies and recruited companions spawned through VISE `npc_director` with `mission_entity = true`; cleaned up only through the directors that created them |
| Read-only game queries | Player, clock, nearby ped, model, health, mission/cutscene/fade/dead/not-playing state, vehicle state, mission-entity flag (adoption guard + scripted-scene hold), damage attribution |
| Own companion setup | Group membership, config flag 222, relationship group only on a companion handle returned by our own spawn callback |
| UI | VISE overlay (name card, toasts, F8 panel, reader panel), native hint box only outside safety holds, and the GRUDGE handset app while it is open |
| Phone input patch | `PAD::IS_CONTROL_PRESSED`, `PAD::ENABLE_CONTROL_ACTION`, `PAD::DISABLE_CONTROL_ACTION` only, applied only while a phone-kit app is open and released when it closes or on script unload |

Everything else is out of bounds by policy and by validator: no mission-flow calls, no player/ped/vehicle/world setters, no entity deletes, no time/weather/wanted/pause changes, no global control disabling.

## Runtime guardrails

### 1. Composite `game_busy` gate

`evi_runtime.luau` default `game_busy` hook returns busy when any of these is true:

- `vise.story.is_mission_active()` (story mission)
- `ANIMSCENE::_IS_CUTSCENE_PLAYING()` (cutscene)
- `CAMERA::IS_SCREEN_FADED_OUT()`, `CAMERA::IS_SCREEN_FADING_IN()`, `CAMERA::IS_SCREEN_FADING_OUT()` (transitions/loading/fade)
- `PED::IS_PED_DEAD_OR_DYING(playerPed, false)` is true (player dead/dying)
- `PLAYER::IS_PLAYER_PLAYING(playerIndex)` is false (player not playing)

> **Build note:** on GTA VI `1.0.2.1`, `PLAYER::IS_PLAYER_CONTROL_ON` is actually the interaction-validity query (it takes a prompt id, as VISE's `prompt_helpers` documents). Calling it with the player index returns false during normal gameplay and must not be used as a control-loss check; it was removed in alpha.4 after live logs showed the gate stuck paused.

> **Alpha.6 calm holds:** a separate `calm_while_wanted` setting reads `PLAYER::GET_PLAYER_WANTED_LEVEL` with the 16-byte player ped handle (`h->i32`, verified in VISE's `natives-verified-1.0.2.1.md`; the default hook fails open offline). While wanted (level > 0) and enabled, new encounters, adoption, prompts and spawn actions pause via `_safety_hold() == "wanted"` without aborting an encounter already in progress; clearing the wanted level logs `safety gate: calm clear (wanted)` and starts the normal settle window. The optional `interior_hold` setting follows an injectable `in_interior` hook only — no unverified indoor native is allowlisted, so it stays off by default. Encounter concurrency remains capped at one active encounter, and the `auto_ambush` toggle disables only automatic selection (manual triggers still work and obey all holds).

The hook validates the local player handle first; offline test hosts without a valid player handle fail open so unit tests can inject hooks.

When the gate becomes busy, the runtime logs `[evi] safety gate: paused (<reason>)`, then (as of alpha.5 the ambient street scan is also cleared and social prompts/nameplates/cards are suppressed until the hold and settle window end):

- aborts any active encounter (`aborted`, short cooldown, no hate change);
- deletes our spawned encounter cast (nemesis + squad allies) and dismisses/deletes our companions through their own directors;
- removes our interaction prompt;
- clears ambient tracking, tracking labels, name card and any pending prompt;
- suppresses native hint writes, ambient speech and name-tag drawing;
- blocks actions that spawn or target peds (`trigger_ambush`, `call_recruit`, `simulate_*`), logging `safety gate blocked action: ...`.

When the base game is free again it logs `[evi] safety gate: clear`; a settle window follows before normal mod behavior resumes. GRUDGE phone actions and the F4 menu share these guards.

### 2. Calm windows: load grace, settle, fast-travel jumps

Inspired by RDR2 enRAGE's `[Calm]` director (see [rdr2-enrage-compatibility-notes.md](rdr2-enrage-compatibility-notes.md)), a single `_safety_hold()` returns `mission`, `busy`, `story_scene` or `settling` whenever new content must wait. While a hold is active, automatic encounters, ambient adoption, prompts, native hints, ambient speech, name tags and the spawn/target actions in F4/GRUDGE are paused; toggles and status reads still work.

- **Load grace:** the production entry `mod/enrage_vi.luau` configures `initial_settle_seconds = 3.0`, logging `safety gate: settling (3.0s) after loading`.
- **Post-busy settle:** when the composite busy gate clears, a **2.5 s** settle starts (`safety gate: settling (2.5s) after <reason>`). This prevents an ambush or adoption the instant a mission, cutscene or fade releases control.
- **Fast-travel / long jump:** if the player's 2D position moves more than 200 m between polls (<=1.5 s), the runtime logs `safety gate: world jump ...`, aborts/cleans the active encounter and prompt, clears tracking and name card, **keeps companions**, and starts a **4 s** settle.
- When the timer finishes it logs `safety gate: settled (<reason>)`.

### 3. Scripted scene / random-event hold

On each poll, `_poll_scripted_scene` asks the existing nearest-ped hook (`PED::GET_CLOSEST_PED`) for the closest ped within 60 m. If it is not one of our actors and `ENTITY::IS_ENTITY_A_MISSION_ENTITY` is true, the runtime assumes a scripted mission scene or random event is still playing out nearby and holds new content (same hold surface as above). It keeps the hold for up to **15 minutes** while that handle exists, is alive and stays within 200 m, then logs `safety gate: story scene over (<why>)` and resumes after a short per-handle cooldown.

This is best-effort and fail-open: only the closest ped is checked (a closer ambient ped can mask a mission entity), and random-event peds that the game does not mark as mission entities are not detected. Mission-entity peds are already always excluded from adoption by `ped_eligible`.

### 4. Ambient adoption eligibility

`_poll_ambient` only considers a nearest ped when `ped_eligible(handle)` passes and the handle is not one of our own actors (player, active nemesis, squad ally, companion). The default guard rejects:

- player peds (`PED::IS_PED_A_PLAYER`);
- non-human peds (`PED::IS_PED_HUMAN`);
- mission or scripted/random-event peds (`ENTITY::IS_ENTITY_A_MISSION_ENTITY`);
- peds already in a vehicle (`PED::IS_PED_IN_ANY_VEHICLE`);
- peds already dead when first seen;
- peds already in combat with the player when first seen (`PED::IS_PED_IN_COMBAT`).

Eligibility is re-checked every poll. If a tracked ambient ped becomes a mission entity or enters a vehicle, tracking is dropped immediately and no deed is recorded.

### 5. Damage attribution

Assault/killing adoption no longer accepts any health drop blindly:

- The default `damaged_by_player` hook calls `ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY(ped, playerPed, true, false)`.
- An explicit `false` suppresses assault and prevents adopting a ped that died from an external cause (car crash, police, script, another NPC).
- If the native call is unavailable (offline test host or hook returns `nil`), the runtime falls back to the injected health-drop signal used by tests.
- Once the player has already adopted a tracked ped, its death still records the killing deed even if the damage-flag latch has cleared.

### 6. Vehicle guard

Automatic encounters are deferred while `PED::IS_PED_IN_ANY_VEHICLE(playerPed, false, false, false)` is true. Manual ambush and recruit-call actions are rejected with a toast/log until the player is back on foot. The default `_default_spawn`, `_default_spawn_ally` and `_default_spawn_companion` paths also refuse to spawn while busy or in a vehicle.

### 7. Owned actors and cleanup

- Spawns go through `npc_director` with `mission_entity = true` and are tracked by our own `Director` instances.
- Cleanup uses `Director:cleanup("delete")`, which claims/deletes only handles tracked by that director.
- Encounter cleanup runs on resolution, abort, world-side kill/reconcile, busy gate, story-scene hold, reset, reload and script unload.
- Companion cleanup runs on dismiss, busy gate, story-scene hold, reset, reload and script unload.
- Async spawn callbacks carry a generation token; a late callback from an aborted encounter or cleaned-up companion spawn is ignored, and pending companion spawns block duplicate call actions.
- A scripted-scene hold discovered while an encounter or companions are live aborts the encounter, removes the prompt and dismisses companions just like the busy gate.
- Native hints are never written during busy states, so a mission tutorial hint cannot be overwritten.
- F8 debug overlay remains off by default; the bottom-left persistent F8 hint was removed.

### 8. Persistence budget and fail-safe read-only mode

The story-save payload uses VISE save blobs with one manifest plus chunks. `evi_persist.luau` enforces:

- `MAX_CHUNKS <= 15` (plus manifest = <= 16 blob names);
- `MAX_CHUNK_BYTES <= 3500` (under VISE's 4096-byte per-name limit);
- manifest magic, chunk count, total length and checksum verified on load.

Saves are written only while dirty, at most every 2 s, plus on cleanup. Learning from enRAGE 0.9.7.1's "unknown save could wipe nemeses" fix:

- A genuinely absent manifest (`empty`: `save_get` answers with a valid generation and `nil` payload) means a fresh save: a new world is created and saved normally.
- If a blob **exists but cannot be read** (VISE returns `"not_read"`, a `save_get` refusal / `"unavailable"` answer, bad manifest, missing chunk, length/checksum mismatch, read error) or the decoded world is rejected, the runtime creates a fresh world in memory but enters **read-only mode** (`save_readonly`, log `saved world unreadable (...); running read-only so the existing save is not overwritten`). A refused `save_get` is never treated as proof that the blob is absent. Auto-save and `flush_save()` refuse to write (`save_readonly`), and F8 shows `SAVE READ-ONLY`.
- Only an explicit **Reset world** action clears read-only mode and logs `world reset: save writes re-enabled`; the old blobs are then overwritten by the fresh world on the next save.
- **Save switching:** VISE increments the blob generation each time a story save loads. The runtime polls the generation and, on change, logs `story save changed (generation X -> Y): reloading world`, cleans up old-save actors, settles for 3 s and loads the new save's own world (fresh or read-only as appropriate) instead of writing the old world with a stale generation.
- Storage fallback (`vise.storage` world text) uses the same rule: a decode failure triggers read-only; only a missing value is treated as a fresh save. A gameui write failure is reported (`gameui_save_failed`) instead of being silently mirrored to storage where the next load would ignore it.

## Static validator

`scripts/validate-safety.ps1` runs without extra dependencies and fails on any violation:

| Check | What it rejects |
| --- | --- |
| Native allowlist | Any `NAMESPACE::NAME` string in `mod/enrage_vi.luau` or `mod/lib/evi_*.luau` not on the 30-native audited allowlist (`PED::GET_PED_NEARBY_PEDS` is a read-only nearby-list query, decoded with `vise.memory.read` and falling back to `PED::GET_CLOSEST_PED`; it is used only while no safety hold is active) |
| Forbidden patterns | Player/ped/entity mutation, entity deletes, mission-flow calls, time/weather/pause/wanted/shock-event changes, unaudited `vise.story.*` calls |
| Pure-core isolation | `vise` or native references inside `evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_persist`, `evi_presenter`, `evi_speech`, `evi_json`; native calls inside `evi_phone` |
| Guarded native wrapper | `evi_runtime.luau` must have exactly one direct `native.call` invocation (inside `native_call`) |
| Safety implementation markers | Required gate/eligibility hooks, calm-window/story-scene/save-readonly markers and audited safety natives must remain present in `evi_runtime.luau`; the production entry `enrage_vi.luau` must configure `initial_settle_seconds`, `settle_seconds` and `jump_settle_seconds` |
| Save budget | `MAX_CHUNKS`, `MAX_CHUNK_BYTES` and `BASE_NAME` limits in `evi_persist.luau` |
| Phone input patch | Only `PAD::IS_CONTROL_PRESSED`, `PAD::ENABLE_CONTROL_ACTION`, `PAD::DISABLE_CONTROL_ACTION`; required block/back-held/control markers; installer still invokes the patch |

Run it directly:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1
```

It is also wired into:

- `scripts/run-tests.ps1` — runs after the offline test suite; a safety failure fails the test command.
- `scripts/package.ps1` — refuses to build `dist\enrage-vi-v0.1.0-alpha.6.zip` if safety validation fails.

## Automated safety tests

`mod/tests/safety_guardrails.test.luau` (5 tests) and `mod/tests/safety_calm.test.luau` (7 tests) add 12 offline safety tests:

1. Busy gate aborts active encounter, deletes our cast/companions, removes prompt, suppresses hints/adoption, blocks spawning/targeting actions, logs transitions, and resumes after clear and settle.
2. Ambient guard excludes mission entities, own companions, vehicles, already-fighting peds and peds that become mission entities while tracked.
3. Damage attribution ignores external damage/death, falls back to health-drop when no native signal is available, and records player-caused one-shot kills.
4. Vehicle guard defers automatic encounters, blocks action/phone spawning while in a vehicle, and resumes on foot.
5. Load grace and post-busy settle hold adoption/encounters, block F4/phone actions with `settling` messages and resume when time passes.
6. Scripted-scene hold follows a non-owned mission entity after a cutscene, blocks spawns/phone actions and adoption, releases when the ped leaves, and does not log deeds for it.
7. Fast-travel jump clears an active encounter, prompt and tracking while keeping companions, starts settle and blocks spawning until it ends.
8. An unreadable saved world enters read-only mode, auto-save and `flush_save()` refuse to write, F8 shows `SAVE READ-ONLY`, and Reset world explicitly re-enables saves.
9. Masked death of an already-known nemesis kills the record and records the death without adding a witnessed killing deed, wounds or hate.
10. A scripted scene appearing mid-encounter aborts the encounter, clears handles/prompt and dismisses companions.
11. A refused `save_get` (`unavailable`) enters read-only mode and never writes; a genuinely empty gameui save still writes manifest + chunks with the current generation.
12. Stale encounter/companion spawn callbacks from an aborted or cleaned-up spawn are ignored, and a pending companion spawn blocks duplicate calls.

Existing runtime tests continue to cover mission abort, encounter cleanup, prompts, companions, speech and persistence, including encounter deferral during the post-mission settle window and world-side encounter reconciliation.

## Live verification checklist

Run the **Base-game safety checks (S1-S9)** in [manual-test-checklist.md](manual-test-checklist.md) on a throwaway/backed-up save before sharing the build. Look for `[evi] safety gate: paused (...)` / `clear` / `settling (...)` / `settled (...)` / `story scene nearby` / `world jump` / `SAVE READ-ONLY` lines in `Vodka\vise.log` and confirm missions, cutscenes, random events, wanted state and scripted encounters behave normally.

## Known limits and follow-up hardening

- A random event is only guaranteed to be skipped if its peds are marked as mission entities by the game and the nearest ped is that mission entity. If a scripted event uses unprotected ambient peds, or a closer ambient ped masks it, the vehicle/combat/eligibility guards reduce but cannot eliminate false adoption. Model-name heuristics used by RDR2 enRAGE (`re_*`, `cs_*`, etc.) are not available through the current audited native surface.
- No explicit wanted-level/arrest hold or interior/resting/weapon-banned-zone hold yet; those need live-verified native signatures and allowlist entries (see [rdr2-enrage-compatibility-notes.md](rdr2-enrage-compatibility-notes.md)).
- The scripted-scene hold uses `GET_CLOSEST_PED` (one handle) and caps at 15 minutes. Another mod's mission entity near the player also triggers the hold (deliberately conservative guest behavior).
- On a fast-travel jump, companions are kept while the active encounter/cast/prompt are cleared; companions are still dismissed on busy-gate entry.
- Read-only mode keeps the old save intact but means progress in that session is not persisted until the player explicitly resets the world or restores a readable save. Back up saves as usual.
- The mod deliberately dismisses recruited companions when a mission/cutscene/busy state starts; recruits remain in the roster and can be called again afterwards.
- Static validation proves the allowlist and boundaries; it does not prove runtime behavior in the game. Live safety tests remain required before public release.
- If a new native or VISE API is needed, add it to `scripts/validate-safety.ps1` only with a documented reason and an offline test for the new path.
