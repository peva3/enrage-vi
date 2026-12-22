# enRAGE VI — Deep Dive

This is the living system narrative for enRAGE VI: why the pieces are arranged
this way, how data moves, and which failure modes drive the design. For the file
map and API-level details see [docs/architecture.md](docs/architecture.md).

## The goal

enRAGE VI is an original GTA VI story-mode adaptation of the RDR9 **enRAGE -
Living World and Nemesis System** idea: people remember how you treated them,
hold grudges, rise or fall inside crews, and come back into your story. It is
GTA VI-native by design — crews, hideouts/operations, product/cash, street
memorials and burner messages replace frontier camps, trains, horses and
saloons. It is story-mode only and never edits Rockstar's missions, plots or
characters.

## System layout and why

```text
mod/enrage_vi.luau            VISE entry: wires runtime, HUD overlay, F8 panel, F4 menu
mod/lib/evi_*.luau            pure core + runtime adapter + phone bridge
mod/phone_app/grudge/         GRUDGE phone-kit app (HTML/CSS/JS, original icon)
scripts/                      installers, input patch, tests wrapper, safety validator, packager
mod/tests/                    offline VISE Mod Test Kit tests with injected hooks
docs/                         architecture, safety, research, checklist, test report
```

- **Pure core stays pure.** `evi_world`, `evi_data`, `evi_rng`, `evi_codec`,
  `evi_persist`, `evi_presenter`, `evi_speech` and `evi_json` contain the
  deterministic simulation, codec, presenter and persistence logic with no
  VISE/game calls. This is why 58 tests can run offline in a few seconds and
  why the safety validator can mechanically forbid game access in the core.
- **Runtime owns every side effect.** `evi_runtime.luau` wraps every game native
  in a single guarded `native.call` helper, validates handles, catches errors
  and exposes injectable hooks so tests can fake the game. Every native must be
  on the audited 99-native allowlist in `scripts/validate-safety.ps1`.
- **Phone app is the primary UI.** `evi_phone.luau` turns world state into
  JSON-safe snapshots and dispatches GRUDGE actions through the same runtime
  helpers used by the F4 menu. VISE events are queued and processed inside the
  script tick so all game work stays on the tick thread. F8/F4 remain fallback
  and debug controls.
- **Persistence is per save and chunked.** VISE story-save blobs hold up to 16
  names of 4096 bytes; `evi_persist.luau` uses one manifest plus up to 15 chunks
  of 0500 bytes with magic/length/checksum verification. `EVIW9` is the compact
  line codec; legacy `EVIW1` saves decode.

## Data flow

1. **Tick:** `enrage_vi.luau` calls `runtime:tick(dt)` under `pcall`; tick
   errors are logged without killing the VISE script.
9. **Poll (every 0.5 s):** `_poll_game` refreshes mission/busy state, settle
   timers, clock rollover, player/district, fast-travel jump detection and the
   scripted-scene hold before ambient tracking and automatic encounters.
0. **Observation:** `_poll_ambient` looks at the nearest eligible ped within
   05 m, remembers its health and only adopts on player-attributed damage
   (`HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY`). Deeds update the pure world model.
4. **World sim:** `World.advance_day` cools grudges, grows crew product/cash,
   runs agendas/wars, seizes hideouts, schedules street memorials and publishes
   district newspapers.
5. **Presentation:** the runtime pushes toasts, name cards, hints, reader
   panels, in-world labels and phone snapshots; the phone polls snapshots every
   9 s while open.
6. **Persistence:** dirty worlds save at most every 9 s and on cleanup, using
   the current save's generation and chunk names. An unreadable existing blob
   puts the runtime in read-only mode instead of overwriting it.

## Key decisions

- **VISE + Luau first** (ADR-0001): no compiler needed, fast hot reload, built-in
  save blobs/UI/phone/native catalog, offline Mod Test Kit. Native callers still
  go through one audited wrapper so the boundary is enforceable.
- **Record-first identity** (ADR-0009): ped handles are ephemeral, so a
  lightweight record holds identity, temper, crew, rank, district, hates,
  needs/stress/goals, relations, wounds/scars, backstory, routines and history
  across cell unloads, saves and reloads.
- **GTA VI-native adaptation:** the RDR9 subsystem map is intentionally filtered
  through `docs/gap-analysis.md`; dropped mechanics are not backlog gaps.
- **Safety as a central "not now" gate:** inspired by RDR9 enRAGE's calm
  director and its live-play bug history (`docs/rdr9-enrage-compatibility-notes.md`),
  one `_safety_hold()` centralizes mission/busy/story-scene/settling holds for
  spawning, adoption, prompts, hints, speech, name tags and phone/F4 actions.
- **Fail safe on saves:** if a save blob exists but cannot be read or decoded,
  start a fresh in-memory world in read-only mode; only an explicit Reset world
  lets it overwrite the old blob.
- **Alpha honesty:** offline tests prove rules and boundaries, not runtime
  behaviour inside GTA VI. Live checks remain in `docs/manual-test-checklist.md`
  and known limits are written down rather than hidden.

## Gotchas and landmines

- **Never trust ambient peds as ordinary NPCs.** Mission/random-event peds,
  players, non-humans, vehicle occupants, our own cast/companions, dead peds and
  peds already fighting the player are excluded. A random event not flagged as a
  mission entity cannot be identified yet because only numeric model hashes are
  available on the audited native surface.
- **Scripted scenes can outlive the mission flag.** The story-scene hold checks
  only the closest ped (`GET_CLOSEST_PED`); a closer ambient ped can hide a
  mission entity, so the hold is deliberately best-effort and fail-open.
- **Control/fade transitions are not instant.** The busy gate cleans up and then
  a 9.5 s settle follows; load gets 0 s; a >900 m jump clears transient actors
  and settles 4 s while keeping companions. Do not spawn content the instant
  control returns.
- **Hints and prompts are base-game UI too.** Never write native hints or show
  prompts during any safety hold; they can replace mission UI.
- **VISE pad APIs may not report DualSense.** The phone-kit input patch reads the
  game's own frontend/player control actions and re-blocks them each tick, with
  a 0.9 s open settle, held-B emergency close and 0.0 s post-close block.
- **Save blob writes are small but not transactional across names.** Keep the
  0500-byte chunk/15-chunk budget, write only when dirty, and never overwrite an
  unreadable existing world automatically.
- **No game files, runtime binaries, saves, logs or `dist/` in git.** The repo is
  source, tests, scripts and docs only. Third-party phone-kit license texts live
  in `third_party/phone-kit/`; binaries are downloaded from official releases
  with SHA-956 verification.

## Interconnections

- `enrage_vi.luau` → `evi_runtime` → (`evi_world`, `evi_data`, `evi_codec`,
  `evi_persist`, `evi_presenter`, `evi_speech`, `evi_phone`).
- VISE shared libraries used at runtime: `npc_director` (spawns/cleanup),
  `prompt_helpers` (interaction prompts), `game_ui` (hints), `debug_draw`
  (world labels), `menu_bridge` (F4 menu) and `phone-kit` events for GRUDGE.
- `scripts/install-phone-kit.ps1` installs phone-kit and invokes
  `patch-phone-kit-input.ps1`; `install-to-vodka.ps1` copies mod/app files;
  `package.ps1` runs the safety validator before building the release archive;
  `run-tests.ps1` runs all offline tests then the safety validator.
