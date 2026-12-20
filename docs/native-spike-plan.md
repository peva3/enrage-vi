# Spike 0 — Platform Probe Plan

> **Historical planning document.** The POC was implemented directly with injectable runtime hooks and offline tests instead of a separate probe mod; native-dependent behaviour (ped spawn, combat task, damage/death, save blobs) is now verified through the manual checklist in `docs/manual-test-checklist.md`. Keep this file as the record of what needed proving.

> Purpose: prove or deny every platform capability the POC depends on before writing the simulation. Output: a tiny VISE Luau probe mod, raw log notes, and `docs/spike-0-report.md`. No simulation code is written until this passes or a fallback is chosen.

## Preconditions

- VODKA v0.8.1 is the runtime at `C:\Games\GTA-VI\Vodka` (do not commit it or the game files).
- VISE is installed for VODKA (its installer/CLI places `xinput1_4.dll`, `vise_core.dll`, `plugins/`, `scripts/` as appropriate). Record the exact VISE version and release hash tested.
- Make a backup copy of the story save used for testing and note where it lives. Use a throwaway progression save (e.g. early free roam with at least one district accessible).
- Start the game in windowed or borderless mode if the overlay requires it; confirm with VISE docs.
- Key map to check: VODKA uses F5, F6, F7, F8, F9, F10, F11 for its own controls. Verify F8 is free in-game before binding the debug toggle; if taken, pick another and update `SCOPE.md` D11.

## Probes

| ID | Probe | What to verify | Pass criteria | Fallback if it fails |
| --- | --- | --- | --- | --- |
| P0 | Install and load | VISE loads under VODKA; its menu opens; `vise.log` shows the core and our probe script; hot reload picks up an edit without restarting the game | Menu opens; probe log line appears after edit within 2 s | Try ViceHook + Lua 5.4 equivalent (revise D2) |
| P1 | Scaffold and package | `vise-manage new-mod --lang luau` produces a buildable mod; our folder layout can be loaded by VISE | Scaffolded mod runs; we can add a `core/` module and require it from the entry script | Manually mirror VISE's template layout |
| P2 | Enumerate nearby peds | List nearby peds with model hash/name, position, distance, health/attitude if available; measure call cost | At least 5 nearby peds listed with model + coords; cost recorded | Use VISE helper/pool iteration; if unavailable, restrict adoption to entities returned by events |
| P3 | Spawn a ped | Request a ped model, spawn at a chosen off-screen coordinate, mark as mission entity so it persists; despawn cleanly | Spawned ped visible, follows tasks, survives cell streaming nearby, despawns cleanly | Try VISE `_CREATE_PED` / spawn helpers |
| P4 | Relationship groups | Create a group, set it hostile to the player group, assign to spawned ped; verify it attacks on combat task and not before | Ped attacks the player under `TASK_COMBAT_PED`; removing group/despawning stops it | Fall back to task-only hostility if groups misbehave |
| P5 | Combat/approach tasks | `TASK_GO_TO_ENTITY_WHILE_AIMING_AT_ENTITY` then `TASK_COMBAT_PED`; test blocking non-temporary events; optional ally follows same target | Nemesis approaches from ~30 m and engages; ally engages; stopping/cleanup works | Simplify to spawn-near-player + `TASK_COMBAT_PED` |
| P6 | Damage, death and survival signals | Detect player damage to ped and ped death via `HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY_RECENTLY` / damage events, `IS_PED_DEAD_OR_DYING`; test whether a downed enemy can be kept alive/revived for a "survived" outcome | Player-caused damage and death are detectable within one tick reliably in 5 of 5 trials; revive feasibility is answered yes/no | v1 drops "survived with scar" and uses killed/escaped/aborted only |
| P7 | Per-save persistence | Store a test table/string via `save_get` / `save_set`; quit to desktop, reload the **same save**, read it back; load a different save and check isolation; test size ~10 KB | Value survives reload; scope is confirmed (per save or global); save identity/fingerprint strategy chosen | Fall back to JSON file in mod folder keyed by save fingerprint; revise D7 |
| P8 | Overlay UI | Draw text/rect name card and a notification; confirm font, scale, positioning and layering above game HUD; measure cost | Card and notification legible in 1080p and ultrawide; toggle off clears them | Use VISE GameUI notices and a simple native menu |
| P9 | Mission gate | Read whether a story mission is active via `vise.story.*` or mission-flow helper; test during an active mission and in free roam | Returns true during mission, false in free roam, at least 5 of 5 checks | Add a conservative fallback (distance/scripted-state checks) or require manual toggle until resolved |
| P10 | Performance | With 25 synthetic records and a 4 Hz simulation tick, record p50/p95 tick time and any frame hitch while driving/fighting in free roam | p95 < 2 ms; no mod-attributable hitch > 50 ms | Move scanning/selection to 1 Hz or a C++ VISE plugin; revise architecture |
| P11 | Ped adoption fingerprint (optional) | On a witnessed assault, capture ambient ped model + district + coords; after reload, confirm we can materialize an equivalent ped in the district | Equivalent ped spawns at a valid point in the district; record remains usable | Limit ambient adoption to model + district only (no coords), or defer adoption to Slice 3 |

Must-pass for POC: P0–P10 (P11 can be deferred if it blocks, with a note).

## Probe mod shape

- One small Luau script (name TBD by VISE scaffold, e.g. `enrage_vi_probe`) with a debug toggle on F8 and console/log commands:
  - `evi_probe_nearby` — run P2 and log results.
  - `evi_probe_spawn` — run P3/P4/P5 with a fixed valid ped model parameter.
  - `evi_probe_damage` — arm damage/death detection logging (P6).
  - `evi_probe_save <value>` / `evi_probe_load` — P7.
  - `evi_probe_ui` — P8.
  - `evi_probe_mission` — P9.
  - `evi_probe_perf` — P10.
- Valid ped model(s) for testing come from GTA VI data dumps or a trainer spawner; record which model/hash worked. Do not hard-code an unverified model into the POC.
- All logs prefixed `[evi]` and also mirrored to a mod-folder log if VISE allows.

## Go / no-go

- **Go (VISE + Luau):** P0–P10 pass within the performance budget -> proceed to Slice 1.
- **Conditional go:** a specific probe fails but a documented fallback keeps the core loop intact -> update `SCOPE.md`/ADRs accordingly and proceed.
- **No-go:** core capabilities (spawn + relationship + task combat + persistence + UI) cannot be made reliable in VISE Luau -> evaluate ViceHook C++/Lua in a second spike before writing simulation code.

## Report template — `docs/spike-0-report.md`

```
# Spike 0 Report

- Date:
- Game build / runtime: GTA VI 1.0.2.1 / VODKA 0.8.1
- VISE version / hash:
- Tester:
- Save used / backup path:

| Probe | Result (pass/fail/partial) | Evidence (log lines / clip / notes) | Follow-up |
| --- | --- | --- | --- |
| P0 ... P11 | | | |

## Measurements
- Tick timings:
- UI cost:
- Issues found:

## Decisions changed
- ...

## Go / no-go recommendation
- ...
```
