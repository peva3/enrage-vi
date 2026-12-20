<div align="center">
  <img src="mod/phone_app/grudge/icon.png" width="96" alt="GRUDGE pink-eye icon">
  <h1>enRAGE VI</h1>
  <p><strong>Nemesis-style living-world mod for GTA VI story mode.</strong><br>
  A GTA VI-native remake of the RDR2 <strong>enRAGE</strong> design.</p>
  <p>
    <img alt="Status: in-game POC" src="https://img.shields.io/badge/status-in--game%20POC-ec4899?style=flat-square">
    <img alt="GTA VI 1.0.2.1" src="https://img.shields.io/badge/GTA%20VI-1.0.2.1-5865F2?style=flat-square">
    <img alt="VISE 0.9.1" src="https://img.shields.io/badge/VISE-0.9.1-6366f1?style=flat-square">
    <img alt="phone-kit 0.3.0" src="https://img.shields.io/badge/phone--kit-0.3.0-f59e0b?style=flat-square">
    <img alt="Tests: 48 passing" src="https://img.shields.io/badge/tests-48%20passing-10b981?style=flat-square">
  </p>
  <p>
    <a href="#overview">Overview</a> &middot;
    <a href="#features">Features</a> &middot;
    <a href="#grudge-phone-app">GRUDGE app</a> &middot;
    <a href="#safety-guardrails">Safety</a> &middot;
    <a href="#install">Install</a> &middot;
    <a href="#testing">Testing</a> &middot;
    <a href="#project-layout">Project layout</a> &middot;
    <a href="#documentation">Docs</a> &middot;
    <a href="#credits">Credits</a>
  </p>
</div>

---

## Overview

**enRAGE VI** remembers the people you cross. NPCs get names, tempers, traits, routines, crews and long memories; assaults, robberies, threats, killings and kindness move their grudges up through **Resentful -> Vengeful -> Murderous** tiers. Nemeses who survive come back scarred and angrier. The dead pass their grudges to kin and friends and get a **street memorial** the next day.

The mod is built for **GTA VI story mode on build 1.0.2.1** on **VODKA + VISE**, with the **GRUDGE** in-game phone app as the primary interface and F4/F8 controls kept as fallback and debug tools. It is a private proof of concept; game files, runtime files and saves never live in this repository.

> **GTA VI-native by design:** camps become gang hideouts and operations, trains/wagons/horses are dropped, telegraphs become burner messages, funerals become street memorials, and saloons/towns become district crews and street rep. See [docs/gap-analysis.md](docs/gap-analysis.md) for the full RDR2 -> GTA VI map.

### At a glance

| | |
| :--- | :--- |
| **Game** | GTA VI Xbox Series build `1.0.2.1` (story mode) |
| **Runtime** | VISE `0.9.1` (hot-reloadable Luau), VODKA `0.8.1` |
| **Phone app** | **GRUDGE** on the real iFruit handset via phone-kit `0.3.0` + WebView2 |
| **Fallback UI** | F8 debug panel, F4 VISE Menu page, native hint box, toasts |
| **Persistence** | Per-save chunks in VISE save blobs (`EVIW2`, legacy `EVIW1` decode) |
| **Verification** | 48 offline tests across 23 files; strict Luau validator + safety validator clean |

---

## Features

- **Living world** — The city runs on a deterministic daily tick: crews grow product and cash, leaders pursue agendas, wars start, hideouts change hands, and local newspapers cover it all.
- **Grudges that escalate** — Per-NPC hate, stress, needs and goals drive ambushes, interrogation answers, truces and pay-offs. Survival leaves scars; death leaves a memory.
- **Crews, turf and hideouts** — Eight crews with four-rank hierarchies, promotions, succession, agendas, wars and turf. Every home district has a crew hideout with product, cash and guards; hit an operation once per day for loot and heat, or seize a hideout through war.
- **Street justice and memory** — Kindness lowers hate; threats and violence raise it. When someone dies, a candlelight street memorial is scheduled for the next day and covered in the local paper.
- **Recruits and allies** — Weaken a nemesis and spare them to turn them into a recruit; call them to roll with you as a companion with the same crew allies scaling as your hate tier.
- **Voice and HUD** — Reuses GTA VI's ambient NPC speech contexts for taunts, threats, thanks and greetings, alongside encounter name cards, toasts, native hints, reader panels and in-world name tags. Local voice generation for conversational gaps is scoped in [docs/voice-acting.md](docs/voice-acting.md).
- **GRUDGE phone app** — The main interface. A single iFruit home-screen tile opens a handset-rendered, single-column phone UI with large tiles and text, built for D-pad/Cross/Circle and keyboard navigation.
- **Base-game safety guardrails** — The mod pauses and cleans up during missions, cutscenes, fades and loss of player control, waits out load/settle/story-scene/random-event calm windows, clears transient actors on fast-travel jumps, ignores scripted/random-event peds, only attributes player-caused damage, deletes only its own spawned actors, fails safe on unreadable saves, and keeps a static allowlist of every game native it may call.

---

## GRUDGE phone app

The **GRUDGE** tile sits on the iFruit home screen next to the stock apps. Open it to manage your world from the phone in the player's hand. The UI is deliberately phone-first: one column, large focusable rows and big type, no multi-column dashboard grid.

| Tab | What it covers |
| :--- | :--- |
| **Pulse** | Current threat or quiet-streets status, key counts, quick switches, top nemeses and latest street news |
| **Targets** | Every living record, plus dossiers with traits, backstory, minds, scars, relations, ledger, routines, burner messages, interrogation and recruit |
| **Crews** | Local hideout with product/cash/guards and the daily hit, hideout intel, crew cards, turf, wars and roster dossiers |
| **Wire** | District newspaper with prev/next district, latest-first chronicle and street memorial vigils |
| **Allies** | Recruits, call / roll with me, dismiss companions and dossier links |
| **Lab** | Mask, voice reuse, name tags and F8 debug toggles, simulation buttons and app info |

### Controls

| Action | PS5 / Xbox controller | Keyboard |
| :--- | :--- | :--- |
| Move focus | **D-pad** | **Arrow keys** |
| Select | **Cross / A** | **Enter** |
| Back / close app | **Circle / B** | **Backspace** or **Esc** |
| Force-close a stuck screen | Hold **Circle / B** for ~1.2 s | — |

- **Mouse clicking is not forwarded** to phone apps; the stock iFruit is a focus/D-pad UI.
- The bottom-left `enRAGE VI | F8 debug panel` hint has been removed from the game HUD. Press **F8** to toggle the debug panel; it is off by default.
- Controller input on VODKA/VISE uses a local compatibility patch applied by `scripts/install-phone-kit.ps1` (`scripts/patch-phone-kit-input.ps1`), because VISE 0.9.1's `vise.input.pad_*` reports no pad for a PS5 DualSense on this setup. The patch reads the game's own control actions in both player and frontend control groups.

---

## Safety guardrails

enRAGE VI is designed to be a guest in story mode, not a second game script:

- **Composite busy gate:** during story missions (`vise.story.is_mission_active`), cutscenes, screen fades, or when the game reports no player control / player not playing, the mod logs `safety gate: paused (<reason>)`, aborts its active encounter, deletes its own spawned nemesis/allies and companions, removes its prompt, and blocks spawning/targeting actions until `safety gate: clear`.
- **Calm windows:** 3 s load grace, 2.5 s settle after every busy-gate release, and a 4 s settle plus transient-actor cleanup after a >200 m fast-travel/teleport jump (companions kept). A best-effort story-scene hold also pauses new content for up to 15 min while the nearest non-owned scripted/mission entity stays within 200 m.
- **Ambient eligibility:** mission/random-event peds (`IS_ENTITY_A_MISSION_ENTITY`), players, non-humans, vehicle peds, own companions/cast, dead peds and peds already fighting the player are never adopted as nemeses.
- **Player-caused damage only:** adoption/death relies on `HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY`; external crashes, police or script damage do not create grudges. The health-drop fallback is used only when no native signal is available (offline tests).
- **Vehicle guard:** automatic ambushes are deferred while in a vehicle; manual ambush/recruit-call actions are blocked with a message until back on foot.
- **Owned actors only:** spawned actors go through VISE `npc_director` with `mission_entity = true` and are cleaned up only through our own directors on resolution, abort, busy gate, reset, reload or unload. Native hints, ambient speech and name tags are suppressed while any safety hold is active.
- **Save fail-safe:** an existing but unreadable/corrupt `enRAGE VI` save blob puts the runtime in read-only mode (`SAVE READ-ONLY` in F8) instead of overwriting the old world; only an explicit Reset world clears it.
- **Static validator:** `scripts/validate-safety.ps1` enforces a 29-native allowlist, forbids base-game mutation patterns and mission-flow calls, keeps pure-core modules VISE/native-free, protects the save blob budget (`15` chunks + manifest, `<=3500` bytes/chunk), requires the calm-window markers/options, and limits the phone input patch to three audited `PAD::` natives. It runs automatically from `run-tests.ps1` and `package.ps1`.

Full design, limits and live test steps: [docs/safety-guardrails.md](docs/safety-guardrails.md). The research behind these guards is in [docs/rdr2-enrage-compatibility-notes.md](docs/rdr2-enrage-compatibility-notes.md). The in-game safety checklist is **S1-S9** in [docs/manual-test-checklist.md](docs/manual-test-checklist.md).

## Install

### Requirements

- **GTA VI** Xbox Series build `1.0.2.1`, story mode, running through **VODKA 0.8.1** (or another VISE-enabled runner).
- **VISE 0.9.1** installed in the runner folder (`C:\Games\GTA-VI\Vodka` on this machine).
- Windows 10/11 with the **Microsoft Edge WebView2 Runtime** (included with Windows 11).
- Internet access once for `install-phone-kit.ps1`, which downloads phone-kit `0.3.0` from its official GitHub release and checks its SHA-256.

### Steps

1. Install VISE into your runner folder if you have not already. See the [VISE repository](https://github.com/letilav0/VISE) and [docs/manual-test-checklist.md](docs/manual-test-checklist.md).
2. Install **phone-kit 0.3.0** and apply the local input patch:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-phone-kit.ps1 -Target C:\Games\GTA-VI\Vodka
   ```

   Close the game if the installer needs to replace `phone-kit.asi` or `phone-kit-host.exe`. Identical plugin/host files are skipped, so routine runtime updates are safe while the game is open.

3. Deploy enRAGE VI and the GRUDGE app:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1
   ```

4. Start **GTA VI** through VODKA, load your save, and open the phone with **D-pad Up**. Focus the **GRUDGE** tile and press **Cross / A**.

### Build a release package

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1
```

This writes `dist\enrage-vi-poc.zip` and `dist\enrage-vi-poc.zip.sha256` (both gitignored). The `.sha256` file is the source of truth for the current archive hash.

---

## Testing

```powershell
# offline VISE Mod Test Kit suite + safety validator (expect: 48 passed, 0 failed across 23 files)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<path to extracted VISE Developer SDK>"

# safety validator only (native allowlist, forbidden mutations, pure-core isolation, save budget, phone patch)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1

# static Luau validation
python <VISE-Repo>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

- **Offline tests:** 48 passed, 0 failed across 23 files (core world, encounters, depth, companions, prompts, voice, codec, phone model/runtime, safety guardrails and calm-window/save-fail-safe tests).
- **Safety validator:** 11 source files checked, 29 audited natives allowlisted, 8 pure modules isolated, save blob budget verified, phone-kit input patch limited to 3 audited PAD natives.
- **Static validation:** 11 `.luau` files checked with 0 errors and 0 warnings.
- **UI verification:** headless Edge checks at the handset's 345 x 603 CSS viewport with mock snapshots for every tab, dossier, wire mode and action click, plus phone-kit host preview frames.
- **In-game checklist:** [docs/manual-test-checklist.md](docs/manual-test-checklist.md) (smoke tests M1-M4, GRUDGE P1-P9, safety S1-S9, core loop T1-T8). Phone tile/render-target swap and keyboard navigation have been observed live; controller and remaining checks are tracked there.

Detailed evidence lives in [docs/test-report.md](docs/test-report.md).

---

## Project layout

| Path | Purpose |
| :--- | :--- |
| `mod/enrage_vi.luau` | VISE entry script: wires the runtime, overlay HUD, F8 panel and F4 menu |
| `mod/lib/evi_*.luau` | Pure domain core, runtime adapter, phone bridge, persistence, voice and JSON helpers |
| `mod/phone_app/grudge/` | GRUDGE phone-kit app (`app.json`, single-column `index.html`, original `icon.png`) |
| `mod/tests/` | 23 offline test files (48 tests) |
| `scripts/` | Installer, phone-kit input patch, safety validator, VODKA deploy, package and test runner scripts |
| `third_party/phone-kit/` | phone-kit license/notice texts (dependency, not vendored code) |
| `docs/` | Architecture, manual test checklist, safety guardrails, RDR2 enRAGE compatibility notes, phone research, gap analysis, test report, voice scoping |

---

## Documentation

- [SCOPE.md](SCOPE.md) — guiding principle, pillars, deferred list, decisions and acceptance status
- [docs/architecture.md](docs/architecture.md) — module map, data model, encounter state machine, persistence and hooks
- [docs/manual-test-checklist.md](docs/manual-test-checklist.md) — step-by-step in-game verification on VODKA + VISE
- [docs/phone-app-research.md](docs/phone-app-research.md) — phone-kit Tier B research, GRUDGE design tokens, input patch and scope
- [docs/safety-guardrails.md](docs/safety-guardrails.md) — busy gate, calm windows, story-scene hold, ambient eligibility, damage attribution, save fail-safe, owned-actor cleanup, native allowlist validator and known limits
- [docs/rdr2-enrage-compatibility-notes.md](docs/rdr2-enrage-compatibility-notes.md) — what RDR2 enRAGE actually did for base-game safety, live-play edge cases, and what enRAGE VI adopted vs left open
- [docs/gap-analysis.md](docs/gap-analysis.md) — RDR2 -> GTA VI adaptation map and remaining GTA-native gaps
- [docs/voice-acting.md](docs/voice-acting.md) — ambient speech reuse and scoped local voice generation
- [docs/test-report.md](docs/test-report.md) — offline tests, validator, host preview and UI verification evidence
- [TODO.md](TODO.md) — completed work and next slices
- [PROJECT.md](PROJECT.md) — repository facts and agent notes

---

## Troubleshooting

| Symptom | What to check |
| :--- | :--- |
| GRUDGE tile is missing | Is phone-kit installed? Check `Vodka\vise.log` for `[evi] phone bridge: attached`, `[phone-kit] 0.3.0 loaded` and `app grudge on the home screen`; check `Vodka\phone_kit_host.log` if frames fail |
| Phone app opens but controller does nothing | Check `Vodka\vise.log` for `[phone-kit] input mode: ...` and `[phone-kit] input ...` lines while pressing D-pad/Cross/Circle; re-run `install-phone-kit.ps1` so the v3 input patch is applied; keyboard arrows + Enter + Backspace work through phone-kit's keyboard bridge |
| Phone screen feels stuck | Hold **Circle / B** for ~1.2 s to force-close, or use keyboard **Esc/Backspace**; putting the phone away also closes the app |
| Bottom-left `enRAGE VI | F8 debug panel` text is gone | Intentional. Press **F8** to toggle the debug panel; **F4** opens the VISE fallback menu |
| Save or runtime issue | Close the game before replacing plugin binaries; keep backups in the gitignored `save-backups` folder outside the repo |

Logs: `Vodka\vise.log` (mod, phone-kit, Kerosene and save lines) and `Vodka\phone_kit_host.log` (WebView2 host).

---

## Credits

- **phone-kit** by [dazacode](https://github.com/dazacode/phone-kit) (MIT OR Apache-2.0) — iFruit home tiles, handset render-target swap, WebView2 host and page SDK. Its `NOTICE.md` credits the render-target approach worked out by vise-trailer and Palmshift; phone-kit's implementation is its own.
- **VISE** by [letilav0](https://github.com/letilav0/VISE) (MIT) — Luau runtime, native catalog, phone and save-blob APIs, UI hooks and offline Mod Test Kit.
- **VODKA** — GTA VI runner used on this machine.
- Third-party license and notice texts are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `third_party/phone-kit/`.

This is a private, offline, single-player proof of concept. It is not affiliated with or endorsed by Rockstar Games or Take-Two Interactive. Grand Theft Auto, GTA and iFruit are trademarks of their respective owners. This repository contains mod source, tests, scripts and docs only; no game files or runtime files are committed here.
