# enRAGE VI (working title)

> A Nemesis-style living-world mod for GTA VI story mode — a GTA VI remake of the RDR2 **enRAGE** design. Private proof of concept.
> Status: **Depth pass + ambient NPC voice reuse complete, 36/36 offline tests passing, deployed to VODKA/VISE for in-game manual testing.**

## What it is

NPCs the player crosses become remembered individuals: generated name, one of seven tempers, traits, quirks, a trade, faith, family and a dated backstory. Player deeds (assault, robbery, threats, killings, kindness) move per-NPC grudges through **Resentful -> Vengeful -> Murderous** tiers. Nemeses who survive return scarred and angrier; the dead pass their grudges to kin and friends. Eight factions run full four-rank hierarchies with promotions, succession, supplies, treasuries and wars. Interrogation, telegrams, recruits, a daily world tick, a chronicle and per-district newspapers round out the enRAGE feature set. Everything runs on deterministic local rules and authored content.

## Feature summary (expanded build)

- **Identity + grudges + social propagation + factions/hierarchy/wars + interrogation + telegraphs + recruits + encounters + newspapers/chronicle + daily simulation** in a pure Luau core (`mod/lib/evi_world.luau`).
- **Camps / holdings**: one faction camp per home district with supplies, treasury, defenders and raid/capture state. Raids loot the camp and faction once per day, anger the faction leader and make the papers; war skirmishes can seize a camp for the attacking faction.
- **Disguise, X-ray and routines**: world mask flag hides deeds unless a witness saw your face; Assault/Killing adds deterministic wounds (part, kind, severity) shown on name cards and in the X-ray panel; every record has deterministic morning/afternoon/night routines surfaced by Locate.
- **Minds, agendas, funerals, wars and squads**: per-record `need`/`stress`/`goal` (stress moves with deeds, `need` interrogation question, name-card line); faction agendas (`expand`/`money`/`revenge`/`hold`) shape economy, strike chance and capture chance; funerals/processions scheduled for the next day after every death; explicit war declarations + territory counts; ambush squads scale with hate (Vengeful +1 ally, Murderous +2) and are spawned, voiced and cleaned up by the runtime.
- **Runtime for GTA VI 1.0.2.1 on VODKA + VISE**: tracks nearest ped, adopts ambient peds on damage, applies Assault/Killing deeds, spawns ambush nemeses with VISE `npc_director` and orders `TASK_COMBAT_PED`, resolves killed/survived/escaped/player-died/aborted outcomes, gates encounters during story missions, detects day rollover from the game clock and persists the world per story save using chunked VISE save blobs (`EVIW1` codec, <= 15 chunks + manifest) with `vise.storage` fallback.
- **Native interaction prompts (`prompt_helpers`)**: on the active nemesis, `INTERROGATE <NAME>` cycles leader/supplies/plans/grudge questions; when the nemesis is weakened the prompt becomes `SPARE & RECRUIT <NAME>` and turns the fight into a recruit.
- **In-world name tags (`debug_draw`)**: floating `Name - Tier` labels over the active nemesis and tracked adopted records, toggleable from the menu.
- **Recruit companions**: recruited nemeses can be called as followers via `npc_director` and joined to the player's ped group (`GET_PED_GROUP_INDEX` / `SET_PED_AS_GROUP_MEMBER` / config flag 222 / shared relationship group); companion-down detection, dismiss and cleanup.
- **Existing NPC voice reuse (`evi_speech.luau`)**: plays GTA VI's own ambient voice contexts on the interacting ped through `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` with the documented 0x48-byte request buffer — `taunt` for ambushes/interrogation/threats/survival, `insult` for assault victims, `thanks` for spare/recruit/kindness/peace, `greet_friendly` for companions; the game draws its own subtitle and our hint/overlay text still covers the line when a voice has no matching context. Toggle in the F4 menu. Local voice generation for conversational gaps is scoped in [docs/voice-acting.md](docs/voice-acting.md).
- **HUD, hints and reader panels**: name card on encounter, overlays toasts, game hint box via `game_ui.hint`, F8 debug panel (records, top nemeses, mask, speech, recruits, companions, camps, prompt state, latest chronicle), and an overlay reader panel for the local newspaper, chronicle, full faction hierarchy, X-ray and routines.
- **F4 VISE Menu -> Extensions & Custom Menus -> enRAGE VI**: 23 actions covering deed simulation, ambush, day tick, interrogate, telegraphs, recruit, call/dismiss companions, camp raid, mask toggle, voice reuse toggle, X-ray, locate, hierarchy/newspaper/chronicle panels, name tags, debug and reset.

## Repository layout

```
enrage-vi/
  README.md  SCOPE.md  PROJECT.md  TODO.md
  docs/
    architecture.md            implemented architecture and data model
    manual-test-checklist.md   in-game VODKA/VISE test steps
    voice-acting.md            existing NPC voice reuse findings + local voice generation scope
    gap-analysis.md            subsystem-by-subsystem comparison vs RDR2 enRAGE and remaining gaps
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
      evi_speech.luau          ambient speech contexts + 0x48-byte request builder
      evi_json.luau            small JSON helper (tests/tools)
    tests/                     18 test files, 36 tests (VISE Mod Test Kit)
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

Result: **36 passed, 0 failed (18 files)**. Static validation: `0 errors, 0 warnings`. Details in [docs/test-report.md](docs/test-report.md) and gap status in [docs/gap-analysis.md](docs/gap-analysis.md).

## Package / install

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1          # dist\enrage-vi-poc.zip + sha256
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1 # deploy into C:\Games\GTA-VI\Vodka
```

## Documents

- [SCOPE.md](SCOPE.md) — guiding principle (remake enRAGE for GTA VI), implemented pillars, deferred list, decisions, acceptance status
- [docs/architecture.md](docs/architecture.md) — module map, domain model, encounter state machine, persistence, runtime hooks
- [docs/manual-test-checklist.md](docs/manual-test-checklist.md) — step-by-step in-game verification on VODKA + VISE
- [docs/voice-acting.md](docs/voice-acting.md) — what NPC voice acting exists, how enRAGE VI reuses it, gaps and the scoped local voice-generation pipeline
- [docs/gap-analysis.md](docs/gap-analysis.md) — current gap against full RDR2 enRAGE by subsystem, what was closed in the depth pass, and what can still be worked now
- [docs/test-report.md](docs/test-report.md) — offline test and static validation evidence
- [TODO.md](TODO.md) — completed POC work and next slices
- [PROJECT.md](PROJECT.md) — repository facts for agents

## Repository boundary

This repository contains mod source, tests, tooling and docs only. Game files, the VODKA runtime (`Vodka/` in the parent directory), Anchor instruction files and the project `research/` folder live outside this repository and are never committed here.
