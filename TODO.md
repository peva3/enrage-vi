# TODO.md — enRAGE VI

## Legend
- ✅ Complete
- 🔄 In Progress
- ⬜ Not Started

## Current Phase — Expanded build delivered, awaiting in-game verification

| # | Status | Description |
|---|--------|-------------|
| 1 | ✅ | Private repository `enrage-vi` with mod-only contents (game, VODKA, Anchor, research excluded) |
| 2 | ✅ | Scoping docs: full enRAGE remake guiding principle, implemented tier list, acceptance status |
| 3 | ✅ | Install VISE v0.9.1 into `C:\Games\GTA-VI\Vodka` (doctor healthy) and deploy mod scripts |
| 4 | ✅ | Pure core: identity, tempers, traits, backstories, grudges/tiers, cooling, deeds, factions/hierarchy/succession, economy, wars, social relations/death propagation, interrogation, telegraphs, recruits, encounters, newspapers, chronicle, daily tick |
| 5 | ✅ | Compact codec `EVIW1` + chunked story-save persistence + `vise.storage` fallback |
| 6 | ✅ | VISE Luau runtime: ped tracking/adoption, ambush spawn/combat/outcomes, mission gate, day rollover, F8 HUD, F4 menu actions, logs |
| 7 | ✅ | 22 offline tests across 9 files (initial POC) |
| 8 | ✅ | Package + install scripts; deployed to local VODKA scripts folder |
| 9 | ✅ | **Expanded core:** camps/holdings (reveal, raid, loot, leader grudge, war capture), mask/disguise rule, X-ray wounds, deterministic routines, spare-in-encounter recruit |
| 10 | ✅ | **Expanded runtime:** native `prompt_helpers` prompt (interrogate cycling / spare & recruit at low health), in-world `debug_draw` name tags, recruit companions via ped group membership, native hint box (`game_ui.hint`), overlay reader panels for newspaper/chronicle/hierarchy/X-ray/routine, 8 new menu actions |
| 11 | ✅ | Expanded tests: 28 passed across 13 files; static validator 0 errors / 0 warnings; package + deploy refreshed |
| 12 | ✅ | **Existing NPC voice reuse:** `evi_speech.luau` contexts + 0x48-byte request builder, runtime `_speak` on ambush/interrogation/spare/assault/kindness/companion/survival, F4 toggle, F8 speech state; `docs/voice-acting.md` research + local generation scope; tests → 31 passed across 15 files |
| 13 | ✅ | **Depth pass:** needs/stress/goals + `need` interrogation question; faction agendas shaping economy/strike/capture; funerals/processions next day; war declarations + territory; encounter squads by hate tier spawned/voiced/cleaned in runtime; codec updates; gap analysis in `docs/gap-analysis.md`; tests → 36 passed across 18 files |
| 14 | 🔄 | Manual in-game run of `docs/manual-test-checklist.md` on VODKA including voice checks V1–V9 and squad/funeral/agenda checks (pending user; agent cannot observe live game) |
| 15 | ⬜ | Triage in-game findings, tune native prompt/name-tag/companion/speech/squad/spawn/damage/save-blob behaviour |

## Completed Sprints

| Sprint | Status | Deliverable |
|--------|--------|-------------|
| 0 | ✅ | Private repo + scoping package (2026-12-19) |
| 1 | ✅ | POC implementation, offline verification, package, local VODKA/VISE deployment (2026-12-19) |
| 2 | ✅ | Expanded build: camps, disguise, wounds, routines, native prompts, name tags, companions, hints, reader panels (2026-12-19) |
| 3 | ✅ | Ambient NPC voice reuse + voice-acting research/scope (`docs/voice-acting.md`), 31/31 tests (2026-12-19) |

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
| N1 | ⬜ | Richer encounter flow: standoff dialogue beat, surrender/hold-up choice, nerve/morale, fistfight-only mode, aftermath loot |
| N2 | ⬜ | Companion depth: enter vehicles, laid-up timer below 30% health, send-home/call-back, companion voice barks |
| N3 | ⬜ | Camps as physical places with defenders/assault sequence, stash spots, supply wagons, camp blips on map, train robberies/checkpoints |
| N4 | ⬜ | Ped-level routine presence at spots, multiple witnesses/recognition, greet/taunt deeds via interaction target natives, town reputation numbers |
| N5 | ⬜ | Rendered X-ray/bullet-camera and permanent crippling effects beyond wound records/panel; in-engine custom speech/lip-sync RE |
| N6 | ⬜ | Map blips / war HUD, iFruit phone newspaper app, settings/INI or JSON content overrides, localisation, end-user packaging |
| N7 | ⬜ | Local voice generation pipeline V1–V4 per `docs/voice-acting.md` |

## Notes
- Architecture decisions live in `docs/adr/` (ADR-0001 stack accepted; ADR-0002 record-first identity accepted).
- Every slice carries its tests and updates `TODO.md` in the same commit.
- Game files, VODKA runtime, Anchor files and the parent `research/` folder are outside this repository and must never be committed here.
- Licensing and public-release checks remain intentionally deferred until before any public release.
