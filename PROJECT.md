# PROJECT.md — enRAGE VI

> Repository facts for agents and contributors. This file belongs to the `enrage-vi` repository.

## What this repository is

Private proof-of-concept repository for **enRAGE VI** (working title), a Nemesis-style living-world mod for GTA VI story mode: persistent named NPCs, grudges, revenge encounters and consequences.

## Location and boundary

- Local path: `C:\Games\GTA-VI\enrage-vi` (its own git repository nested inside the game directory for convenience).
- GitHub: `peva3/enrage-vi` (private).
- **Must never be committed here:** GTA VI game files (`game_scarlett_master.exe`, `*.rpf`, `data/`, `pack/`, Xbox DLLs, config/xvd/pri files), the `Vodka/` runtime, Anchor instruction files (`AGENTS.md`, `skills/`, `routing.json`, `STARTUP.md`, platform configs) and the project's `research/` folder. They live in the parent directory and stay untracked.

## Runtime and tooling

- Target game build: GTA VI Xbox Series `1.0.2.1` (`game_scarlett_master.exe`) on Windows via **VODKA v0.8.1** at `C:\Games\GTA-VI\Vodka`.
- Mod framework: **VISE** (Luau first; C++20 fallback). Install VISE for VODKA before Spike 0; record exact version and hash in `docs/spike-0-report.md`.
- Scaffolder: VISE `vise-manage` CLI (`new-mod --lang luau`, `test`, `doctor`). Exact commands to be recorded after Spike 0 P1.
- No Python/Node/other stack exists in this repository yet.

## Layout

- `README.md`, `SCOPE.md`, `PROJECT.md`, `TODO.md` — overview, scoping brief, repo facts, task tracking.
- `docs/architecture.md` — strawman architecture and domain model.
- `docs/native-spike-plan.md` — Spike 0 probes and report template.
- `docs/adr/` — proposed architecture decisions.
- `src/`, `tests/` — to be created by the VISE Luau scaffold in Spike 0.

## Status

- 2026-12-19: Repository created privately; scoping package drafted. Next: user confirms `SCOPE.md`, then Spike 0.
- Licensing and public-release considerations are intentionally out of scope for this POC.

## Agent notes

- Read `SCOPE.md` and `docs/architecture.md` before writing code; the ADRs are proposals, not yet accepted.
- Keep legal concerns out of the POC scope per project owner direction; do not add legal checklists to scoping or slices.
- Prefer original implementations; do not copy code or content from other mods. Third-party API references may be used for compatibility.
