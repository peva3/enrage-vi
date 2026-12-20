# SCOPE — enRAGE VI (working title)

> Status: **Public alpha `v0.1.0-alpha.2` (2026-12-19): expanded build + GTA VI-native adaptation + GRUDGE phone app + safety guardrails implemented and verified offline; loads in game, open for testing; full manual in-game checklist pending.**
> Original source-only mod released under the MIT License (`LICENSE`); no game files, runtime binaries or saves are included. See `SECURITY.md` and `CONTRIBUTING.md` for project policies.

## Guiding principle

**Remake enRAGE for GTA VI — in spirit, not by copy-paste.** The RDR2 enRAGE mod is the behavioral blueprint, adapted to GTA VI's modern Vice City / Leonida crime sandbox. RDR2 frontier mechanics are translated to GTA VI-native equivalents, never transplanted literally (`docs/gap-analysis.md` §1):

- Every NPC the player crosses can become a named person: temper, traits, quirks, trade, faith, family, dated life story, crew, rank and home district.
- Grudges come from what the player did (assault, robbery, vehicle theft, threats, killing, kindness), scaled by temper, escalating Resentful -> Vengeful -> Murderous, cooling when ignored.
- Nemeses who survive carry scars and come back angrier; death spreads to kin and friends and triggers a **street memorial** the next day.
- Eight crews with a four-rank chain of command (Leader, Underboss, Captain, Soldier), succession and promotions, **product/cash** economies, relations, agendas and crew wars that run whether or not the player is watching.
- **Gang hideouts and operations** replace RDR2 camps: one crew hideout per home district with product, cash and guards; the player can hit a hideout for product/cash, and wars can seize it (turf = owned hideouts). **No camping, trains, stagecoaches, wagons, horses or frontier towns.**
- Interrogation at gunpoint reveals leader, **stash**, plans, grudge and need; **burner messages** offer peace, threats or pay-offs; sparing/turning a nemesis can recruit him into your crew ("rolls with you").
- Chronicle and per-district local news report what happened; a daily simulation ticks the city forward.
- The primary player interface is the **GRUDGE app on the in-game iFruit phone**, rendered on the real handset screen via phone-kit; F4 VISE menu and F8 debug overlay remain fallback/testing controls.
- Deterministic local rules and authored content (no LLM/service dependency), data-driven settings, per-save world state, layered UI.

GTA VI-specific changes are allowed where the platform requires them (VISE Luau instead of C# ScriptHookRDR2DotNet, VISE overlay/menu instead of WinForms F11, VISE story-save blobs/chunking instead of JSON documents on disk, GTA VI native catalog instead of RDR2 natives) **and** where an RDR2 mechanic has no GTA VI equivalent (for example camps -> gang hideouts/operations, telegraphs -> burner messages, funerals/processions -> street memorials, "Ride With Me" -> riding shotgun/rolling with you).

## What the public alpha implements now

| enRAGE pillar | Alpha implementation |
| --- | --- |
| Identity | Generated name, 7 tempers (Hothead, Proud, Cold, Coward, Greedy, Loyal, Drifter), 2 traits of 16, quirk, trade, faith, family, 2 dated backstory beats, faction, rank, district, model |
| Grudges | Deeds: insult, assault, robbery, vehicle theft, threaten, killing, kin killed, kindness, peace offer, payoff; temper multipliers; three revenge tiers; 0..100 clamp; cooling; witness gate; per-record `need`/`stress`/`goal` (stress moves with deeds, `need` interrogation question, name-card line) |
| Survival & scars | Survived outcome keeps record alive, adds a scar, raises hate; escaped / player died variants; killed marks dead and runs obituary/unrest |
| Social propagation | Kin / friend / rival relations seeded and created on ambient adoption; death gives kin/friends a scaled `kin_killed` grudge, chronicle entry and news |
| Crews & hierarchy | 8 authored crews, Leader/Underboss/Captain/Soldier rosters, death -> promotion/backfill succession, product/cash growth, relations matrix, crew wars for relations <= -60 with skirmish deaths and hideout seizures; agendas (`expand`/`money`/`revenge`/`hold`) shape economy/strike/seizure/hideout stock; explicit `declare_war`; initial wars declared; turf = owned hideouts; street memorials next day for every death |
| Interrogation | Questions: leader, stash, plans, grudge, need -> answers text + chronicle |
| Burner messages | peace (hate cap + 3-day truce), threaten (hate up, truce cleared), payoff (hate down, paid_off + truce) |
| Recruits | Recruit turns an alive nemesis: removed from faction/encounters, added to `recruits`; release restores a low-hate alive record |
| Encounters | Eligibility by district, hate >= Resentful, truce, cooldown, mission gate, one active; select highest score; begin/resolve with killed/survived/escaped/player_died/aborted; squads by tier (Vengeful 1 faction ally, Murderous 2) spawned/tracked/voiced/cleaned up; runtime spawns with VISE `npc_director`, orders `TASK_COMBAT_PED`, monitors death/escape/mission/timeout |
| Native prompts & spare/recruit | `prompt_helpers` world prompt on the active nemesis: `INTERROGATE <name>` cycles the five questions each press; at low health it becomes `SPARE & RECRUIT <name>` and turns the encounter into a recruit |
| In-world name tags | `debug_draw` floating labels over the active nemesis and tracked adopted records (name + hate tier), toggle from menu |
| Recruit companions | Spawned from `recruits` via `npc_director`; joined to the player's ped group (`PED::GET_PED_GROUP_INDEX`, `SET_PED_AS_GROUP_MEMBER`, config flag 222, shared relationship group) so they follow/fight as group members; companion-down detection; dismiss and cleanup |
| Gang hideouts & operations | 8 crew hideouts (one per home district) with product/cash/guards/discovered/last-hit-day; reveal, hit operation once per day for product and cash (loot subtracted from hideout + crew, robbery deed against leader, chronicle/news), war seizure changes owner (news/chronicle); no camps, wagons or trains |
| Disguise | World `masked` flag (toggle menu): deeds are ignored while masked unless `unmasked=true` (witness saw the face) |
| X-ray / wounds | Every Assault/Killing adds a deterministic wound (part, kind, severity scaled by hate) capped at 8; retained on death/survival; summary shown on name cards, X-ray panel and log |
| Routines | Deterministic per-record morning/afternoon/night routine (activity + spot + district); shown on name cards, Locate action panel and log |
| Existing voice reuse | `evi_speech.luau` maps enRAGE interactions to GTA VI default ambient contexts (`taunt`, `insult`, `thanks`, `greet_friendly`, etc.) and plays them on the live ped via `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` with the 0x48-byte request buffer (forced fresh id, variation -1); game subtitle + our hint/overlay text cover missing contexts; F4 toggle; local voice generation for conversational gaps scoped in `docs/voice-acting.md` |
| World simulation | Daily tick: cooling, crew + hideout economy, agendas, crew wars/skirmishes, hideout seizures, street memorials, promotions, newspaper publishing, chronicle trim |
| Presentation | **GRUDGE phone app** (primary): single iFruit home tile; handset-rendered tabs PULSE / TARGETS / CREWS / WIRE / ALLIES / LAB covering status, dossiers, burner messages, interrogation, recruit, crews/roster, local hideout hit, district newspapers, chronicle, street memorial vigils, allies, toggles and simulation; name card on encounter, toast notifications, F8 debug panel, reader overlay panels, F4 VISE menu page of 23 actions, logs `[evi]`, native hint box via `game_ui.hint` |
| Runtime (GTA VI) | VODKA + VISE 0.9.1: nearest-ped tracking, health-drop damage detection, ambient adoption, native prompts, name tags, companion followers, per-save chunked `vise.gameui.save_get/save_set` blobs + `vise.storage` fallback, story mission gate via `vise.story.is_mission_active`, clock-wrap day detection |
| Persistence | Compact line codec (`EVIW2`, schema 2) -> 3500-byte chunks under `enRAGE VI` + `enRAGE VI 1..N` (<= 16 names, 4096 bytes each); checksum + length validation; schema version; includes hideouts (product/cash/guards), street memorials, masked flag, wounds, needs/stress/goals, agendas and encounter squads; legacy `EVIW1` saves decode and re-encode as `EVIW2` |

## Deferred (next slices after the manual in-game run)

- **Hideout operations as physical places**: guards at authored hideout coordinates, safe/stash objective, multi-step hit, daily stash spots, timed contraband runs (cargo truck, boat, armored van) and road checkpoints, radar blips. No camps, trains, stagecoaches or wagons.
- **Richer district life**: ped-level routine placement at urban hotspots (bars, clubs, gyms, marinas, motels, workplaces), time-of-day encounters, street memorial vigils as world events, per-district street rep/heat.
- Sighting geometry and multiple witnesses, masks/outfits beyond the world mask flag, interrogation dialogue camera/animation, burner-message prompts on non-encounter nemeses.
- Street encounter depth: standoff, shakedown/hold-up, surrender, fistfight, morale and aftermath loot; bar/club/motel/parking-lot encounter types.
- Optional trauma/kill-cam renderer and body-part injury effects; current wounds are deterministic records/panel text.
- **GRUDGE phone app follow-ups**: GPS/map destination buttons (needs authored z coordinates), callable Contacts/native call screen integration, radar blips/turf HUD, radio/social feed integration, localisation, settings/content override UI. The Tier B app itself (single tile + handset render target via phone-kit 0.3.0, six tabs, Luau bridge) is implemented; see [`docs/phone-app-research.md`](docs/phone-app-research.md).
- Local AI voice generation for conversational gaps (corpus builder, cloning/conversion script, quality gates, custom-clip runtime playback): **scoped in `docs/voice-acting.md`**, not yet built. Existing ambient voice reuse (amplified barks) is implemented.
- Deeper companion AI: "roll with me" / riding shotgun, entering vehicles, laid-up timer after injury, calling/sending home via phone.
- Deeper crew wars: drive-by/turf clashes and multi-crew street battles; hideout seizure is already in, territory beyond hideout ownership is not.

## Non-goals (alpha)

- Multiplayer, online, co-op or any network feature.
- Editing game archives, models, textures or other assets. Script + data + overlay UI only.
- LLM dialogue, text-to-speech, voice cloning or external AI services.
- An official mod-manager/marketplace integration or a custom launcher; community managers are optional and not required. Release packaging and the PowerShell installers ship with the alpha.
- Changes to story missions, story characters or the main narrative.
- RDR2 frontier systems that have no GTA VI equivalent: camping/camp upkeep, trains, stagecoaches, wagons, horse care, frontier towns/saloons/sheriffs, wilderness natural spots, chapter/era/epilogue transitions, night shelling. Their GTA VI-native equivalents are listed in `docs/gap-analysis.md` §1.

## Accepted decisions

| # | Decision | Choice |
| --- | --- | --- |
| D1 | Working name | **enRAGE VI**, repository `enrage-vi`, code/log prefix `evi` |
| D2 | Runtime stack | **VISE + Luau** on VODKA 0.8.1 (VISE v0.9.1 installed); C++20 plugin only if profiling demands it |
| D3 | NPC identity | **Record-first hybrid**: durable `NemesisRecord`; encounters materialize a fresh ped from stored model/district; ambient peds adopted on qualifying witnessed deed; handles never persisted |
| D4 | Alpha scope | Full enRAGE pillar set listed above (not just the earlier minimal Grudge + Ambush slice) |
| D5 | Factions | 8 authored factions with full 4-rank hierarchy, succession, relations, economy and wars |
| D6 | Presentation | VISE HUD overlay (name card, toasts, F8 debug panel) + VISE Menu extensions page (`F4 -> Extensions & Custom Menus -> enRAGE VI`) |
| D7 | Persistence | Chunked `vise.gameui.save_get/save_set` story-save blobs, compact `EVIW2` codec (schema 2, legacy `EVIW1` decode), `vise.storage` fallback, checksum |
| D8 | Integration | Standalone core; no ViceNET dependency; uses VISE built-in `npc_director` / `world_nav` / `menu_bridge`; **phone-kit 0.3.0** (MIT OR Apache-2.0) + WebView2 required for the GRUDGE phone app, installed by `scripts/install-phone-kit.ps1` |
| D9 | Content | Authored Luau data tables in `evi_data.luau` (names, tempers, traits, quirks, trades, faiths, crews, districts, local papers, deeds, life events, needs/goals, agendas, hideouts, interrogation questions) |
| D10 | Testing | 49 offline tests in 24 files via VISE Mod Test Kit with fake natives + injected runtime hooks; strict static validator; static safety validator (native allowlist, forbidden mutations, pure-core isolation, save budget, calm markers/options, phone patch); phone-kit host preview + headless Edge DOM checks for the phone app; live safety checks S1-S9 in manual checklist |
| D11 | Keys | **F8** toggles debug overlay; **F4** VISE menu for actions; log prefix `[evi]` |
| D12 | Existing voice reuse | Play GTA VI default ambient contexts on live peds through `PLAY_PED_AMBIENT_SPEECH_NATIVE` + 0x48-byte request; mapping in `Speech.INTERACTIONS`; fallback to hint/overlay text; toggle in F4 menu |
| D13 | Local voice generation | Scoped, not built: local TTS/voice-cloning + conversion pipeline driven by `voice/manifest.json` and `tools/voice/*.py`; playback via `vise.audio.play_at` with ambient-context fallback; see `docs/voice-acting.md` |
| D14 | Phone app | **Tier B**: phone-kit 0.3.0 home tile + handset render target + WebView2 HTML/CSS/JS app in `mod/phone_app/grudge/`; Luau bridge `evi_phone.luau` queues calls and answers on the script tick; app uses original pink-eye icon and GTA VI-style palette/layout; F4/F8 remain fallback |

## Constraints

- Xbox Series `1.0.2.1` only. `enrage_vi.luau` + 10 `lib/evi_*.luau` files + `mod/phone_app/grudge/` (each script/module well under VISE's 256 KiB per-file cap); phone-kit 0.3.0 and WebView2 Runtime installed separately.
- VISE `enable_luau_watch = true`, `max_scripts = 32`, source/stdlib modules present in `Vodka\scripts\lib`; phone-kit runtime/SDK in `Vodka\scripts\phone_kit\`; phone-kit plugin/host in `Vodka\plugins\`.
- No native drawing for mod HUD: UI uses `vise.ui.draw_rect/draw_text` in `on_hud`; the GRUDGE app is HTML/CSS/JS rendered by phone-kit's WebView2 host onto the phone's render target.
- Mission safety: encounters suppressed/aborted while `vise.story.is_mission_active()` returns true.
- Per-tick work is throttled: game polling at 2 Hz (0.5 s), saves debounced 2 s, cast ticking each frame, native calls guarded by `pcall`.
- Deterministic core (Park-Miller RNG state persisted in world); no wall-clock logic in core rules.
- Original enRAGE VI code, app and art only; no code/assets copied from enRAGE or other mods. VISE public APIs/libraries are used as documented; phone-kit is an external third-party dependency (MIT OR Apache-2.0) installed from its official release, not vendored code — see `THIRD_PARTY_NOTICES.md`.

## Acceptance status

| ID | Criterion | Status |
| --- | --- | --- |
| A1 | Platform capabilities proven | Offline: runtime hooks exercised in tests; VISE installed on VODKA; **in-game manual run pending** (`docs/manual-test-checklist.md`) |
| A2 | Grudge creation from witnessed deed with generated identity | Implemented + offline-tested |
| A3 | Persistence across save/reload | Implemented + offline-tested (chunked blob + fallback); in-game save blob path pending manual test |
| A4 | Escalation across tiers and kindness lowering | Implemented + offline-tested |
| A5 | Ambush encounter spawns outside mission; cleanup | Runtime flow tested with fake spawn hooks; actual `npc_director` spawn + `TASK_COMBAT_PED` + prompts/companions pending in-game manual test |
| A6 | Outcomes update record/scar/death propagation | Implemented + offline-tested |
| A7 | Offline tests cover scoring, tiers, encounter eligibility, death propagation, save round-trip + legacy decode, gang hideout operations, mask, wounds, routines, prompts, companions, ambient voice request/mapping, minds/agendas/street memorials/crew wars/turf/squads, phone snapshots/actions/queue-poll, safety gate/eligibility/damage attribution/vehicle guard/calm windows/story-scene hold/jump cleanup/read-only save fail-safe | **Pass: 49/49 across 24 files + safety validator**, see `docs/test-report.md` and `docs/safety-guardrails.md`; gap status in `docs/gap-analysis.md` |
| A8 | Written manual demo checklist | `docs/manual-test-checklist.md` written (including GRUDGE phone tests P1-P9 and base-game safety S1-S9); manual run pending |
| A9 | GRUDGE Tier B phone app loads on the iFruit handset, drives mod actions, closes cleanly | Implemented: phone-kit 0.3.0 installed, app files and Luau bridge deployed, host preview + headless DOM checks pass; **live in-game phone test pending** (P1–P9) |

## Next step

Run `docs/manual-test-checklist.md` in game, starting with the **GRUDGE phone app tests P1–P9** (save backup first), and report failures/observations. Then choose the next deferred slice from `docs/gap-analysis.md` §4 (recommended: fix any phone-app findings, then street encounter flow + hideout operations with radar blips, then companion vehicle/laid-up depth and street rep).
