# TODO.md — enRAGE VI

## Legend
- ✅ Complete
- 🔄 In Progress
- ⬜ Not Started

## Current Phase — POC delivered, awaiting in-game verification

| # | Status | Description |
|---|--------|-------------|
| 1 | ✅ | Private repository `enrage-vi` with mod-only contents (game, VODKA, Anchor, research excluded) |
| 2 | ✅ | Scoping docs updated: full enRAGE remake guiding principle, POC tier list, acceptance status |
| 3 | ✅ | Install VISE v0.9.1 into `C:\Games\GTA-VI\Vodka` (doctor healthy) and deploy mod scripts |
| 4 | ✅ | Pure core: identity, tempers, traits, backstories, grudges/tiers, cooling, deeds, factions/hierarchy/succession, economy, wars, social relations/death propagation, interrogation, telegraphs, recruits, encounters, newspapers, chronicle, daily tick |
| 5 | ✅ | Compact codec `EVIW1` + chunked story-save persistence + `vise.storage` fallback |
| 6 | ✅ | VISE Luau runtime: ped tracking/adoption, ambush spawn/combat/outcomes, mission gate, day rollover, F8 HUD, F4 menu actions, logs |
| 7 | ✅ | 22 offline tests across 9 files (VISE Mod Test Kit) — all passing; strict static validator clean |
| 8 | ✅ | Package + install scripts; staging zip produced; deployed to local VODKA scripts folder |
| 9 | 🔄 | Manual in-game run of `docs/manual-test-checklist.md` on VODKA (pending user; agent cannot observe live game) |
| 10 | ⬜ | Triage in-game findings, tune native spawn/combat/damage/save-blob behaviour |

## Completed Sprints

| Sprint | Status | Deliverable |
|--------|--------|-------------|
| 0 | ✅ | Private repo + scoping package (2026-12-19) |
| 1 | ✅ | POC implementation, offline verification, package and local VODKA/VISE deployment (2026-12-19) |

## Next feature backlog (after manual verification)

| # | Status | Description |
|---|--------|-------------|
| N1 | ⬜ | Native interaction prompts for interrogate / telegraph / recruit / spare; phone newspaper app and readable chronicle UI |
| N2 | ⬜ | Recruit/companion AI: followers, combat support, send home, Ride With Me |
| N3 | ⬜ | Camps, holdings, stash spots, supply wagons, camp takeovers, raids |
| N4 | ⬜ | Routine/schedule simulation and in-world name tags; mask/disguise/unmasking witnesses |
| N5 | ⬜ | X-ray/bullet-impact wound log and permanent crippling scars |
| N6 | ⬜ | Richer faction wars (multi-man battles, territory flips, town reputation, funerals/processions) |
| N7 | ⬜ | Settings UI / tunable balance file, localisation, end-user packaging |

## Notes
- Architecture decisions live in `docs/adr/` (ADR-0001 stack accepted; ADR-0002 record-first identity accepted).
- Every slice carries its tests and updates `TODO.md` in the same commit.
- Game files, VODKA runtime, Anchor files and the parent `research/` folder are outside this repository and must never be committed here.
- Licensing and public-release checks remain intentionally deferred until before any public release.
