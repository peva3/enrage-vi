<div align="center">
  <img src="mod/phone_app/grudge/icon.png" width="96" alt="GRUDGE pink-eye icon">
  <h1>enRAGE VI</h1>
  <p><strong>GTA VI Nemesis system &amp; living-world mod for Story Mode.</strong><br>
  A GTA VI-native remake of the RDR2 <strong>enRAGE</strong> design — crews, grudges, gang hideouts and the GRUDGE iFruit phone app.</p>
  <p>
    <a href="https://github.com/peva3/enrage-vi/releases/tag/v0.1.0-alpha.6"><img alt="Status: Alpha / WIP, open for testing" src="https://img.shields.io/badge/status-alpha%20%2F%20WIP%20-%20open%20for%20testing-ec4899?style=flat-square"></a>
    <a href="https://github.com/peva3/enrage-vi/releases"><img alt="Release: v0.1.0-alpha.6" src="https://img.shields.io/badge/release-v0.1.0--alpha.6-f59e0b?style=flat-square"></a>
    <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-3da639?style=flat-square"></a>
    <img alt="GTA VI 1.0.2.1" src="https://img.shields.io/badge/GTA%20VI-1.0.2.1-5865F2?style=flat-square">
    <img alt="VISE 0.9.1" src="https://img.shields.io/badge/VISE-0.9.1-6366f1?style=flat-square">
    <img alt="phone-kit 0.3.0" src="https://img.shields.io/badge/phone--kit-0.3.0-f59e0b?style=flat-square">
    <img alt="Tests: 88 passing" src="https://img.shields.io/badge/tests-88%20passing-10b981?style=flat-square">
  </p>
  <p>
    <a href="#overview">Overview</a> &middot;
    <a href="#features">Features</a> &middot;
    <a href="#grudge-phone-app">GRUDGE app</a> &middot;
    <a href="#safety-guardrails">Safety</a> &middot;
    <a href="#install">Install</a> &middot;
    <a href="#faq">FAQ</a> &middot;
    <a href="#testing">Testing</a> &middot;
    <a href="#contributing">Contributing</a> &middot;
    <a href="#documentation">Docs</a>
  </p>
</div>

---

> **Alpha / work in progress — loads in game and open for testing.**
> enRAGE VI is an early public alpha for **GTA VI Story Mode on the Xbox Series 1.0.2.1 build** running on Windows through **VODKA** (or a VISE-enabled **larp-family** runner) with **VISE 0.9.1** and **phone-kit 0.3.0**. The mod loads in game and the **GRUDGE** phone app renders on the iFruit handset; keyboard navigation has been verified live, while PS5 controller navigation and the full manual checklist (P1–P9, S1–S9) are still being verified. Test on a **backed-up save** and report what you find.

## Overview

**enRAGE VI** remembers the people you cross in GTA VI Story Mode. NPCs get names, tempers, traits, routines, crews and long memories; assaults, robberies, threats, killings and kindness move their grudges through **Resentful → Vengeful → Murderous** tiers. Nemeses who survive come back scarred and angrier. The dead pass grudges to kin and friends and get a **street memorial** the next day.

The mod is built for **GTA VI story mode on build 1.0.2.1** on **VODKA / larp-family runners + VISE**, with the **GRUDGE** in-game iFruit phone app as the primary interface and F4/F8 controls kept as fallback and debug tools. It is an original, source-only open-source mod: game files, runtime binaries and saves never live in this repository.

> **GTA VI-native by design:** RDR2 camps become gang hideouts and operations, trains/wagons/horses are dropped, telegraphs become burner messages, funerals become street memorials, and saloons/frontier towns become district crews and street rep. See [docs/gap-analysis.md](docs/gap-analysis.md) for the full RDR2 → GTA VI map and [docs/rdr2-enrage-compatibility-notes.md](docs/rdr2-enrage-compatibility-notes.md) for what the RDR2 mod did for base-game safety.

### At a glance

| | |
| :--- | :--- |
| **Status** | **Alpha / WIP — loads in game, open for testing** (`v0.1.0-alpha.6`) |
| **Game** | GTA VI Xbox Series build `1.0.2.1` (Story Mode only, offline) |
| **Runner / layer** | [VODKA](https://github.com/skuza-oss/vodka) `0.8.1` on Windows (tested); VISE-enabled larp-family runners supported where VISE runs |
| **Runtime / framework** | [VISE](https://github.com/letilav0/VISE) `0.9.1` (hot-reloadable Luau) |
| **Phone app** | **GRUDGE** on the real iFruit handset via [phone-kit](https://github.com/dazacode/phone-kit) `0.3.0` + WebView2 |
| **Fallback UI** | F8 debug panel, F4 VISE Menu page, native prompts, toasts, reader panels |
| **Persistence** | Per-save chunks in VISE save blobs (`EVIW2`, legacy `EVIW1` decode) with read-only fail-safe |
| **License** | [MIT](LICENSE) (third-party notices in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)) |
| **Verification** | 88 offline tests across 33 files; strict Luau validator + 30-native safety validator clean. Live in-game checks for the alpha.5 ambient scan/nameplates/greet-antagonize flow and the alpha.6 encounter flow/standoff/wanted-hold changes (manual checks F1-F8, EN1-EN6, W1-W2) are pending user testing |

---

## Features

- **Every stranger is a person** — Nearby street peds get generated names, tempers and trades with floating nameplates, a first-meeting card and a lightweight persistent people registry (separate from the 16-nemesis cap). Up to 20 people you have dealt with are remembered; untouched strangers fade after 4 days.
- **Greet or antagonize** — The nearest named ped gets a native `GREET <NAME>` prompt (+standing, `greet` voice); **F9** antagonizes (-standing, `insult`/`taunt` voice). Push a known face to hostile and they square up, talk back, back off, demand payoff or promise backup — and become a full nemesis record with the same identity.
- **Encounter Flow 2.0 (standoff beats)** — Nemeses open with a standoff: temper-driven demand, nerve/morale score (temper, hate, rank, squad vs companions, fists-only), location flavor (street/alley/parking lot/diner/waterfront/motel), `TALK DOWN` prompt, **F9** provoke/shake-down, timer expiry nerve checks, fists-only rolls and rank-scaled aftermath loot stripped from the crew's cash/product. Outcomes: `killed`, `survived`, `escaped`, `player_died`, `aborted`, `talked_down`, `backed_down`, `surrendered`.
- **Tuning & safety toggles** — Settings live in `vise.storage` (`enrage_vi_settings`) with clamped validation: auto ambush, standoff seconds, timeout, fists-only chance, talk-down, scan/nameplates/greet switches, greet cooldown, **calm while wanted** (verified `PLAYER::GET_PLAYER_WANTED_LEVEL`), interior-hold hook and companion limit. Toggle Auto ambush / Calm while wanted / Fists-only from F4 or GRUDGE LAB.
- **Witnesses and signals** — Assaults, killings and public antagonizing alert up to 4 nearby named witnesses who lose standing and pass hate to linked crew records. First meetings, greetings, responses, promotions, routine sightings, hideout proximity and daily news all feed a signal log, toasts and the GRUDGE PULSE tab.
- **Living world** — The city runs on a deterministic daily tick: crews grow product and cash, leaders pursue agendas, wars start, hideouts change hands, and local newspapers cover it all. Walking near a district's hideout anchor reveals it; local hideout hits require being there.
- **Crews, turf and hideouts** — Eight crews with four-rank hierarchies, promotions, succession, agendas, wars and turf. Every home district has a crew hideout with product, cash and guards; hit an operation once per day for loot and heat, or seize a hideout through war.
- **Street justice and memory** — Kindness lowers hate; threats and violence raise it. When someone dies, a candlelight street memorial is scheduled for the next day and covered in the local paper.
- **Recruits and allies** — Weaken a nemesis and spare them to turn them into a recruit; call them to roll with you as a companion with crew allies scaling by your hate tier.
- **Voice and HUD** — Reuses GTA VI's ambient NPC speech contexts for taunts, threats, thanks and greetings, alongside encounter name cards, toasts, native hints, reader panels and in-world name tags. Local voice generation for conversational gaps is scoped in [docs/voice-acting.md](docs/voice-acting.md).
- **GRUDGE phone app** — The main interface. A single iFruit home-screen tile opens a handset-rendered, single-column phone UI with large tiles and text, built for D-pad/Cross/Circle and keyboard navigation.
- **Base-game safety guardrails** — The mod pauses and cleans up during missions, cutscenes, fades and player death/not-playing states, waits out load/settle/story-scene/random-event calm windows, clears transient actors on fast-travel jumps, ignores scripted/random-event peds, only attributes player-caused damage, deletes only its own spawned actors, fails safe on unreadable saves, and keeps a static allowlist of every game native it may call.

---

## GRUDGE phone app

The **GRUDGE** tile sits on the iFruit home screen next to the stock apps. Open it to manage your world from the phone in the player's hand. The UI is deliberately phone-first: one column, large focusable rows and big type, no multi-column dashboard grid.

| Tab | What it covers |
| :--- | :--- |
| **Pulse** | Current threat, standoff or quiet-streets status (standoff card shows demand, nerve, variant, fists-only with Talk down / Provoke buttons), key counts (including People known, Nearby faces, loot, standoffs), recent signals, known faces, quick switches, top nemeses and latest street news |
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
| Greet nearest named ped (within 4.5 m) | Native world prompt | Native world prompt |
| Antagonize nearest named ped (within ~7 m) | — | **F9** |
| Talk down a standoff / provoke | Native `TALK DOWN` prompt, or GRUDGE PULSE buttons | Native prompt / **F9** |

- **Mouse clicking is not forwarded** to phone apps; the stock iFruit is a focus/D-pad UI.
- The bottom-left `enRAGE VI | F8 debug panel` hint has been removed from the game HUD. Press **F8** to toggle the debug panel; it is off by default.
- Controller input on VODKA/VISE uses a compatibility patch applied by `scripts/install-phone-kit.ps1` (`scripts/patch-phone-kit-input.ps1`), because VISE 0.9.1's `vise.input.pad_*` reports no pad for a PS5 DualSense on this setup. The patch reads the game's own control actions in both player and frontend control groups.

---

## Safety guardrails

enRAGE VI is designed to be a guest in story mode, not a second game script:

- **Composite busy gate:** during story missions (`vise.story.is_mission_active`), cutscenes, screen fades, player death or player not playing, the mod logs `safety gate: paused (<reason>)`, aborts its active encounter, deletes its own spawned nemesis/allies and companions, removes its prompt, and blocks spawning/targeting actions until `safety gate: clear`.
- **Calm windows:** 3 s load grace, 2.5 s settle after every busy-gate release, and a 4 s settle plus transient-actor cleanup after a >200 m fast-travel/teleport jump (companions kept). A best-effort story-scene hold also pauses new content for up to 15 min while the nearest non-owned scripted/mission entity stays within 200 m. As of alpha.6 a **calm-while-wanted** hold pauses new encounters/prompts/actions while you have a wanted level (toggleable; logs `calm hold (wanted N)` / `calm clear (wanted)` then settles) and an optional **interior hold** follows the injectable `in_interior` hook.
- **Ambient eligibility:** mission/random-event peds (`IS_ENTITY_A_MISSION_ENTITY`), players, non-humans, vehicle peds, own companions/cast, dead peds and peds already fighting the player are never adopted as nemeses.
- **Player-caused damage only:** adoption/death relies on `HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY`; external crashes, police or script damage do not create grudges. The health-drop fallback is used only when no native signal is available (offline tests).
- **Vehicle guard:** automatic ambushes are deferred while in a vehicle; manual ambush/recruit-call actions are blocked with a message until back on foot.
- **Owned actors only:** spawned actors go through VISE `npc_director` with `mission_entity = true` and are cleaned up only through our own directors on resolution, abort, busy gate, reset, reload or unload. Native hints, ambient speech and name tags are suppressed while any safety hold is active.
- **Save fail-safe:** an existing but unreadable/corrupt `enRAGE VI` save blob puts the runtime in read-only mode (`SAVE READ-ONLY` in F8) instead of overwriting the old world; only an explicit Reset world clears it.
- **Static validator:** `scripts/validate-safety.ps1` enforces a 30-native allowlist (including the read-only `PED::GET_PED_NEARBY_PEDS` list query and `PLAYER::GET_PLAYER_WANTED_LEVEL` wanted-level read), forbids base-game mutation patterns and mission-flow calls, keeps pure-core modules VISE/native-free (now including `evi_settings`), protects the save blob budget (`15` chunks + manifest, `<=3500` bytes/chunk), requires the calm-window markers/options, and limits the phone input patch to three audited `PAD::` natives. It runs automatically from `run-tests.ps1` and `package.ps1`.

Full design, limits and live test steps: [docs/safety-guardrails.md](docs/safety-guardrails.md). The research behind these guards is in [docs/rdr2-enrage-compatibility-notes.md](docs/rdr2-enrage-compatibility-notes.md). The in-game safety checklist is **S1–S9** in [docs/manual-test-checklist.md](docs/manual-test-checklist.md).

---

## Install

**Full step-by-step guide:** [INSTALL.md](INSTALL.md) — VODKA/larp paths, VISE setup, phone-kit, manual copies and troubleshooting.

### Requirements

- **GTA VI** Xbox Series build `1.0.2.1`, Story Mode, running offline through **VODKA 0.8.1** (tested) or another **VISE-enabled larp-family** runner.
- **VISE 0.9.1** installed in your runner folder (the folder containing `vodka.exe`/runner files, `xinput1_4.dll`, `vise_core.dll`, `scripts\` and `plugins\`).
- **phone-kit 0.3.0** for the GRUDGE phone app — `install-phone-kit.ps1` downloads it from the official release and verifies its SHA-256.
- Windows 10/11 with **Microsoft Edge WebView2 Runtime** (included with Windows 11) and Windows PowerShell.
- The latest alpha zip + `.sha256` from [Releases](https://github.com/peva3/enrage-vi/releases).

### Quick start (release zip)

1. Download `enrage-vi-v0.1.0-alpha.6.zip` and its `.sha256` from [Releases](https://github.com/peva3/enrage-vi/releases), verify the hash, and extract it.
2. Install **VISE 0.9.1** into your runner folder (see [VISE](https://github.com/letilav0/VISE) and [INSTALL.md](INSTALL.md)). Close the game.
3. From the extracted folder, run:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install-phone-kit.ps1 -Target "C:\path\to\Vodka"
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\install-to-vodka.ps1 -Target "C:\path\to\Vodka"
   ```

4. Start GTA VI through VODKA/your runner, load your saved game, open the phone with **D-pad Up**, focus **GRUDGE** and press **Cross / A**.

### Where files go on VODKA / larp

```text
<RunnerFolder>\                      (e.g. C:\Games\GTA-VI\Vodka)
  plugins\phone-kit.asi
  plugins\PhoneKit\phone-kit-host.exe
  scripts\enrage_vi.luau             <- mod entry
  scripts\phone_kit_runtime.luau     <- phone-kit installer + input patch
  scripts\lib\evi_*.luau             <- 10 mod modules
  scripts\phone_kit\sdk\phone-kit.js
  scripts\phone_kit\sdk\phone-kit.css
  scripts\phone_kit\apps\grudge\app.json, index.html, icon.png
```

**Launchers and tools people use:** **VODKA 0.8.1** (VODKA launcher + `vodka.exe`, tested), **larp / LarpCity-family** layers (VISE-supported; use the same VISE `scripts\` layout with `-Target`), **VISE 0.9.1** (`vise-manage.py` / `Install-VISE.cmd`; required), **phone-kit 0.3.0** (required for GRUDGE), and WebView2. **ViceHook, Kerosene, ViceMenu, VIper Mod Manager, aVIary and Keystone** are optional community tools and are not required by enRAGE VI. enRAGE VI is not yet packaged as a Keystone/aVIary package.

### Build a release package (from source)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1
```

This writes `dist\enrage-vi-v0.1.0-alpha.6.zip`, its `.sha256`, and the staged folder (all gitignored). See [CONTRIBUTING.md](CONTRIBUTING.md) for the dev setup.

---

## FAQ

**What is enRAGE VI?**
enRAGE VI is an open-source **GTA VI Nemesis system mod** for Story Mode: named NPCs remember your deeds, hold grudges, escalate through ambush tiers, build crews and gangs with hierarchies and hideouts, and leave scars, news and street memorials behind. It is inspired by the RDR2 **enRAGE - Living World and Nemesis System** mod, rebuilt from scratch with GTA VI-native mechanics.

**Is it like the Nemesis system in Shadow of Mordor?**
Yes, in spirit: individuals remember you, survive, escalate and return. enRAGE VI adds crew hierarchies, turf/hideouts, newspapers, burner messages, interrogation, recruits and a full in-game iFruit phone app.

**Which game version and runners are supported?**
GTA VI Xbox Series build **1.0.2.1** in offline Story Mode on Windows through **VODKA 0.8.1** (tested). VISE also supports **larp-family** layers; install VISE into that runner's folder and use the same `scripts\` layout. Linux/Proton larp builds may need VISE's Linux loader steps and manual copies. No PS5 jailbreak build and no GTA Online support.

**Do I need ViceHook, Kerosene, a mod manager or Nexus?**
No. enRAGE VI only requires VISE and phone-kit (plus WebView2). VISE provides the F4 fallback menu; ViceHook/Kerosene/VIper Mod Manager/aVIary/Keystone are optional and not required. The alpha is distributed on GitHub Releases.

**Will it break missions, cutscenes or random events?**
It is built to stay out of the base game's way: it pauses and cleans up during missions, cutscenes, fades and player death/not-playing states, waits out calm windows after loading/interruptions/fast-travel jumps, skips mission entities/scripted peds, only reacts to player-caused damage, and fails safe on unreadable saves. It is still an alpha — run the safety checklist S1–S9 on a backed-up save and report issues.

**Where do the files go on VODKA or larp?**
Into your runner folder's `scripts\` folder (`enrage_vi.luau` + `scripts\lib\evi_*.luau`) and the GRUDGE app into `scripts\phone_kit\apps\grudge\`; the phone-kit installer populates `plugins\` and `scripts\phone_kit\`. The installers accept `-Target "C:\path\to\Vodka"`. Exact paths are in [INSTALL.md](INSTALL.md).

**Is this safe to use in GTA Online?**
No. Story Mode only, offline. Never use modding frameworks or mods in GTA Online or any multiplayer service.

**How do I report bugs or contribute?**
Use the [issue templates](https://github.com/peva3/enrage-vi/issues/new/choose) and read [CONTRIBUTING.md](CONTRIBUTING.md). Never attach game files, saves or third-party binaries. Security issues go through [SECURITY.md](SECURITY.md).

---

## Testing

```powershell
# offline VISE Mod Test Kit suite + safety validator (expect: 88 passed, 0 failed across 33 files)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<path to extracted VISE Developer SDK>"

# safety validator only (native allowlist, forbidden mutations, pure-core isolation, save budget, phone patch)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1

# static Luau validation
python <VISE-Repo>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

- **Offline tests:** 88 passed, 0 failed across 33 files (core world, encounter flow 2.0, depth, people/greetings/witnesses, settings/tuning, companions, prompts, voice, codec, phone model/runtime/people feed, safety guardrails, wanted/interior holds and calm-window/save-fail-safe tests).
- **Safety validator:** 12 source files checked, 30 audited natives allowlisted, 9 pure modules isolated, save blob budget verified (including a full people registry), phone-kit input patch limited to 3 audited PAD natives.
- **Static validation:** 11 `.luau` files checked with 0 errors and 0 warnings.
- **UI verification:** headless Edge checks at the handset's 345 x 603 CSS viewport with mock snapshots for every tab, dossier, wire mode and action click, plus phone-kit host preview frames.
- **In-game checklist:** [docs/manual-test-checklist.md](docs/manual-test-checklist.md) (smoke tests M1–M4, GRUDGE P1–P9, safety S1–S9, core loop T1–T8, encounters E1–E9, voice V1–V9). The mod loading in game, the GRUDGE tile/render-target swap and keyboard navigation have been observed live; PS5 controller navigation and the remaining checks are open for alpha testers.

Detailed evidence lives in [docs/test-report.md](docs/test-report.md).

---

## Contributing

Contributions and test reports are welcome while the project is in alpha.

- Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.
- Follow the [Code of Conduct](CODE_OF_CONDUCT.md).
- Report security issues privately via [SECURITY.md](SECURITY.md).
- Use the issue templates for bugs and GTA VI-native feature requests; general help is in [SUPPORT.md](SUPPORT.md).
- See [CHANGELOG.md](CHANGELOG.md) for release notes and [TODO.md](TODO.md) for the current roadmap/backlog.

---

## Project layout

| Path | Purpose |
| :--- | :--- |
| `mod/enrage_vi.luau` | VISE entry script: wires the runtime, overlay HUD, F8 panel and F4 menu |
| `mod/lib/evi_*.luau` | Pure domain core, runtime adapter, phone bridge, persistence, voice and JSON helpers |
| `mod/phone_app/grudge/` | GRUDGE phone-kit app (`app.json`, single-column `index.html`, original `icon.png`) |
| `mod/tests/` | 33 offline test files (88 tests) |
| `scripts/` | Installers, phone-kit input patch, safety validator, test runner and package script |
| `third_party/phone-kit/` | phone-kit license/notice texts (dependency, not vendored code) |
| `docs/` | Architecture, manual test checklist, safety guardrails, RDR2 enRAGE compatibility notes, phone research, gap analysis, test report, voice scoping |
| `.github/` | Issue templates, pull request template and CODEOWNERS |
| `INSTALL.md`, `CHANGELOG.md`, `DEEPDIVE.md` | Install guide, release history and living system narrative |
| `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `SUPPORT.md` | Community and security policies |
| `LICENSE`, `THIRD_PARTY_NOTICES.md` | Project license (MIT) and third-party notices |

---

## Documentation

- [INSTALL.md](INSTALL.md) — step-by-step VODKA/larp, VISE, phone-kit install and where files go
- [docs/manual-test-checklist.md](docs/manual-test-checklist.md) — in-game verification on VODKA + VISE (M1–M4, P1–P9, S1–S9, T1–T8, E1–E9, V1–V9)
- [docs/safety-guardrails.md](docs/safety-guardrails.md) — busy gate, calm windows, story-scene hold, ambient eligibility, damage attribution, save fail-safe, owned-actor cleanup, native allowlist validator and known limits
- [docs/rdr2-enrage-compatibility-notes.md](docs/rdr2-enrage-compatibility-notes.md) — what RDR2 enRAGE actually did for base-game safety, live-play edge cases, and what enRAGE VI adopted vs left open
- [docs/architecture.md](docs/architecture.md) — module map, data model, encounter state machine, persistence and hooks
- [DEEPDIVE.md](DEEPDIVE.md) — living system narrative: layout, data flow, key decisions, gotchas and interconnections
- [docs/phone-app-research.md](docs/phone-app-research.md) — phone-kit Tier B research, GRUDGE design tokens, input patch and scope
- [docs/gap-analysis.md](docs/gap-analysis.md) — RDR2 → GTA VI adaptation map and remaining GTA-native gaps
- [docs/voice-acting.md](docs/voice-acting.md) — ambient speech reuse and scoped local voice generation
- [docs/test-report.md](docs/test-report.md) — offline tests, validator, host preview and UI verification evidence
- [CHANGELOG.md](CHANGELOG.md) — release history (`v0.1.0-alpha.6`)
- [TODO.md](TODO.md) — completed work and next slices
- [PROJECT.md](PROJECT.md) — repository facts and maintainer notes
- [SCOPE.md](SCOPE.md) — guiding principle, pillars, deferred list and acceptance status

---

## Troubleshooting

| Symptom | What to check |
| :--- | :--- |
| GRUDGE tile is missing | Is phone-kit installed? Check `Vodka\vise.log` for `[evi] phone bridge: attached`, `[phone-kit] 0.3.0 loaded` and `app grudge on the home screen`; check `Vodka\phone_kit_host.log` if frames fail |
| Phone app opens but controller does nothing | Check `Vodka\vise.log` for `[phone-kit] input mode: ...` and `[phone-kit] input ...` lines while pressing D-pad/Cross/Circle; re-run `install-phone-kit.ps1` so the input patch is applied; keyboard arrows + Enter + Backspace work as a fallback |
| Phone screen feels stuck | Hold **Circle / B** for ~1.2 s to force-close, or use keyboard **Esc/Backspace**; putting the phone away also closes the app |
| Bottom-left `enRAGE VI | F8 debug panel` text is gone | Intentional. Press **F8** to toggle the debug panel; **F4** opens the VISE fallback menu |
| `SAVE READ-ONLY` appears in F8 | Existing `enRAGE VI` save blob was unreadable; the mod refuses to overwrite it. Restore a save backup or use Reset world in the GRUDGE Lab/F4 menu |
| Save or runtime issue | Close the game before replacing plugin binaries; keep backups in a `save-backups` folder outside the repo; verify the release SHA-256 |

Logs: `<RunnerFolder>\vise.log` (mod, phone-kit, Kerosene and save lines) and `<RunnerFolder>\phone_kit_host.log` (WebView2 host).

---

## Credits

- **enRAGE (RDR2)** by nicklovin99 — the original living-world / Nemesis design that inspired this GTA VI-native remake. No enRAGE code or assets are copied or included; see [docs/rdr2-enrage-compatibility-notes.md](docs/rdr2-enrage-compatibility-notes.md).
- **phone-kit** by [dazacode](https://github.com/dazacode/phone-kit) (MIT OR Apache-2.0) — iFruit home tiles, handset render-target swap, WebView2 host and page SDK. Its `NOTICE.md` credits the render-target approach worked out by vise-trailer and Palmshift; phone-kit's implementation is its own.
- **VISE** by [letilav0](https://github.com/letilav0/VISE) (MIT) — Luau runtime, native catalog, phone and save-blob APIs, UI hooks and offline Mod Test Kit.
- **VODKA** by [skuza-oss](https://github.com/skuza-oss/vodka) — Windows x64 larp-family runner used for testing; **larp / LarpCity** family for the upstream layer lineage.
- Third-party license and notice texts are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `third_party/phone-kit/`.

This is an unofficial, open-source, offline, single-player alpha project. It is not affiliated with or endorsed by Rockstar Games or Take-Two Interactive. Grand Theft Auto, GTA and iFruit are trademarks of their respective owners. This repository and its release archives contain mod source, tests, scripts and docs only; no game files, runtime binaries or saves are included or committed here.
