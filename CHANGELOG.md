# Changelog

All notable changes to enRAGE VI are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
While the project is in `0.x`, minor releases may contain breaking changes.

## [Unreleased]

- Nothing yet since `0.1.0-alpha.3`.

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

[Unreleased]: https://github.com/peva3/enrage-vi/compare/v0.1.0-alpha.3...HEAD
[0.1.0-alpha.3]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.3
[0.1.0-alpha.2]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.2
[0.1.0-alpha.1]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.1
[0.1.0-alpha]: https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha
