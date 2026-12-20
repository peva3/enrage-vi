# enRAGE VI (working title)

> A Nemesis-style living-world mod for GTA VI story mode. Private proof of concept.
> Status: **scoping** — decisions below are recommendations awaiting confirmation before code is written.

## What this is

An original GTA VI mod in which NPCs the player mistreats become remembered individuals with names, tempers and grudges. Grudges escalate into revenge encounters, nemeses can survive and return scarred, and consequences spread to the people around them. Inspired by the idea of RDR2's enRAGE mod and the Nemesis system; written from scratch for GTA VI.

## Target environment

- GTA VI Xbox Series build `1.0.2.1` (`game_scarlett_master.exe`) on Windows.
- Compatibility layer: VODKA v0.8.1.
- Framework: VISE (`vise-luau.asi` + `vise_core.dll`), Luau first; C++20 VISE plugin only if the Lua core hits a measured limit.
- Story mode, offline only.

## Repository scope

This repository contains the mod source, scoping documents, tests and tooling only. Game files, VODKA runtime files, Anchor instruction files and project research live outside this repository and must not be added to it. The repository is nested in the game folder for local convenience; git is initialised in `enrage-vi/`, not in the parent directory.

## Documents

| File | Purpose |
| --- | --- |
| [SCOPE.md](SCOPE.md) | Scoping brief: goal, non-goals, recommended decisions, acceptance, slices, questions to confirm |
| [docs/architecture.md](docs/architecture.md) | Domain model, core loop, encounter state machine, persistence and UI surfaces (strawman) |
| [docs/native-spike-plan.md](docs/native-spike-plan.md) | Spike 0: the in-game probes that must pass before building the POC |
| [docs/adr/0001-vise-luau-first.md](docs/adr/0001-vise-luau-first.md) | Proposed decision: VISE + Luau as the starting stack |
| [docs/adr/0002-record-first-npc-identity.md](docs/adr/0002-record-first-npc-identity.md) | Proposed decision: durable records own identity; peds are materialized for encounters |
| [TODO.md](TODO.md) | Task and slice tracking |
| [PROJECT.md](PROJECT.md) | Facts about this repository for agents and contributors |

## Next steps

1. Confirm or adjust the decisions in [SCOPE.md](SCOPE.md#decisions-to-confirm).
2. Install VISE into the VODKA folder and run Spike 0.
3. Record results in `docs/spike-0-report.md` and start Slice 1 (One Grudge).
