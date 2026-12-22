# TODO.md — enRAGE VI

## Legend
- ✅ Complete
- 🔄 In Progress
- ⬜ Not Started

## Sprint 7 — Living-world feature buildout (alpha.5, in progress)

**Outcome:** ordinary street peds stop being anonymous scenery. Every nearby human ped gets a
generated name and a floating nameplate; first meetings show a name card; you can greet or
antagonize the nearest named ped; people you deal with persist in a lightweight people registry
(separate from the 16-nemesis ambient cap) and get promoted into full nemesis records when they
turn hostile; deeds spread to witnesses; street responses play out; proactive signals feed toasts,
hints and the GRUDGE phone PULSE tab; routines and hideouts get physical proximity hooks.

**Non-goals for this sprint:** paid/cloud services, new GitHub automation, game-file edits, custom
voice generation, rendered kill-cam, physical hideout interiors, radar blips (still backlog N3/N5/N6).

**Research notes (2026-12-22):**
- VISE v0.9.7 (2026-12-22) adds native GTA VI bottom-right phone notifications, two-way SMS/calls and
  the `phone_comms.luau` SDK (BOM: `_PHONE_NOTIFY`, `_SMS_*`, `_PHONE_INCOMING_CALL`), plus
  `social_feed.luau`. Local VODKA is on VISE 0.9.1; alpha.5 stays on 0.9.1 APIs and keeps
  phone-kit 0.3.0. Adopting VISE 0.9.7 phone notifications is a tracked follow-up (N10) once the
  user upgrades the runtime.
- Ambient ped scanning: VISE docs (`docs/re-deep/entity-lifecycle-1.0.2.1.md`,
  `plugins/vise-menu/src/scarlett_runtime.cpp`) confirm `PED::GET_PED_NEARBY_PEDS` (read-only,
  RVA `0x04BCB640`, `"h,buf,i32->"`) writes a RAGE 9 managed `scrArray*` pointer into out[0]:
  count at `+0x10` (u64, cap 32), 16-byte entity handles from `+0x28`. `vise.memory.read` (present
  in 0.9.1) decodes it safely; array is reclaimed at next wait so it is copied in the same tick.
  Falls back to `PED::GET_CLOSEST_PED` when the list is empty. Live confirmation in alpha.5 pending.
- Wider GTA VI mod scene: VISE 0.9.5-0.9.7 landed phone comms, social feed, wardrobe shops, custom
  weapons and controller/input fixes; nothing newer supersedes the 1.0.2.1 native profile used here.

| # | Status | Slice | Acceptance | Tests |
|---|--------|-------|------------|-------|
| F1 | Done (offline; live pending) | Ambient identity + nameplates + first-meeting cards + lightweight people registry | `World.make_person` generates unique identities; registry separate from nemesis cap (max 20, pruned/forgotten after 4 days); nameplates over nearby strangers (22 m) and known faces (45 m); one first-meeting card per new face (3 s throttle); codec round-trips `PERSON` lines and upgrades schema-2 saves | core_people, world_roundtrip_people, runtime_people, world_budget_people |
| F2 | Done (offline; live pending) | Greet / antagonize interaction prompt | Nearest named ped within 4.5 m gets a native `GREET <NAME>` prompt; press greets (+8 standing, 4 s per-ped cooldown, voice context `greet`); F9 antagonizes (-18 standing, debounced, voice `insult`/`taunt`/`bye`); hostile known faces (standing <= 25) are promoted into nemesis records preserving identity | core_people, runtime_people |
| F3 | Done (offline; live pending) | Visible street response + witness spread | Assault/killing/antagonize alerts nearby named witnesses (max 4, 26 m); witnesses lose standing and linked crew records gain scaled hate; street response (`walk_away`/`talk_back`/`square_up`/`demand_payoff`/`call_backup`) plays as signal + speech + hint | core_people, runtime_people |
| F4 | Done (offline; live pending) | Proactive signals + phone PULSE feed | First meeting, greet, antagonize, witness spread, response, promotion, routine sighting, hideout proximity and day events add timestamped signals (max 24); toasts/hints respect the safety gate; GRUDGE PULSE exposes signals, known faces, people/stranger stats and `grudge.people` | runtime_people, phone_people |
| F5 | Done (offline; live pending) | Physical world hooks | Known faces have routine presence per district/period (signal "seen around"); hideouts reveal within 45 m of their district anchor with hint/signal and operation hits require standing near the anchor | core_people, runtime_people |
| F6 | Done (offline; live pending) | Docs, validators, package, alpha.5 release | Allowlist adds `PED::GET_PED_NEARBY_PEDS` (29 natives); gap analysis / manual checklist (F1-F8) / CHANGELOG / README / test report updated honestly; tests (73/29 files) + strict Luau + safety validator clean; package `enrage-vi-v0.1.0-alpha.5.zip` (SHA-256 `c6519311e47a5426efa8d4021e013b362df7b3af3764b6ae4a8c98f0632d0a22`, 246,836 bytes) released and deployed to VODKA; alpha.4 and older releases marked superseded | run-tests.ps1, strict Luau check, package.ps1 |

## Current Phase — feature buildout tracked in Sprint 7 above; earlier GRUDGE delivery awaits in-game verification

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
| 7 | 🔄 | Living-world feature buildout (alpha.5): ambient identity + nameplates + people registry, greet/antagonize prompt + F9, street responses + witnesses, proactive signals + GRUDGE PULSE feed, routine presence + hideout proximity hooks; 73/73 tests across 29 files, strict Luau + safety validator (29 natives) clean, manual checks F1–F8 added; live in-game verification pending user run (2026-12-22) |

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
- Project is released under MIT (`LICENSE`); third-party notices remain in `THIRD_PARTY_NOTICES.md` and `third_party/phone-kit/`. Public alpha is `v0.1.0-alpha.5`; never commit game files, runtime binaries, saves or secrets (see `SECURITY.md`).
- GRUDGE phone app depends on third-party **phone-kit 0.3.0** (MIT OR Apache-2.0) and Windows WebView2; see `THIRD_PARTY_NOTICES.md`, `third_party/phone-kit/`, and `scripts/install-phone-kit.ps1`.
