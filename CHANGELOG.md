# Changelog

All notable changes to enRAGE VI are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
While the project is in `0.x`, minor releases may contain breaking changes.

## [Unreleased]

- Nothing yet since `0.1.0-alpha.6`.

## [0.1.0-alpha.6] - 2026-12-22

Sprint 8: Encounter Flow 2.0 + safety/tuning. Offline-verified (88 tests across
33 files; strict Luau 12 files 0 errors/0 warnings; safety validator 30 natives); live
in-game verification of the new flow is pending.

### Added

- **Encounter Flow 2.0 (standoff beats):** encounters now start with a standoff
  phase (default 6 s once the nemesis closes in). The demand follows temper
  (`toll` for Greedy, `fight` for Hothead, `apology` for Proud, `warning` for
  Coward/others). A nerve/morale score (temper, hate, rank, crew allies vs your
  companions, fists-only modifier) sets the mood: `hold`, `waver` or `break`.
  - The native prompt becomes `TALK DOWN <NAME>` during standoff: wavering
    (below Vengeful) or broken nemeses accept and the encounter resolves as
    `talked_down` (3-day cooldown, -5 hate); hold types refuse and the standoff
    becomes a fight, switching the prompt back to `INTERROGATE`.
  - **F9** during standoff provokes / shakes down: a broken nemesis surrenders
    (`surrendered`, left alive, hands over crew cash/product, leader/crew gets a
    scaled threaten deed); otherwise a fight starts.
  - If the timer expires, a broken nemesis backs down (`backed_down`); otherwise
    the standoff turns into a fight.
  - Deterministic location flavor variants (`street`, `alley`, `parking_lot`,
    `diner`, `waterfront`, `motel`) shown in hints/logs/signals and F8.
  - **Fists-only rolls**: `fists_only_chance` (default 0.25) marks an encounter
    as fists-only; GTA menu/GRUDGE toggle can force it on/off.
  - **Aftermath loot**: killed and surrendered encounters strip capped cash and
    product from the target's crew treasury (rank-scaled: Leader 90/4 ... Soldier
    25/1) into world stats (`loot_cash`, `loot_product`) + chronicle; new stats
    `standoffs`, `talked_downs`, `surrenders`.
  - New outcomes `talked_down`, `backed_down`, `surrendered` with toasts; active
    encounter codec fields (`phase`, `fists_only`, `variant`, `demand_kind`,
    `demand_text`, `nerve`, `player_backup`) are additive on the `ACTIVE` line
    (schema stays 3; old saves default to `approach`).
- **Settings & tuning module (`evi_settings.luau`, pure):** defaults + clamped
  validation for `auto_ambush`, `encounter_standoff_seconds`,
  `encounter_timeout`, `fists_only_chance`, `talk_down_enabled`, `scan_enabled`,
  `nameplates_enabled`, `greet_enabled`, `calm_while_wanted`, `interior_hold`,
  `companion_limit`, `greet_cooldown`, `scan_interval`. Runtime loads/saves
  overrides through `vise.storage` key `enrage_vi_settings` (hook-injectable);
  invalid types are rejected, out-of-range values clamped, failures non-fatal.
  New F4 actions and GRUDGE LAB toggles: Auto ambush, Calm while wanted,
  Fists-only encounters.
- **Safety parity:** calm-while-wanted hold uses the verified 1.0.2.1
  `PLAYER::GET_PLAYER_WANTED_LEVEL` (`h->i32`, added to allowlist -> 30 natives).
  While wanted (and enabled) new encounters/adoption/prompts/actions pause with
  `safety gate: calm hold (wanted N)` and release through
  `safety gate: calm clear (wanted)` + settle. Optional interior hold follows the
  injectable `in_interior` hook (no unverified native added yet). Auto ambush
  toggle stops automatic selection while manual triggers still work.
- **GRUDGE phone:** PULSE encounter card shows Standoff badge, demand, nerve,
  variant, fists-only and Talk down / Provoke buttons; PULSE stats include loot,
  standoffs, talked downs and surrenders; settings include the new toggles; new
  actions `talk_down`, `provoke`, `toggle_auto_ambush`, `toggle_calm_wanted`,
  `toggle_fists_only`.
- **F4 menu:** 26 actions (added the three new toggles); F8 debug panel shows
  standoff state and a settings summary line.

### Changed

- Old saves remain compatible: schema 2/3 decode; `ACTIVE` lines without the
  new fields default to phase `approach`, zero loot/standoff stats.
- Legacy encounter prompt tests explicitly set `encounter_standoff_seconds = 0`
  to keep testing the immediate `INTERROGATE` path.

### Tests

- 88 passed across 33 files (new: `core_encounter_flow`, `runtime_encounter_flow`,
  `settings`, `safety_parity`); strict Luau 12 files 0 errors / 0 warnings;
  safety validator OK with 30 audited natives.

### Research

- VISE v0.9.7 is still the latest upstream release (`55d46f9`); `phone-kit` is
  still 0.3.0. Local `world_nav.luau` already exposes blips + GPS routes
  (`WorldNav.add_coord_blip/start_gps_route/remove_blip/tick/cleanup`) for
  Sprint 10 without new raw natives. `PLAYER::GET_PLAYER_WANTED_LEVEL` is
  verifiedly `h->i32` (16-byte ped handle). A parallel GTA VI VISE mod
  `5TXdYWK/vise-nemesis` (binary `.asi`) confirms vehicle-chase ambushes, helper
  squads, map markers and wounded-boss flee/return as community-expected beats;
  tracked in Sprint 9/10.

## [0.1.0-alpha.5] - 2026-12-22

Living-world feature buildout: ordinary street peds become named people you can meet,
greet, antagonize and remember. Offline-verified (73 tests across 29 files); in-game
verification of the new ambient scan/nameplate/interaction features is pending.

### Added

- **Ambient identity and nameplates:** around the player, nearby eligible human peds
  get generated names, tempers, trades and quirks (transient until you deal with them).
  Floating nameplates show strangers within 22 m and known faces within 45 m, nearest
  first, capped at 8 on screen. A first-meeting card appears when you get within 6 m of
  a new face (throttled to one card every 3 s).
- **People registry:** a lightweight persistent registry (max 20, separate from the
  16-nemesis ambient cap) remembers people you greet, antagonize, witness or hurt.
  Untouched strangers are forgotten after 4 days; faces linked to nemesis records are
  protected. Saved as compact `PERSON|...` lines in the `EVIW2` codec; schema 2
  (alpha.4) saves decode and upgrade automatically (schema 3).
- **Greet / antagonize interaction:** the nearest named ped within 4.5 m gets a native
  `GREET <NAME>` prompt. Pressing it raises standing (+8) and plays the `greet` voice
  context. **F9** antagonizes (-18 standing, `insult`/`taunt` voice); a hostile known
  face (standing <= 25) is promoted into a full ambient nemesis record with the same
  name, temper, traits, trade and backstory and a Resentful grudge.
- **Street response and witnesses:** hostile faces answer with `walk_away`,
  `talk_back`, `square_up`, `demand_payoff` or `call_backup` based on temper and
  standing. Assaults, killings and public antagonizing alert up to 4 nearby named
  witnesses within 26 m: witnesses lose standing, and a witness linked to a nemesis
  record passes scaled hate to that record.
- **Proactive signals:** session signal feed (max 24) logs and feeds toasts for first
  meetings, greetings, antagonizing, street responses, witness spread, promotions,
  routine sightings, hideout discovery/proximity and daily news. The GRUDGE PULSE tab
  now shows recent signals, faces you know, People known and Nearby faces counts;
  new `grudge.people` bridge call returns the registry.
- **Physical world hooks:** known faces have routine presence per district/period
  ("Seen around ..." signal when entering their district in that period); being near a
  district's hideout anchor (45 m) reveals it, shows a hint, and local hideout hits
  now require standing near the anchor.
- **Ambient scan native:** `PED::GET_PED_NEARBY_PEDS` added to the audited allowlist
  (29 natives). It is a read-only query decoded with `vise.memory.read` (RAGE 9
  managed `scrArray*`: count at +0x10, 16-byte handles from +0x28) and falls back to
  `PED::GET_CLOSEST_PED` when empty or unavailable. Layout is corroborated by VISE
  `docs/re-deep/entity-lifecycle-1.0.2.1.md` and VISE Menu `scarlett_runtime.cpp`;
  live confirmation in game is pending.

### Changed

- Safety holds now also clear the ambient street scan, remove social prompts and
  suppress nameplates/cards; fast-travel jumps drop the scan.
- `World.adopt_ambient` accepts need/stress/goal and a quiet flag; promoted people keep
  their generated identity and lore.
- `Presenter` adds person cards, compact nameplate labels and greet/antagonize/
  witness/street-response toasts; F8 debug panel shows People known, Strangers nearby
  and Signals counts.

### Tests

- 73 passed across 29 files (new: `core_people`, `world_roundtrip_people`,
  `runtime_people`, `phone_people`, `world_budget_people`); strict Luau validator
  0 errors / 0 warnings; safety validator OK with 29 audited natives.

### Research

- VISE v0.9.7 (2026-12-22) adds native bottom-right phone notifications, two-way
  SMS/calls (`phone_comms.luau`) and a social feed SDK (`social_feed.luau`). The local
  VODKA install is on VISE 0.9.1, so alpha.5 keeps 0.9.1 APIs and phone-kit 0.3.0;
  optional VISE 0.9.7 notification integration is tracked as backlog item N10.

## [0.1.0-alpha.4] - 2026-12-21

Critical live-fix release after the first extended in-game session logs.

### Fixed

- **Busy gate no longer stays stuck paused:** on GTA VI `1.0.2.1`,
  `PLAYER::IS_PLAYER_CONTROL_ON` is the interaction-validity query (it takes a
  prompt id, as VISE's `prompt_helpers` documents), not a player-control check.
  Calling it with the player index returned false during normal play, so the
  safety gate entered `no_control` after the first fade and never cleared:
  ambient tracking, encounters, prompts, actions and most HUD output stayed
  paused for the whole session. The check was removed from the runtime, the
  allowlist and the docs; the gate now uses mission/cutscene/fade checks plus
  `PED::IS_PED_DEAD_OR_DYING` on the player and `PLAYER::IS_PLAYER_PLAYING`.
- **Busy reason transitions are logged:** while a hold remains active, a
  change of reason (for example `fade -> no_control`) now logs
  `safety gate: busy reason X -> Y` instead of changing silently.
- **Static allowlist:** 28 audited natives (removed the misused
  `PLAYER::IS_PLAYER_CONTROL_ON`); validator requires
  `PLAYER::IS_PLAYER_PLAYING` instead.
- **Live log verification:** the alpha.3 session log showed the exact stuck
  sequence (`paused (fade)` with no later `clear`, no tracked/deed/encounter
  logs). A temporary read-only probe confirmed `ctrl=false` while
  `playing=true`, `pdead=false`, `peddead=false`; the probe was removed after
  diagnosis. Offline suite remains 58 passed across 24 files; strict Luau and
  safety validators clean.

## [0.1.0-alpha.3] - 2026-12-19

Third hardening sweep. Published as a normal Latest GitHub release with the
versioned zip + `.sha256` assets.

### Fixed

- **Refused save reads fail safe:** a `save_get` refusal (`unavailable`) is no
  longer mistaken for a genuinely empty save. Any read error on the gameui
  backend now enters read-only mode so a later successful read cannot overwrite
  an existing world; a real empty save (`gen, nil`) still creates and writes a
  fresh world normally.
- **Scripted scenes pause live actors:** when a scripted-scene/mission-entity
  hold starts while an encounter or companions are active, the runtime now
  aborts the encounter, cleans up its cast/prompt and dismisses companions just
  like the mission/cutscene busy gate.
- **Stale async spawn callbacks:** encounter and companion spawn callbacks now
  carry a generation token. A late callback from an aborted encounter or a
  cleaned-up companion spawn is ignored instead of attaching the wrong ped to a
  newer encounter/companion slot. Pending companion spawns also block duplicate
  call actions while the first spawn is still in flight.
- **Encounter/world reconcile:** world-side deaths or changes that end an active
  encounter clean up runtime actors/handles/prompts; a world-side kill of the
  encounter target now counts as a resolved encounter. `resolve_encounter`
  rejects unknown outcomes without clearing the active encounter.
- **Ambient roster protection:** ambient pruning now protects active encounter
  squad allies (not just the target), and refuses to grow past the ambient cap
  when no ambient record is prunable instead of exceeding it.
- **Roster/vacancy robustness:** released recruits rejoin at Soldier rank, and
  crew vacancy filling restores a full chain of command even when multiple
  seats are open in an edited/corrupt save.
- **Masked deaths of known nemeses:** an already-adopted record killed while
  masked now dies (and schedules its memorial) instead of staying alive; only
  the witnessed killing deed, wounds and hate change are suppressed.
- **Decoded saves keep ids unique:** `World.decode` bumps a stale `next_id`
  past the highest existing `nNNNN` record id so a new record can never
  overwrite an existing person's history.
- **Interrogation resilience:** missing faction data or an unknown deed kind
  from an edited save no longer crashes `stash`/`plans`/`grudge` answers.
- **Message state:** threatening a paid-off target breaks the deal and clears
  `paid_off`. Simulated/menu kill and kindness actions fall back to the top
  living nemesis when the tracked one is dead; X-ray does the same.
- **GRUDGE phone app:** action refreshes force a view update (`loadTab(true, true)`),
  stale async tab/detail responses cannot overwrite newer views, non-bridge
  errors (such as a stale target "not found") no longer show the offline bridge
  screen, and switching Wire modes no longer loses focus on the next polling
  render. `hit_operation` only accepts the hideout in the player's current
  district.
- **Cleanups:** removed dead `Persist.clear`/unused helpers, fixed a vacuous
  runtime-core assertion and updated tests (58 offline tests across 24 files).

## [0.1.0-alpha.2] - 2026-12-19

Second hardening sweep before wider posting. Published as a normal GitHub
release (clearly titled Alpha) so the downloadable zip appears as the Latest
release on the repository sidebar.

### Fixed

- **HUD render-thread safety:** `get_overlay_state` no longer evaluates
  `_safety_hold()` (which can call native hooks). The last hold is cached on the
  script tick, so the DX12 HUD callback stays pure and never calls
  `vise.native.call` off-thread.
- **Recruiting officers leaves no dead vacancy:** `World.recruit_record` now
  promotes/backfills the crew like a death does, so recruiting a leader/captain
  does not leave a crew leaderless forever.
- **Save switching clock reset:** a generation change clears `last_hour`, so
  loading a save earlier in the day no longer causes a phantom day advance.
- **Save failure throttling:** failed writes reset the save interval and log
  each distinct error once instead of retrying/logging every tick.
- **Hideout intel no longer leaks:** undiscovered non-local hideouts report
  `intel = false` with zeroed stock/guards, and GRUDGE shows "No intel yet".
- **GRUDGE back button during confirm dialog:** Circle/B now closes the reset
  confirmation instead of putting the phone away.
- **Worst-case save budget test:** a full 48-record/16-ambient world with capped
  deeds, wounds and relations is verified to fit 15 x 3500-byte chunks
  (49 offline tests across 24 files).

## [0.1.0-alpha.1] - 2026-12-19

Pre-release hardening pass before wider posting.

### Fixed

- **Burner messages while masked:** peace, threaten and pay-off messages now
  reach the target when the player is wearing a mask (a mask hides your face on
  the street, not on a direct message).
- **Masked deeds no longer pollute the roster:** witnessed damage or a simulated
  assault while masked no longer adopts a new ambient ped into the world only
  for the masked deed to be rejected.
- **Story-save switching:** the runtime now follows VISE's save-blob generation,
  handles `not_read` and unreadable saves in read-only mode, and reloads a newly
  loaded story save's own world (with a short settle) instead of keeping the old
  world and failing writes with a stale generation. A gameui write failure is
  reported instead of being silently mirrored to `vise.storage`.
- **Version and copy consistency:** GRUDGE reports `0.1.0-alpha.1`, the F4 menu
  and entry script no longer say "proof of concept", and docs that implied live
  controller navigation was confirmed now state it is pending verification.
- **Dead code removed:** unused runtime/world/presenter helpers were deleted.

## [0.1.0-alpha] - 2026-12-19

First public alpha for testing. **Work in progress:** the mod loads in game on
VODKA 0.8.1 + VISE 0.9.1 and the GRUDGE phone app renders on the iFruit handset;
some live flows (PS5 controller navigation, full GRUDGE P1-P9 and safety S1-S9
checks) are still being verified.

### Added

- **GTA VI-native living world and Nemesis system:** 8 crews with four-rank
  hierarchies, promotions and succession, product/cash economies, crew agendas,
  crew wars, turf and gang hideouts, street memorials, routines, borough
  newspapers, burner messages, interrogation, mask/disguise rules, kin/friend
  grudge inheritance, wounds/scars and encounter squads.
- **GRUDGE iFruit phone app (primary UI):** a single home-screen tile opens a
  single-column, large-type handset app with Pulse, Targets, Crews, Wire, Allies
  and Lab tabs. Requires phone-kit 0.3.0 and WebView2.
- **PS5 controller input compatibility:** the phone-kit installer patch reads the
  game's own frontend/player control actions when VISE's pad APIs do not report a
  DualSense pad, with a held-B emergency close and a post-close control block.
- **Fallback controls:** F8 debug panel, F4 VISE Menu page, native prompts,
  toasts, name cards, reader panels and in-world name tags.
- **Living-world safety guardrails:** composite mission/cutscene/fade/control
  busy gate, 3 s load grace, 2.5 s post-busy settle, fast-travel jump cleanup +
  4 s settle, best-effort 15 min scripted-scene/random-event hold, mission-entity
  and vehicle exclusions, player-only damage attribution, owned-actor cleanup,
  and a read-only save fail-safe for unreadable saved worlds.
- **Offline verification tooling:** 48 tests across 23 files using the VISE Mod
  Test Kit, a strict Luau syntax validator, a 29-native static safety/allowlist
  validator and a deterministic package script.
- **Installer and packaging tools:** `install-phone-kit.ps1`,
  `install-to-vodka.ps1`, `patch-phone-kit-input.ps1` and `package.ps1`, plus
  `INSTALL.txt` and manual test checklist in the release archive.
- **Repository docs and community files:** README, architecture, RDR2 enRAGE
  compatibility research, safety design, manual checklist, test report, gap
  analysis, roadmap/TODO, contributing, security, support, code of conduct,
  issue templates and pull request template.

### Known limitations (alpha)

- Requires GTA VI Xbox Series build `1.0.2.1` story mode, a VISE-enabled runner
  (tested on VODKA 0.8.1 on Windows), VISE 0.9.1, phone-kit 0.3.0, WebView2 and
  Windows PowerShell for the installers.
- **Alpha / work in progress:** live in-game testing is open, but PS5 controller
  navigation in GRUDGE and the full manual checklist (P1-P9, S1-S9) still need
  confirmation on your setup.
- Some RDR2 enRAGE safety mechanisms remain open: model-name heuristics for
  random events, full nearby-ped scanning, explicit wanted/arrest holds and
  interior/weapon-banned-zone holds.
- Saves are per-save VISE blobs; back up your save before testing. No game
  files, runtime binaries or saves are distributed in this repository.

[Unreleased]: https://github.com/peva3/enrage-vi/compare/v0.1.0-alpha.6...HEAD
[0.1.0-alpha.6]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.6
[0.1.0-alpha.5]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.5
[0.1.0-alpha.4]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.4
[0.1.0-alpha.3]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.3
[0.1.0-alpha.2]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.2
[0.1.0-alpha.1]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.1
[0.1.0-alpha]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha
