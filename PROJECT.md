# PROJECT.md — enRAGE VI

> Repository facts for agents and contributors. This file belongs to the `enrage-vi` repository.

## What this repository is

Public alpha repository for **enRAGE VI** (`v0.1.0-alpha.4`), an original GTA VI remake of the RDR2 enRAGE living-world / Nemesis system. Story mode only, MIT-licensed (see `LICENSE`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `SUPPORT.md`). Guiding principle: keep enRAGE's behavioral design and breadth **adapted in spirit to GTA VI's modern crime sandbox** — gang hideouts/operations instead of camps, crews and turf instead of frontier factions, burner messages instead of telegraphs, street memorials instead of funeral processions, vehicle-era companions; RDR2 frontier mechanics (camping, trains, wagons, horses, saloons, era/epilogue) are not transplanted. Platform changes are made where required.

## Location and boundary

- Local path: `C:\Games\GTA-VI\enrage-vi` (own git repository nested inside the game directory for convenience).
- GitHub: `peva3/enrage-vi` (public alpha; releases at `https://github.com/peva3/enrage-vi/releases`).
- **Must never be committed here:** GTA VI game files, the `Vodka/` runtime, Anchor instruction files and the parent project's `research/` folder. They stay in the parent directory.

## Runtime and tooling

- Target game: GTA VI Xbox Series `1.0.2.1` (`game_scarlett_master.exe`) on Windows via **VODKA v0.8.1** at `C:\Games\GTA-VI\Vodka`.
- Mod framework: **VISE** (Luau; C++20 fallback). v0.9.1 installed into `C:\Games\GTA-VI\Vodka` on 2026-12-19 (`vise-manage.py doctor` healthy). Mod scripts deployed to `Vodka\scripts\enrage_vi.luau` + `Vodka\scripts\lib\evi_*.luau`; GRUDGE phone app deployed to `Vodka\scripts\phone_kit\apps\grudge\`.
- Phone app framework: **phone-kit 0.3.0** (third-party, MIT OR Apache-2.0, dazacode/phone-kit) installed into `Vodka\plugins\phone-kit.asi` + `Vodka\plugins\PhoneKit\phone-kit-host.exe` + `Vodka\scripts\phone_kit_runtime.luau` + `Vodka\scripts\phone_kit\sdk\*`; WebView2 Runtime 158+ required (present). Installer: `scripts\install-phone-kit.ps1`; notices in `THIRD_PARTY_NOTICES.md` / `third_party/phone-kit/`.
- Offline tests: VISE Developer SDK 0.9.1 (`vise-mod-test.exe` + `vise-luau.asi` + `scripts/lib` + `profiles/natives.1.0.2.1.json`). Script: `scripts\run-tests.ps1`.
- Static validation: VISE `scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check`.
- Packaging: `scripts\package.ps1` -> `dist\enrage-vi-v0.1.0-alpha.4.zip` + `.sha256` (gitignored).

## Layout

- `SCOPE.md`, `README.md`, `INSTALL.md`, `PROJECT.md`, `TODO.md`, `DEEPDIVE.md`, `CHANGELOG.md` — scoping, overview/FAQ, install guide, repo facts, tracking, system narrative, release history.
- `LICENSE`, `THIRD_PARTY_NOTICES.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `SUPPORT.md`, `.github/` — license, third-party notices, contribution/security/community policies and issue/PR templates.
- `docs/` — architecture, manual test checklist, voice-acting research/scope, in-game phone app research/plan, GTA VI-native gap analysis vs RDR2 enRAGE, test report, ADRs.
- `mod/enrage_vi.luau` — VISE entry script (runtime wiring + HUD overlay).
- `mod/lib/evi_*.luau` — 10 modules: data, rng, world, codec, persist, presenter, runtime, phone, speech, json.
- `mod/phone_app/grudge/` — GRUDGE phone-kit app (`app.json`, `index.html`, original `icon.png`).
- `mod/tests/*.test.luau` - 24 test files, 58 offline tests (including `safety_guardrails` and `safety_calm`).
- `third_party/phone-kit/` — phone-kit license/notice texts; `scripts/install-phone-kit.ps1` downloads/verifies the framework release.

## Commands

```powershell
# offline tests + safety validator (58 passed, 0 failed expected)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<extracted VISE Developer SDK>"
# safety validator only (native allowlist, forbidden mutation, pure-core isolation, save budget, phone patch)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1
# package
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1
# install phone-kit dependency into VODKA (once per machine/update)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-phone-kit.ps1 -Target C:\Games\GTA-VI\Vodka
# deploy mod scripts + GRUDGE app into VODKA (VISE + phone-kit must be installed there)
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1
```

## Status (2026-12-19, expanded build + depth/GTA VI-native pass + ambient voice reuse + GRUDGE phone app)

- Expanded build implemented: full enRAGE pillar set plus **gang hideouts and operations** (product/cash/guards, hit operations, crew-war seizure), mask/disguise, trauma/X-ray wounds, deterministic routines, native interaction prompts (interrogate/spare-recruit), in-world name tags, recruit companions, native hint box and overlay reader panels (local news, chronicle, hierarchy, trauma/X-ray, routine).
- Depth + GTA VI-native adaptation pass implemented: per-record needs/stress/goals (`need` interrogation question), crew agendas (`expand`/`money`/`revenge`/`hold`), **street memorials** (candlelight vigils), explicit crew war declarations + turf counts, encounter squads by hate tier spawned/voiced/cleaned in runtime; camps -> gang hideouts, supplies/treasury -> product/cash, funerals/processions -> street memorials, telegraphs -> burner messages; `EVIW2` schema 2 codec with legacy `EVIW1` decode. `docs/gap-analysis.md` maps every RDR2 subsystem to its GTA VI-native equivalent and tracks remaining GTA-native gaps.
- Existing ambient NPC voice reuse implemented (`evi_speech.luau`, runtime `_speak`, `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE`, F4 toggle). Local AI voice generation for conversational gaps is scoped in `docs/voice-acting.md` (not built yet).
- **GRUDGE in-game phone app (Tier B) implemented**: phone-kit 0.3.0 handset render target + WebView2 HTML/CSS/JS app (`mod/phone_app/grudge/`) with six tabs (PULSE/TARGETS/CREWS/WIRE/ALLIES/LAB) and original 128x128 icon; `evi_phone.luau` snapshots/actions + queue-poll bridge in `evi_runtime.luau`; shared runtime helpers with F4 menu; host preview and headless DOM checks pass; in-game phone tests P1–P9 pending. `docs/phone-app-research.md` updated.
- **Base-game safety guardrails implemented**: composite `game_busy` gate (mission/cutscene/fade/dead player/player not playing) pauses and cleans up own cast/companions/prompt and suppresses hints/speech/name tags; RDR2 enRAGE-inspired calm windows (3 s load grace, 2.5 s post-busy settle, >200 m jump cleanup + 4 s settle keeping companions, best-effort 15 min story-scene/random-event hold on nearest non-owned mission entity); read-only save fail-safe for unreadable existing blobs until explicit Reset world; ambient eligibility excludes mission/random-event peds, players, non-humans, vehicle peds, own actors and already-fighting/dead peds; player-only damage attribution via `HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY`; vehicle guard defers/blocks spawns; 29-native allowlist validator enforces pure-core isolation, save blob budget, calm markers/options and phone input patch allowlist and runs in tests/packaging (`docs/safety-guardrails.md`, `docs/rdr2-enrage-compatibility-notes.md`, manual checks S1-S9).
- 58/58 offline tests pass across 24 files; static Luau + safety validation clean (11 files); packaged; deployed to local VODKA/VISE with phone-kit 0.3.0.
- **Public alpha (`v0.1.0-alpha.4`) released:** repo public, MIT license + community/security docs/issue templates added, versioned release archive with install guide for VODKA/larp, VISE and phone-kit; third sweep hardened save-read fail-safe, story-scene pause, async spawn tokens, ambient ally pruning, masked deaths, decoded-save ids, phone local-only hideout hits and GRUDGE async error/view handling. The mod loads in game and the GRUDGE tile renders on the handset with keyboard navigation observed live; **PS5 controller navigation and the full in-game checklist (P1–P9, S1–S9, native prompt/name-tag/companion/spawn/damage/save-blob behaviour) remain open for alpha testers** (`docs/manual-test-checklist.md`).

## Agent notes

- Read `SCOPE.md` and `docs/architecture.md` first. Keep the GTA VI-native vocabulary and safety boundaries intact; do not reintroduce RDR2 frontier mechanics.
- Never copy code/assets from enRAGE or other mods; implement original code against VISE public APIs.
- Keep the pure core (`evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_presenter`, `evi_persist`) free of VISE/game calls so offline tests stay possible. Native/UI access belongs in `evi_runtime.luau` / `enrage_vi.luau`. `evi_phone.luau` only builds JSON-safe tables and guards optional VISE event-bus calls; phone-kit calls are queued and processed in `Runtime:tick`.
- GRUDGE phone app edits live in `mod/phone_app/grudge/`; after edits, test via phone-kit host preview and headless Edge DOM harness, then `scripts\install-to-vodka.ps1` copies the app into `Vodka\scripts\phone_kit\apps\grudge\`.
- Tests run per file with a 120k-step per-callback budget; keep each test file modest and use the compact `EVIW2` codec (not JSON) for world persistence (legacy `EVIW1` decode is covered separately in `world_roundtrip_legacy.test.luau`).
- GTA VI-native vocabulary is part of the design: hideouts/operations, product/cash/guards, crews/turf, burner messages, street memorials, rolling with you. Do not reintroduce camps, trains, wagons, horses, telegraphs, funerals/processions or frontier towns; see `docs/gap-analysis.md` §1.
