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
| 12 | 🔄 | Manual in-game run of `docs/manual-test-checklist.md` on VODKA (pending user; agent cannot observe live game) |
| 13 | ⬜ | Triage in-game findings, tune native prompt/name-tag/companion/spawn/damage/save-blob behaviour |

## Completed Sprints

| Sprint | Status | Deliverable |
|--------|--------|-------------|
| 0 | ✅ | Private repo + scoping package (2026-12-19) |
| 1 | ✅ | POC implementation, offline verification, package, local VODKA/VISE deployment (2026-12-19) |
| 2 | ✅ | Expanded build: camps, disguise, wounds, routines, native prompts, name tags, companions, hints, reader panels (2026-12-19) |

## Next feature backlog (after manual verification)

| # | Status | Description |
|---|--------|-------------|
| N1 | ⬜ | iFruit phone newspaper/chronicle app (reader overlay panel already in place), native interaction prompts for telegraphs on non-encounter nemeses |
| N2 | ⬜ | Deeper companion AI: enter vehicles, go home/laid-up timer, Ride With Me camp companions, companion combat orders |
| N3 | ⬜ | Camps as physical places with defenders/assault sequence, stash spots, supply wagons, camp blips on map, train robberies |
| N4 | ⬜ | Ped-level routine scenarios/seating at routine spots, time-of-day encounter weighting, saloon scenes, town reputation, funerals/processions |
| N5 | ⬜ | Rendered X-ray/bullet-camera and permanent crippling effects beyond wound records/panel |
| N6 | ⬜ | Deeper faction wars (multi-man battles, territory flips beyond camps, night shelling) and disguise visuals/mask items |
| N7 | ⬜ | Settings UI / tunable balance file, localisation, end-user packaging |

## Notes
- Architecture decisions live in `docs/adr/` (ADR-0001 stack accepted; ADR-0002 record-first identity accepted).
- Every slice carries its tests and updates `TODO.md` in the same commit.
- Game files, VODKA runtime, Anchor files and the parent `research/` folder are outside this repository and must never be committed here.
- Licensing and public-release checks remain intentionally deferred until before any public release.
