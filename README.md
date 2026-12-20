# enRAGE VI (working title)

> A Nemesis-style living-world mod for GTA VI story mode — a GTA VI remake of the RDR2 **enRAGE** design. Private proof of concept.
> Status: **POC implemented, 22/22 offline tests passing, deployed to VODKA/VISE for in-game manual testing.**

## What it is

NPCs the player crosses become remembered individuals: generated name, one of seven tempers, traits, quirks, a trade, faith, family and a dated backstory. Player deeds (assault, robbery, threats, killings, kindness) move per-NPC grudges through **Resentful -> Vengeful -> Murderous** tiers. Nemeses who survive return scarred and angrier; the dead pass their grudges to kin and friends. Eight factions run full four-rank hierarchies with promotions, succession, supplies, treasuries and wars. Interrogation, telegrams, recruits, a daily world tick, a chronicle and per-district newspapers round out the enRAGE feature set. Everything runs on deterministic local rules and authored content.

## POC feature summary

- **Identity + grudges + social propagation + factions/hierarchy/wars + interrogation + telegraphs + recruits + encounters + newspapers/chronicle + daily simulation** in a pure Luau core (`mod/lib/evi_world.luau`).
- **Runtime for GTA VI 1.0.2.1 on VODKA + VISE**: tracks nearest ped, adopts ambient peds on damage, applies Assault/Killing deeds, spawns ambush nemeses with VISE `npc_director` and orders `TASK_COMBAT_PED`, resolves killed/survived/escaped/player-died/aborted outcomes, gates encounters during story missions, detects day rollover from the game clock, and persists the world per story save using chunked VISE save blobs (`EVIW1` codec, <= 15 chunks + manifest) with `vise.storage` fallback.
- **HUD + debug**: name card on encounter, toast notifications, **F8** debug panel (records, top nemeses, chronicle, active encounter), and a **F4 VISE Menu -> Extensions & Custom Menus -> enRAGE VI** page with actions to simulate deeds, trigger ambush, advance day, interrogate, telegraph, recruit, print chronicle/newspaper/factions, toggle debug, reset world.

## Repository layout

```
enrage-vi/
  README.md  SCOPE.md  PROJECT.md  TODO.md
  docs/
    architecture.md            implemented architecture and data model
    manual-test-checklist.md   in-game VODKA/VISE test steps
    test-report.md             offline test + validation evidence
    adr/                       ADR-0001 stack, ADR-0002 record-first identity
  mod/
    enrage_vi.luau             VISE entry script (wires runtime + HUD)
    lib/
      evi_data.luau            authored content and tuning
      evi_rng.luau             deterministic Park-Miller RNG
      evi_world.luau           pure domain core
      evi_codec.luau           compact world codec (EVIW1)
      evi_persist.luau         chunked per-save persistence
      evi_presenter.luau       cards, toasts, newspapers, chronicle, debug text
      evi_runtime.luau         VISE/VODKA/GTA VI adapter and hooks
      evi_json.luau            small JSON helper (tests/tools)
    tests/                     9 test files, 22 tests (VISE Mod Test Kit)
  scripts/
    run-tests.ps1              run offline tests with the VISE Developer SDK
    package.ps1                stage + zip dist/enrage-vi-poc.zip
    install-to-vodka.ps1       copy scripts into a VISE-enabled VODKA folder
```

## Already deployed on this machine (2026-12-19)

- VISE v0.9.1 installed into `C:\Games\GTA-VI\Vodka` (runner bundle, verified `HEALTHY` by `vise-manage.py doctor`).
- enRAGE VI scripts copied to `C:\Games\GTA-VI\Vodka\scripts\enrage_vi.luau` and `...\scripts\lib\evi_*.luau`; `vise-manage.py scripts list` shows `[ENABLED] enrage_vi.luau`.
- Launch VODKA / GTA VI story mode, then follow [docs/manual-test-checklist.md](docs/manual-test-checklist.md).

## Run offline tests

```powershell
# from the repo root; point at the extracted VISE-Developer-SDK-0.9.1-windows-x64 folder
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<path to VISE-Developer-SDK>"
# or directly:
& "<sdk>\bin\vise-mod-test.exe" mod --lib "<sdk>\scripts\lib" --natives "<sdk>\profiles\natives.1.0.2.1.json" --plugin "<sdk>\bin\vise-luau.asi"
```

Result: **22 passed, 0 failed (9 files)**. Static validation: `0 errors, 0 warnings`. Details in [docs/test-report.md](docs/test-report.md).

## Package / install

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1          # dist\enrage-vi-poc.zip + sha256
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1 # deploy into C:\Games\GTA-VI\Vodka
```

## Documents

- [SCOPE.md](SCOPE.md) — guiding principle (remake enRAGE for GTA VI), implemented pillars, deferred list, decisions, acceptance status
- [docs/architecture.md](docs/architecture.md) — module map, domain model, encounter state machine, persistence, runtime hooks
- [docs/manual-test-checklist.md](docs/manual-test-checklist.md) — step-by-step in-game verification on VODKA + VISE
- [docs/test-report.md](docs/test-report.md) — offline test and static validation evidence
- [TODO.md](TODO.md) — completed POC work and next slices
- [PROJECT.md](PROJECT.md) — repository facts for agents

## Repository boundary

This repository contains mod source, tests, tooling and docs only. Game files, the VODKA runtime (`Vodka/` in the parent directory), Anchor instruction files and the project `research/` folder live outside this repository and are never committed here.
