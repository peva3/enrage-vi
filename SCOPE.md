# SCOPE — enRAGE VI (working title)

> Status: **Expanded POC implemented and verified offline; manual in-game test pending** (2026-12-19).
> Pure proof of concept. Licensing, public-release and other legal matters stay outside this scope until before any public release.

## Guiding principle

**Remake enRAGE for GTA VI.** The RDR2 enRAGE mod is the blueprint. Initial build keeps enRAGE's choices and breadth wherever GTA VI allows:

- Every NPC the player crosses can become a named person: temper, traits, quirks, trade, faith, family, dated life story, faction, rank and home district.
- Grudges come from what the player did (assault, robbery, theft, threats, killing, kindness), scaled by temper, escalating Resentful -> Vengeful -> Murderous, cooling when ignored.
- Nemeses who survive carry scars and come back angrier; death spreads to kin and friends.
- Eight factions with a four-rank chain of command (Leader, Underboss, Captain, Soldier), succession and promotions, supplies, treasury, relations and wars that run whether or not the player is watching.
- Interrogation reveals leaders, supplies, plans and grudges; telegrams offer peace, threats or pay-offs; sparing/turning a nemesis can recruit him.
- Chronicle and per-district newspapers report what happened; a daily simulation ticks the world forward.
- Deterministic local rules and authored content (no LLM/service dependency), data-driven settings, per-save world state, layered UI.

GTA VI-specific changes are allowed only where the platform requires them (VISE Luau instead of C# ScriptHookRDR2DotNet, VISE overlay/menu instead of WinForms F11, VISE story-save blobs/chunking instead of JSON documents on disk, GTA VI native catalog instead of RDR2 natives).

## What the POC implements now

| enRAGE pillar | POC implementation |
| --- | --- |
| Identity | Generated name, 7 tempers (Hothead, Proud, Cold, Coward, Greedy, Loyal, Drifter), 2 traits of 16, quirk, trade, faith, family, 2 dated backstory beats, faction, rank, district, model |
| Grudges | Deeds: insult, assault, robbery, vehicle theft, threaten, killing, kin killed, kindness, peace offer, payoff; temper multipliers; three revenge tiers; 0..100 clamp; cooling; witness gate; per-record `need`/`stress`/`goal` (stress moves with deeds, `need` interrogation question, name-card line) |
| Survival & scars | Survived outcome keeps record alive, adds a scar, raises hate; escaped / player died variants; killed marks dead and runs obituary/unrest |
| Social propagation | Kin / friend / rival relations seeded and created on ambient adoption; death gives kin/friends a scaled `kin_killed` grudge, chronicle entry and news |
| Factions & hierarchy | 8 authored factions, Leader/Underboss/Captain/Soldier rosters, death -> promotion/backfill succession, supplies/treasury growth, relations matrix, wars for relations <= -60 with skirmish deaths; agendas (`expand`/`money`/`revenge`/`hold`) shape economy/strike/capture/camp growth; explicit `declare_war`; initial wars declared; territory counts; funerals/processions next day for every death |
| Interrogation | Questions: leader, supplies, plans, grudge -> answers text + chronicle |
| Telegraphs | peace (hate cap + 3-day truce), threaten (hate up, truce cleared), payoff (hate down, paid_off + truce) |
| Recruits | Recruit turns an alive nemesis: removed from faction/encounters, added to `recruits`; release restores a low-hate alive record |
| Encounters | Eligibility by district, hate >= Resentful, truce, cooldown, mission gate, one active; select highest score; begin/resolve with killed/survived/escaped/player_died/aborted; squads by tier (Vengeful 1 faction ally, Murderous 2) spawned/tracked/voiced/cleaned up; runtime spawns with VISE `npc_director`, orders `TASK_COMBAT_PED`, monitors death/escape/mission/timeout |
| Native prompts & spare/recruit | `prompt_helpers` world prompt on the active nemesis: `INTERROGATE <name>` cycles the four questions each press; at low health it becomes `SPARE & RECRUIT <name>` and turns the encounter into a recruit |
| In-world name tags | `debug_draw` floating labels over the active nemesis and tracked adopted records (name + hate tier), toggle from menu |
| Recruit companions | Spawned from `recruits` via `npc_director`; joined to the player's ped group (`PED::GET_PED_GROUP_INDEX`, `SET_PED_AS_GROUP_MEMBER`, config flag 222, shared relationship group) so they follow/fight as group members; companion-down detection; dismiss and cleanup |
| Camps / holdings | 8 faction camps (one per home district) with supplies/treasury/defenders/discovered/last-raid-day; reveal, raid once per day (loot subtracted from camp + faction, robbery deed against leader, chronicle/news), capture on war skirmish (camp changes owner, news/chronicle) |
| Disguise | World `masked` flag (toggle menu): deeds are ignored while masked unless `unmasked=true` (witness saw the face) |
| X-ray / wounds | Every Assault/Killing adds a deterministic wound (part, kind, severity scaled by hate) capped at 8; retained on death/survival; summary shown on name cards, X-ray panel and log |
| Routines | Deterministic per-record morning/afternoon/night routine (activity + spot + district); shown on name cards, Locate action panel and log |
| Existing voice reuse | `evi_speech.luau` maps enRAGE interactions to GTA VI default ambient contexts (`taunt`, `insult`, `thanks`, `greet_friendly`, etc.) and plays them on the live ped via `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` with the 0x48-byte request buffer (forced fresh id, variation -1); game subtitle + our hint/overlay text cover missing contexts; F4 toggle; local voice generation for conversational gaps scoped in `docs/voice-acting.md` |
| World simulation | Daily tick: cooling, faction + camp economy, wars/skirmishes, camp captures, promotions, newspaper publishing, chronicle trim |
| Presentation | Name card on encounter, toast notifications, F8 debug panel (records/top nemeses/chronicle/mask/speech/recruits/companions/camps/prompt), reader overlay panel for local newspaper, chronicle, faction hierarchy, X-ray and routine, F4 VISE menu page of 23 actions, logs `[evi]`, native game hint box via `game_ui.hint` |
| Runtime (GTA VI) | VODKA + VISE 0.9.1: nearest-ped tracking, health-drop damage detection, ambient adoption, native prompts, name tags, companion followers, per-save chunked `vise.gameui.save_get/save_set` blobs + `vise.storage` fallback, story mission gate via `vise.story.is_mission_active`, clock-wrap day detection |
| Persistence | Compact line codec (`EVIW1`) -> 3500-byte chunks under `enRAGE VI` + `enRAGE VI 1..N` (<= 16 names, 4096 bytes each); checksum + length validation; schema version; now includes camps, masked flag and wounds |

## Deferred (next slices after the manual in-game run)

- Camps as physical places with defenders/assault sequences, stash spots, supply wagons, train robberies, night shelling.
- Richer routine/schedule simulation (ped scenarios/seating at spots, time-of-day encounters), saloon scenes, town reputation, funerals/processions.
- Sighting geometry, disguises beyond the world mask flag, interrogation dialogue camera/animation, telegram prompts.
- Full X-ray renderer; current wounds are deterministic records/panel text.
- In-game phone app for the newspaper/chronicle (reader panel overlay is in place), iFruit app integration, localisation, settings UI.
- Local AI voice generation for conversational gaps (corpus builder, cloning/conversion script, quality gates, custom-clip runtime playback): **scoped in `docs/voice-acting.md`**, not yet built. Existing ambient voice reuse (amplified barks) is implemented.
- Deeper companion AI (vehicles, going home, "Ride With Me" at camps), recruit injuries/laid-up timer.
- Richer faction wars (multi-man battles on the map, territory flips beyond camp capture).

## Non-goals (POC)

- Multiplayer, online, co-op or any network feature.
- Editing game archives, models, textures or other assets. Script + data + overlay UI only.
- LLM dialogue, text-to-speech, voice cloning or external AI services.
- Mod manager, launcher, installer, public package or marketplace listing.
- Changes to story missions, story characters or the main narrative.

## Accepted decisions

| # | Decision | Choice |
| --- | --- | --- |
| D1 | Working name | **enRAGE VI**, repository `enrage-vi`, code/log prefix `evi` |
| D2 | Runtime stack | **VISE + Luau** on VODKA 0.8.1 (VISE v0.9.1 installed); C++20 plugin only if profiling demands it |
| D3 | NPC identity | **Record-first hybrid**: durable `NemesisRecord`; encounters materialize a fresh ped from stored model/district; ambient peds adopted on qualifying witnessed deed; handles never persisted |
| D4 | POC scope | Full enRAGE pillar set listed above (not just the earlier minimal Grudge + Ambush slice) |
| D5 | Factions | 8 authored factions with full 4-rank hierarchy, succession, relations, economy and wars |
| D6 | Presentation | VISE HUD overlay (name card, toasts, F8 debug panel) + VISE Menu extensions page (`F4 -> Extensions & Custom Menus -> enRAGE VI`) |
| D7 | Persistence | Chunked `vise.gameui.save_get/save_set` story-save blobs, compact `EVIW1` codec, `vise.storage` fallback, checksum |
| D8 | Integration | Standalone; no ViceNET/Kerosene dependency; uses VISE built-in `npc_director` / `world_nav` / `menu_bridge` |
| D9 | Content | Authored Luau data tables in `evi_data.luau` (names, tempers, traits, quirks, trades, faiths, factions, districts, newspapers, deeds, life events, interrogation questions) |
| D10 | Testing | 22 offline tests in 9 files via VISE Mod Test Kit with fake natives + injected runtime hooks; strict static validator |
| D11 | Keys | **F8** toggles debug overlay; **F4** VISE menu for actions; log prefix `[evi]` |
| D12 | Existing voice reuse | Play GTA VI default ambient contexts on live peds through `PLAY_PED_AMBIENT_SPEECH_NATIVE` + 0x48-byte request; mapping in `Speech.INTERACTIONS`; fallback to hint/overlay text; toggle in F4 menu |
| D13 | Local voice generation | Scoped, not built: local TTS/voice-cloning + conversion pipeline driven by `voice/manifest.json` and `tools/voice/*.py`; playback via `vise.audio.play_at` with ambient-context fallback; see `docs/voice-acting.md` |

## Constraints

- Xbox Series `1.0.2.1` only. `enrage_vi.luau` + 8 `lib/evi_*.luau` files (~155 KB total; each script/module well under VISE's 256 KiB per-file cap).
- VISE `enable_luau_watch = true`, `max_scripts = 32`, source/stdlib modules present in `Vodka\scripts\lib`.
- No native drawing: UI uses `vise.ui.draw_rect/draw_text` in `on_hud`.
- Mission safety: encounters suppressed/aborted while `vise.story.is_mission_active()` returns true.
- Per-tick work is throttled: game polling at 2 Hz (0.5 s), saves debounced 2 s, cast ticking each frame, native calls guarded by `pcall`.
- Deterministic core (Park-Miller RNG state persisted in world); no wall-clock logic in core rules.
- Original code and data only; no code/assets copied from enRAGE or other mods (public VISE APIs/libraries used as documented).

## Acceptance status

| ID | Criterion | Status |
| --- | --- | --- |
| A1 | Platform capabilities proven | Offline: runtime hooks exercised in tests; VISE installed on VODKA; **in-game manual run pending** (`docs/manual-test-checklist.md`) |
| A2 | Grudge creation from witnessed deed with generated identity | Implemented + offline-tested |
| A3 | Persistence across save/reload | Implemented + offline-tested (chunked blob + fallback); in-game save blob path pending manual test |
| A4 | Escalation across tiers and kindness lowering | Implemented + offline-tested |
| A5 | Ambush encounter spawns outside mission; cleanup | Runtime flow tested with fake spawn hooks; actual `npc_director` spawn + `TASK_COMBAT_PED` + prompts/companions pending in-game manual test |
| A6 | Outcomes update record/scar/death propagation | Implemented + offline-tested |
| A7 | Offline tests cover scoring, tiers, encounter eligibility, death propagation, save round-trip, camps, mask, wounds, routines, prompts, companions, ambient voice request/mapping, minds/agendas/funerals/wars/territory/squads | **Pass: 36/36 across 18 files**, see `docs/test-report.md`; gap status in `docs/gap-analysis.md` |
| A8 | Written manual demo checklist | `docs/manual-test-checklist.md` written; manual run pending |

## Next step

Run `docs/manual-test-checklist.md` in game and report failures/observations. Then choose the next deferred slice (recommended: native interaction prompts + phone newspaper UI, then companion AI for recruits, then holdings/camps).
