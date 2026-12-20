# TODO.md — enRAGE VI

## Legend
- ✅ Complete
- 🔄 In Progress
- ⬜ Not Started

## Current Sprint / Phase — Scoping and Spike 0

| # | Status | Description |
|---|--------|-------------|
| 1 | ✅ | Create private GitHub repository `enrage-vi` with mod-only contents (game, VODKA, Anchor, research excluded) |
| 2 | ✅ | Draft scoping docs: `SCOPE.md`, `docs/architecture.md`, `docs/native-spike-plan.md`, ADRs 0001–0002 |
| 3 | 🔄 | User confirms scoping decisions (SCOPE.md D1–D11 and four open questions) |
| 4 | ⬜ | Install VISE for VODKA 0.8.1; record version/hash in `docs/spike-0-report.md` |
| 5 | ⬜ | Back up test story save and confirm save location |
| 6 | ⬜ | Scaffold VISE Luau probe mod; verify P0–P1 (load, hot reload, module require) |
| 7 | ⬜ | Run probes P2–P6 (ped enumeration, spawn, relationships, combat task, damage/death/revive) |
| 8 | ⬜ | Run probes P7–P10 (persistence scope, overlay UI, mission gate, performance) |
| 9 | ⬜ | Run optional probe P11 (ambient adoption fingerprint) |
| 10 | ⬜ | Write `docs/spike-0-report.md` and go / no-go decision; update ADRs/SCOPE if fallbacks are needed |

## Slice backlog (after Spike 0)

| # | Status | Description |
|---|--------|-------------|
| S1 | ⬜ | **One grudge** — core domain: records, grudge scoring, tempers/traits/name generation, config, debug list, per-save blob; mistreating a ped creates a persistent record |
| S1a | ⬜ | Offline unit tests for scoring, tier thresholds, name/temper generation, serialization round-trip |
| S2a | ⬜ | **He remembers you (part 1)** — eligibility, cooldown, mission gate, off-screen spawn, relationship groups, name card |
| S2b | ⬜ | **He remembers you (part 2)** — approach/combat, outcome detection (killed/escaped/aborted), cleanup, record update, 10-minute demo checklist |
| S3 | ⬜ | **Social web** — relation graph, death propagation, faction tags/ranks as data |
| S4 | ⬜ | **Living world** — chronicle feed, rank promotions, tuning pass |

## Completed Sprints

| Sprint | Status | Deliverable |
|--------|--------|-------------|
| 0 | ✅ | Private repo + scoping package (2026-12-19) |

## Notes
- Architecture decisions are recorded in `docs/adr/`; both current ADRs are **proposed** until the user confirms SCOPE.md.
- Every slice carries its tests and updates `TODO.md` in the same commit as the implementation.
- Game files, VODKA runtime, Anchor files and the project `research/` folder are outside this repository and must never be committed here.
- Licensing and public-release checks are intentionally deferred until before any public release.
