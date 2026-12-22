# TODO.md — enRAGE VI

## Legend
- ✅ Complete
- 🔄 In Progress
- ⬜ Not Started

## Current Phase — GRUDGE phone app delivered, awaiting in-game verification

| # | Status | Description |
|---|--------|-------------|
| 1 | ✅ | Private repository `enrage-vi` with mod-only contents (game, VODKA, Anchor, research excluded) |
| 2 | ✅ | Scoping docs: full enRAGE remake guiding principle, implemented tier list, acceptance status |
| 3 | ✅ | Install VISE v0.9.1 into `C:\Games\GTA-VI\Vodka` (doctor healthy) and deploy mod scripts |
| 4 | ✅ | Pure core: identity, tempers, traits, backstories, grudges/tiers, cooling, deeds, crews/hierarchy/succession, economy, wars, social relations/death propagation, interrogation, burner messages, recruits, encounters, local news, chronicle, daily tick |
| 5 | ✅ | Compact codec (`EVIW2` schema 2, legacy `EVIW1` decode) + chunked story-save persistence + `vise.storage` fallback |
| 6 | ✅ | VISE Luau runtime: ped tracking/adoption, ambush spawn/combat/outcomes, mission gate, day rollover, F8 HUD, F4 menu actions, logs |
| 7 | ✅ | 22 offline tests across 9 files (initial POC) |
| 8 | ✅ | Package + install scripts; deployed to local VODKA scripts folder |
| 9 | ✅ | **Expanded core:** gang hideouts/operations (reveal, hit for product and cash, leader grudge, war seizure), mask/disguise rule, trauma/X-ray wounds, deterministic routines, spare-in-encounter recruit |
| 10 | ✅ | **Expanded runtime:** native `prompt_helpers` prompt (interrogate cycling / spare & recruit at low health), in-world `debug_draw` name tags, recruit companions via ped group membership, native hint box (`game_ui.hint`), overlay reader panels for newspaper/chronicle/hierarchy/X-ray/routine, 8 new menu actions |
| 11 | ✅ | Expanded tests: 28 passed across 13 files; static validator 0 errors / 0 warnings; package + deploy refreshed |
| 12 | ✅ | **Existing NPC voice reuse:** `evi_speech.luau` contexts + 0x48-byte request builder, runtime `_speak` on ambush/interrogation/spare/assault/kindness/companion/survival, F4 toggle, F8 speech state; `docs/voice-acting.md` research + local generation scope; tests → 31 passed across 15 files |
| 13 | ✅ | **Depth pass + GTA VI-native adaptation:** needs/stress/goals + `need` interrogation question; crew agendas shaping product/cash/strike/hideout seizure; street memorials next day; crew war declarations + turf; encounter squads by hate tier spawned/voiced/cleaned in runtime; camps -> gang hideouts, supplies/treasury -> product/cash, funerals -> street memorials, telegraphs -> burner messages; codec `EVIW2` schema 2 with legacy `EVIW1` decode; GTA VI-native gap analysis in `docs/gap-analysis.md`; tests → 37 passed across 19 files |
| 14 | ✅ | **GRUDGE Tier B phone app:** phone-kit 0.3.0 installed into VODKA (plugin/host/runtime/SDK, SHA-256 verified) + `scripts/install-phone-kit.ps1`; HTML/CSS/JS app in `mod/phone_app/grudge/` with original 128x128 icon and six handset-rendered tabs (PULSE, TARGETS, CREWS, WIRE, ALLIES, LAB); `evi_phone.luau` snapshot/action/queue-poll bridge wired through `evi_runtime.luau`; runtime helper refactor so app and F4 menu share actions; **live-test fix:** keyboard navigation verified in-game; `scripts/patch-phone-kit-input.ps1` v3 reads game control actions (frontend nav/select/cancel families, groups 0+2, enable→read→block) so PS5/DualSense pads work when `vise.input.pad_connected()` is false under Kerosene, plus settle window, repeat, held-B (1.2 s) emergency close, and removal of the persistent bottom-left F8 hint line; **GRUDGE layout pass:** single-column large-tile/large-type handset UI with scrollable tab strip, full-width rows/buttons/toggles; README restyled (centered header, badges, quick links, tables, install/troubleshooting); **safety guardrails:** composite mission/cutscene/fade/control busy gate pauses and cleans up own cast/companions/prompt/hints, ambient eligibility rejects mission entities/vehicle/own/combat peds, `HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY` damage attribution, vehicle guard, 29-native static allowlist + pure-core/save-budget/phone-patch validator wired into `run-tests.ps1` and `package.ps1` (`docs/safety-guardrails.md`, manual checks S1-S8); tests → 44 passed across 22 files; host preview + headless CDP checks at 345x603 pass with zero overflow/errors; live controller + safety checks pending |
| 15 | ✅ | **RDR2 enRAGE compatibility research + calm/save hardening:** documented what RDR2 enRAGE 0.9.7.1/0.9.5.3 actually did for base-game safety and its live-play edge cases (`docs/rdr2-enrage-compatibility-notes.md`); added 3 s load grace, 2.5 s post-busy settle, >200 m fast-travel jump cleanup + 4 s settle (companions kept), best-effort 15 min scripted-scene/random-event hold via nearest non-owned mission entity, `SAFETY HOLD`/`SAVE READ-ONLY` F8 lines, and read-only save fail-safe for unreadable existing blobs until explicit Reset world; `evi_phone` and F4 actions share the new holds; validator requires calm markers + production entry calm options; new `tests/safety_calm.test.luau` (4 tests) → 49 passed across 24 files, static Luau + safety validator clean; manual safety checklist expanded to S1–S9 |
| 16 | ✅ | **Public alpha release preparation:** repo made public with SEO metadata/topics/description, README rewritten for public alpha with FAQ, MIT `LICENSE`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `SUPPORT.md`, `CHANGELOG.md`, `DEEPDIVE.md`, `INSTALL.md` (VODKA/larp, VISE, phone-kit, launchers/tools), `.github` issue/PR templates + CODEOWNERS, `.editorconfig`; installers accept `-Target` with runner auto-detection and release archive works with `tools\install-*.ps1`; package is versioned `enrage-vi-v0.1.0-alpha.2.zip` with docs + license + installers; GitHub release `v0.1.0-alpha.2` published |
| 17 | 🔄 | Manual in-game run of `docs/manual-test-checklist.md` on VODKA, starting with GRUDGE phone tests P1–P9, safety S1–S9, plus voice checks V1–V9 and hideout/street-memorial/agenda/squad checks (open for alpha testers; agent cannot observe live game) |
| 18 | ⬜ | Triage in-game findings, tune native prompt/name-tag/companion/speech/squad/phone/spawn/damage/save-blob/calm-window behaviour; live-verify candidate wanted/arrest/interior natives before allowlisting |
| 19 | ✅ | **Third hardening sweep + public alpha `v0.1.0-alpha.3`:** refused `save_get` fails safe to read-only while truly empty saves still write; scripted scenes appearing mid-encounter abort encounters/dismiss companions; generation-tagged async encounter/companion spawn callbacks + pending-companion duplicate-call guard; world-side encounter reconcile/resolved count; ambient pruning protects squad allies and refuses cap growth; multi-gap vacancy repair + release rank; masked death of known nemeses kills without witnessed deed; stale decoded `next_id` sanitised; interrogation malformed-data guards; threaten clears paid-off; GRUDGE action refresh, stale-load sequencing, non-bridge error handling, wire-mode focus stability, local-only hideout hits; dead code + vacuous assertion removed; tests → 58 passed across 24 files (2026-12-19) |
| 20 | ✅ | **Live log fix + public alpha `v0.1.0-alpha.4`:** first extended in-game log showed `paused (fade)` never clearing; read-only live probe confirmed `PLAYER::IS_PLAYER_CONTROL_ON(0)=false` while `IS_PLAYER_PLAYING(0)=true` and the player ped was alive. Removed the misused interaction-validity native from the busy gate and allowlist (now 28 natives), added `PED::IS_PED_DEAD_OR_DYING` player check and busy-reason transition logging; diagnosed and removed temporary `evi-probe` scripts from `Vodka\scripts`; 58/58 tests and validators clean (2026-12-21) |

## Completed Sprints

| Sprint | Status | Deliverable |
|--------|--------|-------------|
| 0 | ✅ | Private repo + scoping package (2026-12-19) |
| 1 | ✅ | POC implementation, offline verification, package, local VODKA/VISE deployment (2026-12-19) |
| 2 | ✅ | Expanded build: gang hideouts/operations, disguise, wounds, routines, native prompts, name tags, companions, hints, reader panels (2026-12-19) |
| 3 | ✅ | Ambient NPC voice reuse + voice-acting research/scope (`docs/voice-acting.md`), 31/31 tests (2026-12-19) |
| 4 | ✅ | Depth pass + GTA VI-native adaptation: needs/stress/goals, crew agendas, street memorials, war declarations + turf, squads, EVIW2 codec + legacy decode, gap analysis reframed to GTA VI mechanics, 37/37 tests (2026-12-19) |
| 5 | ✅ | Phone app research + Tier B build: phone-kit 0.3.0 dependency, GRUDGE app (HTML/CSS/JS + original icon), `evi_phone` bridge, runtime helpers, 44/44 tests, host preview + DOM checks (2026-12-19) |
| 6 | ✅ | Safety guardrails + RDR2 enRAGE compatibility pass: busy gate, calm windows (load/settle/jump/story-scene hold), read-only save fail-safe, validator + 49/49 tests across 24 files, manual checklist S1–S9 (2026-12-19) |

## Voice generation backlog (scoped in `docs/voice-acting.md`; not built yet)

| # | Status | Description |
|---|--------|-------------|
| V1 | ⬜ | `tools/voice/build_corpus.py` — build per-voice reference clips + transcripts from existing ambient dialog |
| V2 | ⬜ | `tools/voice/generate_lines.py` + `voice/manifest.json` — local TTS/voice-cloning + conversion for interrogation answers and spare/recruit lines |
| V3 | ⬜ | `tools/voice/validate_voice_pack.py` — ASR WER, speaker similarity, duration/loudness/size gates |
| V4 | ⬜ | `mod/lib/evi_voice.luau` — custom clip lookup + `vise.audio.play_at` positional playback + subtitle, falling back to ambient context/text |

## Next feature backlog (after manual verification; see `docs/gap-analysis.md` §4)

| # | Status | Description |
|---|--------|-------------|
| N1 | ⬜ | Street encounter flow: standoff dialogue beat, shakedown/hold-up, surrender, nerve/morale, fistfight-only mode, aftermath loot |
| N2 | ⬜ | Companion depth ("roll with me"): enter vehicles/ride shotgun, laid-up timer below 30% health, call/send-home via phone, companion voice barks |
| N3 | ⬜ | Hideout operations as physical places: guards at hideout coordinates, safe/stash objective, multi-step hit, daily stash spots, timed contraband runs (cargo truck, boat, armored van), road checkpoints, radar blips |
| N4 | ⬜ | District life + recognition: ped-level routine presence at bars/clubs/gyms/marinas/motels/workplaces, multiple witnesses, greet/taunt deeds via interaction target natives, per-district street rep/heat numbers |
| N5 | ⬜ | Optional trauma/kill-cam and body-part injury debuffs beyond wound records/panel; in-engine custom speech/lip-sync RE |
| N6 | ⬜ | Radar blips + turf/operation HUD, settings/content overrides, radio/social feed integration, localisation, end-user packaging |
| N7 | ⬜ | Local voice generation pipeline V1–V4 per `docs/voice-acting.md` |
| N8 | ✅ | **GRUDGE Tier B in-game phone app**: single iFruit tile + phone-kit 0.3.0 handset render target + HTML/CSS/JS app, Luau bridge, six tabs (PULSE/TARGETS/CREWS/WIRE/ALLIES/LAB), offline tests, host preview and manual phone checklist P1–P9 (2026-12-19) |
| N9 | ⬜ | GRUDGE phone follow-ups: GPS/map destination buttons (needs authored z coords), callable Contacts/native call screen integration, in-app notes/objectives for operations, optional phone-kit frame/UX polish |

**Not GTA-native (dropped from backlog):** camping/camp upkeep, trains, stagecoaches, wagons, horse care, frontier towns/saloons/sheriffs, wilderness natural spots, chapter/era/epilogue transitions, RDR2-style night shelling. See `docs/gap-analysis.md` §1.

## Notes
- Architecture decisions live in `docs/adr/` (ADR-0001 stack accepted; ADR-0002 record-first identity accepted).
- Every slice carries its tests and updates `TODO.md` in the same commit.
- Game files, VODKA runtime, Anchor files and the parent `research/` folder are outside this repository and must never be committed here.
- Project is released under MIT (`LICENSE`); third-party notices remain in `THIRD_PARTY_NOTICES.md` and `third_party/phone-kit/`. Public alpha is `v0.1.0-alpha.4`; never commit game files, runtime binaries, saves or secrets (see `SECURITY.md`).
- GRUDGE phone app depends on third-party **phone-kit 0.3.0** (MIT OR Apache-2.0) and Windows WebView2; see `THIRD_PARTY_NOTICES.md`, `third_party/phone-kit/`, and `scripts/install-phone-kit.ps1`.
