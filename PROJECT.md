# PROJECT.md — enRAGE VI

> Repository facts for agents and contributors. This file belongs to the `enrage-vi` repository.

## What this repository is

Private proof-of-concept repository for **enRAGE VI** (working title), a GTA VI remake of the RDR2 enRAGE living-world / Nemesis system. Story mode only. Guiding principle: keep enRAGE's design choices and breadth; make GTA VI-specific changes only where the platform requires them.

## Location and boundary

- Local path: `C:\Games\GTA-VI\enrage-vi` (own git repository nested inside the game directory for convenience).
- GitHub: `peva3/enrage-vi` (private).
- **Must never be committed here:** GTA VI game files, the `Vodka/` runtime, Anchor instruction files and the parent project's `research/` folder. They stay in the parent directory.

## Runtime and tooling

- Target game: GTA VI Xbox Series `1.0.2.1` (`game_scarlett_master.exe`) on Windows via **VODKA v0.8.1** at `C:\Games\GTA-VI\Vodka`.
- Mod framework: **VISE** (Luau; C++20 fallback). v0.9.1 installed into `C:\Games\GTA-VI\Vodka` on 2026-12-19 (`vise-manage.py doctor` healthy). Mod scripts deployed to `Vodka\scripts\enrage_vi.luau` + `Vodka\scripts\lib\evi_*.luau`.
- Offline tests: VISE Developer SDK 0.9.1 (`vise-mod-test.exe` + `vise-luau.asi` + `scripts/lib` + `profiles/natives.1.0.2.1.json`). Script: `scripts\run-tests.ps1`.
- Static validation: VISE `scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check`.
- Packaging: `scripts\package.ps1` -> `dist\enrage-vi-poc.zip` (gitignored).

## Layout

- `SCOPE.md`, `README.md`, `PROJECT.md`, `TODO.md` — scoping, overview, repo facts, tracking.
- `docs/` — architecture, manual test checklist, voice-acting research/scope, gap analysis vs RDR2 enRAGE, test report, ADRs.
- `mod/enrage_vi.luau` — VISE entry script (runtime wiring + HUD overlay).
- `mod/lib/evi_*.luau` — 9 modules: data, rng, world, codec, persist, presenter, runtime, speech, json.
- `mod/tests/*.test.luau` — 18 test files, 36 offline tests.

## Commands

```powershell
# offline tests (36 passed, 0 failed expected)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<extracted VISE Developer SDK>"
# package
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1
# deploy into VODKA (VISE must be installed there)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1
```

## Status (2026-12-19, expanded build + depth pass + ambient voice reuse)

- Expanded build implemented: full enRAGE pillar set plus camps/raids/captures, mask/disguise, X-ray wounds, deterministic routines, native interaction prompts (interrogate/spare-recruit), in-world name tags, recruit companions, native hint box and overlay reader panels (newspaper, chronicle, hierarchy, X-ray, routine).
- Depth pass implemented: per-record needs/stress/goals (`need` interrogation question), faction agendas (`expand`/`money`/`revenge`/`hold`), funerals/processions, explicit war declarations + territory counts, encounter squads by hate tier spawned/voiced/cleaned in runtime; `docs/gap-analysis.md` tracks gaps vs RDR2 enRAGE.
- Existing ambient NPC voice reuse implemented (`evi_speech.luau`, runtime `_speak`, `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE`, F4 toggle). Local AI voice generation for conversational gaps is scoped in `docs/voice-acting.md` (not built yet).
- 36/36 offline tests pass across 18 files; static validation clean; packaged; deployed to local VODKA/VISE.
- **In-game manual verification pending** (`docs/manual-test-checklist.md`). Native prompt/name-tag/companion/spawn/damage/save-blob behaviour has not yet been observed in a running game by the agent.
- Public release / licensing matters deferred until before any public release.

## Agent notes

- Read `SCOPE.md` and `docs/architecture.md` first. Keep legal concerns out of POC scoping per project owner direction.
- Never copy code/assets from enRAGE or other mods; implement original code against VISE public APIs.
- Keep the pure core (`evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_presenter`, `evi_persist`) free of VISE/game calls so offline tests stay possible. Native/UI access belongs in `evi_runtime.luau` / `enrage_vi.luau`.
- Tests run per file with a 120k-step per-callback budget; keep each test file modest and use the compact `EVIW1` codec (not JSON) for world persistence.
