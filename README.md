# enRAGE VI (working title)

> A Nemesis-style living-world mod for GTA VI story mode — a GTA VI remake of the RDR2 **enRAGE** design. Private proof of concept.
> Status: **Depth pass + GTA VI-native adaptation + ambient NPC voice reuse + GRUDGE in-game phone app (phone-kit Tier B) complete, 40/40 offline tests passing, deployed to VODKA/VISE for in-game manual testing.**

## What it is

NPCs the player crosses become remembered individuals: generated name, one of seven tempers, traits, quirks, a trade, faith, family and a dated backstory. Player deeds (assault, robbery, vehicle theft, threats, killings, kindness) move per-NPC grudges through **Resentful -> Vengeful -> Murderous** tiers. Nemeses who survive return scarred and angrier; the dead pass their grudges to kin and friends and are honored by a **street memorial** the next day. Eight crews run full four-rank hierarchies with promotions, succession, **product/cash** economies, agendas, turf and crew wars. Interrogation, **burner messages**, recruits, **gang hideouts and operations**, a daily world tick, a chronicle and per-district local news round out the feature set. Everything runs on deterministic local rules and authored content.

> **GTA VI-native, not RDR2 copy-paste:** the RDR2 enRAGE mod is the behavioral blueprint. Camps become gang hideouts and operations; trains, wagons and horses are dropped; telegraphs become burner messages; funerals become street memorials; saloons/towns become district hotspots and street rep. See [docs/gap-analysis.md](docs/gap-analysis.md) §1 for the full RDR2 -> GTA VI adaptation map.

## Feature summary (expanded build)

- **Identity + grudges + social propagation + crews/hierarchy/wars + interrogation + burner messages + recruits + encounters + local news/chronicle + daily simulation** in a pure Luau core (`mod/lib/evi_world.luau`).
- **Gang hideouts & operations**: one crew hideout per home district with product, cash, guards and hit/seizure state. A hit operation takes product and cash from the hideout and crew once per day, angers the crew leader and makes the local news; crew war skirmishes can seize a hideout for the attacking crew (turf = owned hideouts). No camps, wagons or trains.
- **Disguise, trauma log and routines**: world mask flag hides deeds unless a witness saw your face; Assault/Killing adds deterministic wounds (part, kind, severity) shown on name cards and in the trauma/X-ray panel; every record has deterministic morning/afternoon/night district routines surfaced by Locate.
- **Minds, agendas, street memorials, crew wars and squads**: per-record `need`/`stress`/`goal` (stress moves with deeds, `need` interrogation question, name-card line); crew agendas (`expand`/`money`/`revenge`/`hold`) shape product/cash growth, strike chance and hideout seizure chance; a street memorial (candlelight vigil) is scheduled for the next day after every death; explicit crew war declarations + turf counts; ambush squads scale with hate (Vengeful +1 crew ally, Murderous +2) and are spawned, voiced and cleaned up by the runtime.
- **GRUDGE in-game phone app (primary interface, Tier B)**: a single iFruit home-screen tile opens a real handset-rendered app built on **phone-kit 0.3.0** (WebView2 HTML/CSS/JS on the phone's render target, D-pad/A/B input, put-away/close integration). Tabs: **PULSE** (encounter/status, top nemeses, switches), **TARGETS** (dossiers, burner messages, interrogation, recruit), **CREWS** (8 crews, rosters, local hideout + hit), **WIRE** (local newspaper by district, chronicle, street memorial vigils), **ALLIES** (call/dismiss recruits), **LAB** (toggles + simulation/debug). Luau bridge `evi_phone.luau` queues phone-kit calls and answers them inside the script tick. Research and style tokens in [docs/phone-app-research.md](docs/phone-app-research.md).
- **Runtime for GTA VI 1.0.2.1 on VODKA + VISE**: tracks nearest ped, adopts ambient peds on damage, applies Assault/Killing deeds, spawns ambush nemeses with VISE `npc_director` and orders `TASK_COMBAT_PED`, resolves killed/survived/escaped/player-died/aborted outcomes, gates encounters during story missions, detects day rollover from the game clock and persists the world per story save using chunked VISE save blobs (`EVIW2` schema 2 codec, <= 15 chunks + manifest; legacy `EVIW1` decode) with `vise.storage` fallback.
- **Native interaction prompts (`prompt_helpers`)**: on the active nemesis, `INTERROGATE <NAME>` cycles leader/stash/plans/grudge/need questions; when the nemesis is weakened the prompt becomes `SPARE & RECRUIT <NAME>` and turns the fight into a recruit.
- **In-world name tags (`debug_draw`)**: floating `Name - Tier` labels over the active nemesis and tracked adopted records, toggleable from the menu.
- **Recruit companions ("roll with you")**: recruited nemeses can be called as followers via `npc_director` and joined to the player's ped group (`GET_PED_GROUP_INDEX` / `SET_PED_AS_GROUP_MEMBER` / config flag 222 / shared relationship group); companion-down detection, dismiss and cleanup.
- **Existing NPC voice reuse (`evi_speech.luau`)**: plays GTA VI's own ambient voice contexts on the interacting ped through `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` with the documented 0x48-byte request buffer — `taunt` for ambushes/interrogation/threats/survival, `insult` for assault victims, `thanks` for spare/recruit/kindness/peace, `greet_friendly` for companions; the game draws its own subtitle and our hint/overlay text still covers the line when a voice has no matching context. Toggle in the F4 menu. Local voice generation for conversational gaps is scoped in [docs/voice-acting.md](docs/voice-acting.md).
- **HUD, hints and reader panels**: name card on encounter, overlay toasts, game hint box via `game_ui.hint`, F8 debug panel (records, top nemeses, mask, speech, recruits, companions, hideouts found, prompt state, latest chronicle), and an overlay reader panel for the local news, chronicle, full crew hierarchy, trauma/X-ray and routines.
- **F4 VISE Menu -> Extensions & Custom Menus -> enRAGE VI**: 23 actions covering deed simulation, ambush, day tick, interrogate, messages, recruit, call/dismiss companions, gang hideout hit, mask toggle, voice reuse toggle, trauma/X-ray, locate, hierarchy/news/chronicle panels, name tags, debug and reset.

## Repository layout

```
enrage-vi/
  README.md  SCOPE.md  PROJECT.md  TODO.md  THIRD_PARTY_NOTICES.md
  docs/
    architecture.md            implemented architecture and data model
    manual-test-checklist.md   in-game VODKA/VISE test steps
    voice-acting.md            existing NPC voice reuse findings + local voice generation scope
    gap-analysis.md            RDR2 -> GTA VI adaptation map, subsystem status and GTA-native remaining gaps
    phone-app-research.md      in-game iFruit phone app feasibility, integration options, feature/UI plan and style tokens
    test-report.md             offline test + validation evidence
    adr/                       ADR-0001 stack, ADR-0002 record-first identity
  mod/
    enrage_vi.luau             VISE entry script (wires runtime + HUD)
    lib/
      evi_data.luau            authored content and tuning
      evi_rng.luau             deterministic Park-Miller RNG
      evi_world.luau           pure domain core
      evi_codec.luau           compact world codec (EVIW2, legacy EVIW1 decode)
      evi_persist.luau         chunked per-save persistence
      evi_presenter.luau       cards, toasts, newspapers, chronicle, debug text
      evi_runtime.luau         VISE/VODKA/GTA VI adapter and hooks
      evi_phone.luau           phone-kit GRUDGE snapshots, actions, call queue/poll bridge
      evi_speech.luau          ambient speech contexts + 0x48-byte request builder
      evi_json.luau            small JSON helper (tests/tools)
    phone_app/grudge/          GRUDGE phone-kit app (app.json, index.html, original icon.png)
    tests/                     21 test files, 40 tests (VISE Mod Test Kit)
  scripts/
    run-tests.ps1              run offline tests with the VISE Developer SDK
    package.ps1                stage + zip dist/enrage-vi-poc.zip
    install-phone-kit.ps1      download/verify/install phone-kit 0.3.0 into VODKA/VISE
    install-to-vodka.ps1       copy mod scripts + GRUDGE app into a VISE-enabled VODKA folder
  third_party/phone-kit/       phone-kit license/notice texts (dependency, not vendored code)
```

## Already deployed on this machine (2026-12-19)

- VISE v0.9.1 installed into `C:\Games\GTA-VI\Vodka` (runner bundle, verified `HEALTHY` by `vise-manage.py doctor`).
- **phone-kit 0.3.0** installed into `C:\Games\GTA-VI\Vodka` (`plugins\phone-kit.asi`, `plugins\PhoneKit\phone-kit-host.exe`, `scripts\phone_kit_runtime.luau`, `scripts\phone_kit\sdk\*`); WebView2 Runtime 158+ is present.
- enRAGE VI scripts copied to `C:\Games\GTA-VI\Vodka\scripts\enrage_vi.luau` and `...\scripts\lib\evi_*.luau`, and the GRUDGE app to `...\scripts\phone_kit\apps\grudge\`.
- Launch VODKA / GTA VI story mode, open the phone with **D-pad Up**, pick **GRUDGE**, or use F8/F4 fallbacks, then follow [docs/manual-test-checklist.md](docs/manual-test-checklist.md).

## Run offline tests

```powershell
# from the repo root; point at the extracted VISE-Developer-SDK-0.9.1-windows-x64 folder
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<path to VISE-Developer-SDK>"
# or directly:
& "<sdk>\bin\vise-mod-test.exe" mod --lib "<sdk>\scripts\lib" --natives "<sdk>\profiles\natives.1.0.2.1.json" --plugin "<sdk>\bin\vise-luau.asi"
```

Result: **40 passed, 0 failed (21 files)**. Static validation: `0 errors, 0 warnings`. Details in [docs/test-report.md](docs/test-report.md) and GTA VI-native gap status in [docs/gap-analysis.md](docs/gap-analysis.md).

## Package / install

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1          # dist\enrage-vi-poc.zip + sha256
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-phone-kit.ps1 -Target C:\Games\GTA-VI\Vodka # once: phone-kit dependency
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1 # deploy mod scripts + GRUDGE app into C:\Games\GTA-VI\Vodka
```

phone-kit is a third-party dependency (MIT OR Apache-2.0, dazacode/phone-kit 0.3.0); see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `third_party/phone-kit/`.

## Documents

- [SCOPE.md](SCOPE.md) — guiding principle (remake enRAGE for GTA VI), implemented pillars, deferred list, decisions, acceptance status
- [docs/architecture.md](docs/architecture.md) — module map, domain model, encounter state machine, persistence, runtime hooks
- [docs/manual-test-checklist.md](docs/manual-test-checklist.md) — step-by-step in-game verification on VODKA + VISE
- [docs/voice-acting.md](docs/voice-acting.md) — what NPC voice acting exists, how enRAGE VI reuses it, gaps and the scoped local voice-generation pipeline
- [docs/gap-analysis.md](docs/gap-analysis.md) - RDR2 enRAGE -> GTA VI adaptation map, current gap by subsystem, what was closed in the depth pass, and GTA VI-native work that can still be done now
- [docs/phone-app-research.md](docs/phone-app-research.md) - how the GRUDGE in-game iFruit phone app works (phone-kit Tier B + Luau bridge), community research, feature map, style tokens and current scope
- [docs/test-report.md](docs/test-report.md) — offline test and static validation evidence
- [TODO.md](TODO.md) — completed POC work and next slices
- [PROJECT.md](PROJECT.md) — repository facts for agents

## Repository boundary

This repository contains mod source, tests, tooling and docs only. Game files, the VODKA runtime (`Vodka/` in the parent directory), Anchor instruction files and the project `research/` folder live outside this repository and are never committed here.
