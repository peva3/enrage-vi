# Architecture

> Implemented architecture of the enRAGE VI public alpha, `v0.1.0-alpha.4` (2026-12-21). The pure core has no VISE/game calls; the runtime adapter owns all native, UI and persistence side effects.

## 1. Layers and modules

```
enrage_vi.luau (entry)          F8 HUD overlay (name card, toasts, debug panel), tick + unload wiring
  |
evi_runtime.luau                adapter + hooks: ped tracking, ambush spawn, day rollover, menu, phone queue, saves
  |-- evi_presenter.luau        cards, toasts, newspaper/chronicle/debug/faction text (pure)
  |-- evi_persist.luau          chunked save/load with manifest + checksum (pure, injected API)
  |-- evi_speech.luau           existing ambient voice contexts + 0x48-byte speech request builder (pure)
  |-- evi_phone.luau            GRUDGE phone snapshots/actions + phone-kit call queue/poll bridge (no natives; events guarded)
  |-- evi_world.luau            domain core: records, grudges, factions, relations, encounters... (pure)
        |-- evi_data.luau       authored content and tuning
        |-- evi_rng.luau        deterministic Park-Miller RNG
        |-- evi_codec.luau      compact EVIW2 world codec (encode/decode, legacy EVIW1 decode)
  (evi_json.luau is a small JSON helper kept for tests/tooling; world persistence uses EVIW2)

mod/phone_app/grudge/           GRUDGE phone-kit app: app.json, index.html (HTML/CSS/JS), original icon.png
third_party/phone-kit/          phone-kit license/notice texts (framework installed separately by script)
```

**Rule:** `evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_persist`, `evi_presenter` never touch `vise` or natives. `evi_runtime` wraps every native call in `pcall`, exposes injectable `hooks` for offline tests, and uses VISE's built-in `npc_director`, `world_nav`, `menu_bridge` and phone-kit's `phone_kit` event transport. `evi_phone` only builds JSON-safe tables and uses VISE's event bus for the phone queue; no game natives.

## 2. Domain model

| Type | Fields | Notes |
| --- | --- | --- |
| `WorldState` | `schema_version=2`, `rng_state`, `day`, `next_id`, `record_order`, `records`, `faction_order`, `factions`, `newspapers`, `chronicle`, `news_queue`, `active_encounter`, `cooldowns`, `recruits`, `hideouts`, `hideout_order`, `memorials`, `stats` | One world per story save |
| `NemesisRecord` | `id`, `name`, `temper`, `traits[2]`, `quirk`, `trade`, `faith`, `family`, `backstory[2]`, `faction_id`, `rank` 1..4, `hate` 0..100, `status` (`alive`/`dead`/`recruited`), `scars[]`, `wounds[]` (`part`, `severity`, `kind`, `day`, `cause`), `district_id`, `source` (`faction`/`ambient`), `model`, `need`, `stress` 0..100, `goal`, day counters (`first_day`, `last_day`, `last_deed_day`, `truce_until_day`, `recruited_day`, `death_day`, `promoted_day`), `paid_off`, `interrogated`, `deeds[]`, `relations[]` | Tier is derived from `hate`; handles are never stored; routines are derived deterministically |
| `Hideout` | `id`, `name`, `faction_id`, `district_id`, `product`, `cash`, `guards`, `discovered`, `last_hit_day` | One gang hideout per crew home district; turf anchor; changes owner on crew-war seizure |
| `Memorial` | `id`, `record_id`, `record_name`, `district_id`, `faction_id`, `day`, `done` | Street memorial/candlelight vigil scheduled the day after a death |
| `WorldState` extras | `masked` (bool), `hideouts`, `hideout_order`, `memorials` | Encoded in `EVIW2` META/HIDEOUT/MEMORIAL/WOUND lines |
| `Relation` | `id`, `kind` (`kin`/`friend`/`rival`), `strength` 0..1 | Symmetric; created at world seed and ambient adoption |
| `Faction` | `id`, `name`, `home`, `roster` `{[1]=ids,[2]=ids,[3]=ids,[4]=ids}`, `product`, `cash`, `relations` `{[other]=-100..100}`, `agenda` (`expand`/`money`/`revenge`/`hold`) | War when relation <= -60 |
| `Encounter` | `record_id`, `started_day`, `state`, `record_name`, `district_id`, `ally_ids[]` | Runtime-only ped handles kept outside state; allies by hate tier (Vengeful 1, Murderous 2) |
| `News queue / Newspapers` | queue entries `{district_id, day, headline, text}`; per-district paper `{district_id, name, day, articles[]}` | Published each day |
| `Chronicle entry` | `{day, kind, text, record_id}` | Bounded to 140 |

### Identity: record-first hybrid

- Records are durable; peds are ephemeral. Ambient peds become records when a qualifying witnessed deed happens (runtime: nearest ped's health drops); the record captures generated identity, model hash from `ENTITY::GET_ENTITY_MODEL`, district, faction of the district, a soldier slot and one kin/friend relation to an existing faction member.
- Encounters materialize a record: runtime spawns a fresh ped of the stored model (fallback `a_m_y_skater_01`) ~22 m behind the player via `NpcDirector.Director:spawn_async`, then orders `NpcDirector.set_combat_target(ped, player)`.
- Outcomes update the record; handles are never persisted.

### Grudge rules (defaults in `evi_data.luau`)

Deed hate before temper multiplier: insult +4, assault +10, robbery +12, vehicle theft +6, threaten +8, killing +20, kin killed +15, kindness -3, peace offer -15, payoff -25.

Temper multipliers (negative / positive): Hothead 1.25/0.75, Proud 1.15/0.85, Cold 0.95/0.80, Coward 0.85/1.00, Greedy 1.10/0.85, Loyal 0.90/1.25, Drifter 1.00/1.00. Cold does not cool (`cool_rate=0`); others cool 1 hate/day after a quiet day.

Tiers: Resentful >= 25, Vengeful >= 50, Murderous >= 75. Tier crossing adds a chronicle entry and queues a newspaper item. Hate is clamped 0..100.

### Death, propagation and succession

- `kill_record`: sets `dead`, removes from roster, clears active encounter/recruit, writes chronicle + news; schedules a next-day **street memorial** (`memorials[]`); each alive kin/friend relation gets a `kin_killed` deed scaled by relation strength (plus mourning chronicle/news); rivals get a chronicle mention; then `fill_faction_vacancy`: promotes top of rank r+1 into empty rank r (1..3), generates new Soldiers at rank 4, records promotions in chronicle/news.
- World seeds 8 factions × (Leader, Underboss, Captain, Soldier) = 32 records. Ambient adoption cap 16; hard record cap 64. Pruning removes lowest-hate/dead ambient records not active/recruited.

### Interrogation, burner messages, recruits

- `interrogate(id, question)`: `leader` (name + district), `stash` (product count + cash + home district), `plans` (crews with relation <= -40), `grudge` (last deed + tier + hate), `need` (need + goal + stress); sets `interrogated`, adds chronicle.
- `send_message(id, action)`: burner message with `peace` (peace_offer deed, hate capped at 24, truce_until_day = day+3), `threaten` (threaten deed, truce and paid-off state cleared), `payoff` (payoff deed, `paid_off=true`, truce +3).
- `recruit_record` / `release_recruit`: recruited removed from crew roster/encounters/recruits list and the vacated seat is filled by succession (promotion cascade, or a fresh seat if an edited save has a multi-seat gap); release restores alive with hate <= 10 and rejoins at Soldier rank.
- `adopt_ambient` prunes the lowest-hate ambient record at the cap, protecting the active encounter target and all squad allies, and refuses growth when nothing can be pruned.

### Gang hideouts and operations

- `World.new` seeds one hideout per crew home district (`hideout_<faction_id>`) with hidden `Data.HIDEOUT_NAMES`, `product` 25–45, `cash` 100–250, `guards` 2–4, `discovered=false`, `last_hit_day=0`.
- `reveal_hideout(id, day)` marks discovery and logs a chronicle entry.
- `hit_operation(id, day)` is allowed once per day (`already_hit_today`): loot = min(stock, cap, 50%) for product/cash (caps 25/150), subtracted from hideout and crew; applies a scaled Robbery deed to the crew leader; writes chronicle/news; event type `operation_hit`.
- `capture_hideout(id, new_faction_id, day)` transfers ownership, clears discovery, writes chronicle/news; event type `hideout_seized`. `faction_territory` counts owned hideouts ("turf").

### Encounters

Eligibility: `status == alive`, `hate >= 25`, `truce_until_day < day`, cooldown expired (`cooldowns[id] <= day` or nil), district matches (unless `allow_any`), no active encounter. Selection: highest `hate + tier_index*10`, tie lowest id. Mission flag or `encounters_enabled=false` blocks selection.

State machine (runtime): `Idle -> (auto every 5 s or debug action) -> begin_encounter -> spawn hook/default NpcDirector spawn_async -> handle known -> monitor ped alive, distance > 85 m for 4 s -> escaped, `vise.story.is_mission_active` -> aborted, timeout 120 s -> aborted, ped dead -> killed`; `_cleanup_encounter_actors` calls `Director:cleanup("delete")`.

Squads: `begin_encounter` fills `ally_ids` from living members of the target's crew (not the target) according to `Data.SQUAD_ALLY_BY_TIER` (Resentful 0, Vengeful 1, Murderous 2), preferring lower ranks. Runtime `_spawn_encounter_allies_if_needed` spawns each ally once the main nemesis handle exists through the optional `spawn_ally` hook or `_default_spawn_ally` on the same `NpcDirector` (same `TASK_COMBAT_PED` target), stores handles in `encounter_ally_handles`, plays the ambush voice context on each and clears them on cleanup.

Outcomes: `killed` (dead + succession), `survived` (scar added, +10 hate via assault deed, alive), `escaped` (+5 hate), `player_died` (+8 hate), `aborted` (no hate, cooldown 1 day; others 2 days). Unknown outcomes are rejected without clearing the active encounter. A world-side kill that clears the active encounter counts as resolved; runtime `_reconcile_encounter_state` cleans up cast/handles/prompt when the world ends an encounter on its own (debug kill, war skirmish, etc.). Async encounter/companion spawn callbacks are generation-tagged so late callbacks from an aborted spawn are ignored.

### Daily tick (`advance_day`)

1. Grudges of alive records with `last_deed_day < day - 1` cool by temper `cool_rate`.
2. Each crew gains product (1..4) and cash (10..35), capped, with agenda modifiers: `money` adds cash (20..50) and product (1..3); `hold` adds product (2..5); `expand`/`revenge` add product (1..3).
3. Crew pairs at war (relation <= -60) have a daily skirmish chance (45% base, 55% if either crew is `revenge`, 30% if both are `hold`): a random defender member is killed via `kill_record("faction_war")`, relation drops 5, war chronicle/news events; the aggressor may seize the defender's hideout (15% base, 45% `expand`, 25% `revenge`). Otherwise relation drifts toward 0. Non-war negative relations drift at 25% chance unless either crew is `hold`.
4. Each hideout gains product (0..2) and cash (5..20), plus +1 product if the owner's agenda is `hold`.
5. Street memorials whose day has arrived become chronicle/news/event entries (candlelight vigil).
6. `publish_newspapers`: newest queued items per district become article list (max 6) or a filler; stored under `newspapers[district_id]`.
7. `world.rng_state` updated deterministically.

## 3. Persistence

- **Codec:** `evi_codec.luau` writes line-oriented `EVIW2` text, schema 2 (META/STAT/FAC/FR/HIDEOUT/MEMORIAL/REC/DEED/REL/WOUND/CHR/NEWS/ART/CD/RECRUIT/ACTIVE lines with `|` separators and escapes). REC fields 31–33 are `need`, `stress`, `goal`; FAC fields 5/6/11 are `product`, `cash`, `agenda`; ACTIVE field 7 is comma-joined `ally_ids`. Legacy `EVIW1` saves (`CAMP`, `FUNERAL`, old field names) decode into schema 2 and re-encode as `EVIW2`. Chosen over JSON to stay within Luau's per-tick step budget.
- **Chunking (`evi_persist.luau`):** manifest at story-save blob name `enRAGE VI`: `EVI1|<chunk_count>|<total_len>|<checksum>`; chunks at `enRAGE VI 1..N`, each <= 3500 bytes, max 15 chunks (~52.5 KB) + manifest = 16 blob names (VISE's documented limit: 16 names, 4096 bytes each). djb2-style checksum and length verified on load.
- **Runtime saving:** first tick calls `_load_now`: tries `vise.gameui.save_get` -> `Persist.load`; a genuinely missing/`empty` blob (valid generation, `nil` payload) creates a fresh `World.new` and saves normally. If a blob exists but is unreadable/corrupt, `save_get` refuses (`unavailable`), returns VISE's `not_read` flag, or decoding fails, the runtime creates a fresh in-memory world but sets `save_readonly` (log `saved world unreadable (...); running read-only ...`), blocking auto-save and `flush_save()` so the old world is not overwritten; only explicit Reset world clears it (`world reset: save writes re-enabled`) and F8 shows `SAVE READ-ONLY`. `opts.gameui` can inject a fake gameui table for offline tests. Saves are debounced every 2 s while dirty (skipped while read-only); major actions mark dirty. A failed write retries on the next save interval and logs each distinct error once instead of every tick. If `vise.gameui` is unavailable, falls back to `vise.storage` key `enrage_vi_world_text`; a gameui write failure is reported rather than silently mirrored to storage, and if both are unavailable (offline test host), saves disable once with a log line. VISE increments the blob generation on every story-save load: `_poll_game`/`flush_save` poll the generation hook, and a change logs `story save changed (generation X -> Y): reloading world`, cleans up old-save actors, starts a 3 s settle, resets clock tracking, and reloads the new save's world (or enters read-only mode if that save's blob is unreadable).
- **Generation safety:** `save_set(name, generation, payload)` uses the generation returned by `save_get`. The runtime records it for the loaded world, polls it on `_poll_game`/`flush_save`, and on change reloads the newly loaded save's world; a read error / `not_read` leaves that load in read-only mode.

## 4. Runtime hooks (injectable for tests)

Default hooks: `log`, `pressed_debug` (F8), `get_player` (PLAYER_PED_ID + coords + heading radians), `get_hour` (CLOCK::GET_CLOCK_HOURS), `mission_active` (`vise.story.is_mission_active`), `game_busy` (composite mission/cutscene/screen-fade/player-dead/player-not-playing safety gate; on 1.0.2.1 `PLAYER::IS_PLAYER_CONTROL_ON` is an interaction-validity query and is not used for control state), `nearest_ped` (`PED::GET_CLOSEST_PED` with 16-byte out buffer), `ped_eligible` (reject player/non-human/mission-entity/vehicle peds), `ped_mission_entity` (`ENTITY::IS_ENTITY_A_MISSION_ENTITY`, used by the scripted-scene hold), `ped_in_combat` (`PED::IS_PED_IN_COMBAT`), `player_in_vehicle` (`PED::IS_PED_IN_ANY_VEHICLE`), `ped_model` (`ENTITY::GET_ENTITY_MODEL`), `ped_health` (`ENTITY::GET_ENTITY_HEALTH`), `ped_exists`, `ped_dead` (`PED::IS_PED_DEAD_OR_DYING` fallback `ENTITY::IS_ENTITY_DEAD`), `ped_coords`, `damaged_by_player` (`ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY`, `nil` when no live player handle so offline tests can use injected health drops). Runtime options allow overriding any hook plus `spawn_nemesis`, `load_saved_text`, `save_text`, `log`; calm windows are configured with `initial_settle_seconds` (production entry: 3 s), `settle_seconds` (2.5 s), `jump_settle_seconds` (4 s) and `story_scene_seconds` (900 s).

Polling: every 0.5 s `_poll_game` finishes/expires the settle timer, refreshes mission/busy state (entering busy calls `_enter_safety_pause`; leaving busy logs `safety gate: clear` and starts a 2.5 s settle), detects clock wrap (hour < last_hour-12 -> advance day), refreshes player/district, detects >200 m position jumps (`safety gate: world jump ...`, clears active encounter/cast/prompt/tracking while keeping companions, starts a 4 s settle), runs `_poll_scripted_scene` (holds while the nearest non-owned ped is a mission entity within 60 m, up to 15 min while it stays within 200 m; a newly detected scene also runs `_enter_safety_pause`), then `_poll_ambient` (nearest eligible ped within 35 m; capture health; player-attributed drop -> adopt + Assault; player-attributed death -> Killing; masked death of a known record kills it without adding a witnessed killing deed), `_poll_encounter` (deferred while any `_safety_hold()` is active or in a vehicle) and companion polling. `_safety_hold()` centralises the `mission`/`busy`/`story_scene`/`settling` holds used by prompts, hints, speech, name tags, adoption, spawning and phone/F4 actions. On entering a busy/story-scene state `_enter_safety_pause` aborts the active encounter, cleans our spawned cast and companions, removes the prompt, clears tracking and suppresses hints/speech/name tags; pending companion spawns block duplicate call actions and are invalidated by cleanup. See [safety-guardrails.md](safety-guardrails.md) and [rdr2-enrage-compatibility-notes.md](rdr2-enrage-compatibility-notes.md).

Phone ticks: `Runtime:tick` calls `Phone.poll(self, phone_emit_hook)` before `_process_actions()`, so queued `phone_kit.call` requests are handled inside the script tick; replies go out as `phone_kit.reply` (or a test-injected emit hook). `grudge.action` requests that queue a runtime action (`trigger_ambush`, `reset_world`) are processed by `_process_actions()` in the same tick.

## 5. UI

- `enrage_vi.luau` registers `vise.ui.on_hud(draw_overlay)` using `vise.ui.draw_rect`, `draw_text`, `viewport_size` in pcall. The HUD callback runs on the DX12 render thread where native hooks are unavailable, so `get_overlay_state()` is pure and reads the cached `display_hold` updated by `_poll_game` rather than calling `_safety_hold()` / native hooks.
- Name card: top center, 540 px wide, dark panel + red accent, title/subtitle + lines (temper+rank+faction, traits+quirk, district+trade+hate+tier, temper description, scars/status).
- Toasts: top-right stack up to 4, colored accent by kind (info/danger/warn), 5 s lifetime, max 6 queued.
- F8 debug panel: top-left, 700 px wide, `Presenter.debug_lines` (day/district, counts, mission/encounter state, top 8 nemeses, recruits, latest 4 chronicle lines).
- F4 VISE Menu -> Extensions & Custom Menus -> enRAGE VI: 23 actions via `menu_bridge` (`bridge:poll()` each tick).
- **GRUDGE phone app (primary UI, Tier B)**: `mod/phone_app/grudge/app.json` registers a single home-grid tile (`GRUDGE`, original 128x128 round pink-eye `icon.png`). While open, phone-kit 0.3.0 swaps a 690x1206 render target onto the phone entity, renders the HTML/CSS/JS page via WebView2, forwards D-pad/A/B and gives the screen back on close. The page is designed at 345x603 CSS px as a single-column phone UI: large tiles and type, one full-width row per action/stat, a single-row scrollable tab strip, `iFruit` status bar, pink header rule and compact footer. Tokens: background `#0b0c11`, surface `#1b1c25`, pink `#fd8ab4`, white focus ring. It calls Luau through `phone.call('grudge.*')`. Tabs: PULSE, TARGETS (dossier, messages, interrogation, recruit), CREWS (rosters + local hideout hit), WIRE (district paper, chronicle, vigils), ALLIES (call/dismiss), LAB (toggles + simulation).

## 6. Expanded build additions (GTA VI-native, offline-verified, in-game pending)

- **Gang hideouts & operations**: `World.new` seeds 8 crew hideouts (one per home district) with `product`, `cash`, `guards`, `discovered`, `last_hit_day`. `reveal_hideout`; `hit_operation` (once per day): loot = min(stock, caps 25/150, 50%) subtracted from hideout and crew, applies a scaled Robbery deed to the crew leader, chronicle + news; `capture_hideout` on a war-skirmish roll transfers ownership and clears discovery with news/chronicle; daily tick grows hideout product/cash. No camps, trains, stagecoaches or wagons.
- **Disguise**: `world.masked` toggled by `World.set_masked`/menu; `apply_hate_only` ignores deeds while `world.masked` or `deed.masked` is true unless `deed.unmasked == true`.
- **Trauma log / wounds**: `World.add_wound(record_id, cause, day)` creates deterministic part/kind/severity (`critical` at Murderous, `deep` at Vengeful, `graze` otherwise), capped at 8. Called automatically for Assault/Killing deeds (including Survived encounters) before death. `World.wound_summary` used by presenter/panel/log.
- **Routines**: `World.routine_for(record, hour)` returns deterministic `{period, spot, activity, district_id, district_name, text}` for morning (<12), afternoon (<18) and night; spots are urban district locations (docks, corner bar, motel, barbershop, marina, etc.).
- **Recruit in encounter**: `recruit_record` now clears a matching `active_encounter`, increments `encounters_resolved`, sets a 2-day cooldown, removes from roster, adds to `recruits`.
- **Codec**: `EVIW2` META has a 6th `masked` field; adds `HIDEOUT|...` lines for hideouts, `MEMORIAL|...` lines for street memorials and `WOUND|...` lines per record; `records[*].wounds` decoded; deterministic re-encode preserved. `EVIW1` legacy tags (`CAMP`, `FUNERAL`) decode into schema 2.
- **Runtime prompts**: `prompt_helpers` (via `Prompt.on(entity, text, 0,0,1.0)`) on the active nemesis within 8 m. Healthy -> `INTERROGATE <NAME>`; pressing cycles `leader -> stash -> plans -> grudge -> need` through `_interrogate_record`. Health <= 60 -> `SPARE & RECRUIT <NAME>`; pressing calls `World.recruit_record`, clears encounter actors and shows hint/toast/log. Prompt is removed on encounter cleanup/unload.
- **In-world name tags**: `debug_draw.text(handle, text, {lift=1.4})` draws `Name - Tier` over the active nemesis and `Name (Tier)` over tracked adopted records; toggled via menu (`name_tags_enabled`).
- **Recruit companions ("roll with you")**: `_call_recruit` spawns the first idle recruit via `NpcDirector.Director` near the player (separate `companion_cast`), then default `on_companion_spawned` joins the player's ped group using `PED::GET_PED_GROUP_INDEX` ("h->h"), `PED::SET_PED_AS_GROUP_MEMBER` ("h,h->"), `PED::SET_PED_CONFIG_FLAG` ("h,i32,b->", flag 222) and shares the player's relationship group hash. `_poll_companions` removes dead followers (`ped_alive`/`ped_dead` hooks); `_cleanup_companions` cleans up the director; reset/unload cleanup both. Vehicle entry and laid-up timers are future work.
- **Native hint box**: `game_ui.hint(title, body, 6)` via `show_hint` hook for encounter start/resolution, interrogation, spare/recruit, hideout hits, hierarchy/trauma/routine actions.
- **Reader panels**: runtime `panel = {title, lines, expires}` opened by local news/chronicle/crew hierarchy/trauma/routine actions; `get_overlay_state().panel` drawn by `enrage_vi.luau` bottom-left with wrapped news lines and highlighted headlines. Presenter adds `newspaper_lines` and `hierarchy_lines`.
- **Existing NPC voice reuse**: `evi_speech.luau` holds the VISE-confirmed default ambient context hashes (`greet`, `greet_friendly`, `taunt`, `thanks`, `bye`, `insult`, `cheer`), the interaction mapping (`encounter_start -> taunt`, `assault_victim -> insult`, `interrogate -> taunt`, `spare_recruit -> thanks`, `recruit_spawn -> greet_friendly`, `kindness/peace -> thanks`, `threaten/survivor -> taunt`) and `build_request(context_hash, force_id, variation)` for the 0x48-byte `PLAY_PED_AMBIENT_SPEECH_NATIVE` request. Runtime default hook `play_speech` calls `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` (`h,buf->b`) with a fresh force id per call; `_speak(ped, kind)` is invoked on ambush spawn, ambient assault, interrogation presses/actions, spare/recruit, companion spawn, kindness/payoff/peace/threaten messages and survival/escape/player-death outcomes. Toggle via F4 action `toggle_speech`; debug line shows `Speech: on/off`; logs `speech: <kind> -> <context>`. Missing contexts fall back to our hint/toast/subtitle text. Details/scoping for local voice generation in `docs/voice-acting.md`.
- **Menu**: 23 actions on the F4 VISE page (added toggle mask, show trauma/X-ray, locate, hit gang hideout, call recruit, dismiss companions, toggle name tags, show hierarchy, toggle speech).
- **Depth pass + GTA VI-native adaptation**: per-record `need`/`stress`/`goal` (stress +floor(delta/2) on hostile deeds, −5 on kindness; `need` question in `interrogate`; record card line); crew `agenda` (`expand`/`money`/`revenge`/`hold`) with daily growth bonuses, strike/seizure chance modifiers and hideout stock bonus; `World.declare_war` + initial war chronicle/news; **street memorials** scheduled next day on every death and processed by `advance_day` (candlelight vigil chronicle/news/event); `faction_territory` ("turf") and agenda shown in hierarchy/crew lines; `begin_encounter` fills `ally_ids` by tier (`SQUAD_ALLY_BY_TIER`: Vengeful 1, Murderous 2) from living crew members. Runtime `_spawn_encounter_allies_if_needed` spawns each ally via `spawn_ally` hook or `_default_spawn_ally` on the encounter's `NpcDirector` (same combat target, cleanup by `Director:cleanup`), stores handles in `encounter_ally_handles`, speaks the ambush context on each, logs and clears on encounter cleanup. Vocabulary and fields: hideouts -> `product`/`cash`/`guards`; messages -> `send_message`; street memorials -> `memorials`; no camps, telegraphs, funerals or frontier mechanics.
- **GRUDGE phone app (Tier B)**: `evi_phone.luau` provides `Phone.pulse/targets/target_detail/crews/wire/allies/settings/action/handle_call/receive/attach/detach/poll`. `Phone.attach` listens to `phone_kit.call`; calls queue in `runtime.phone_inbox` (max 64) and are answered on the tick. Runtime refactor adds shared helpers `_send_message_to`, `_recruit_record_target`, `_hit_hideout`, `_toggle_mask`, `_toggle_speech`, `_toggle_name_tags`, `_toggle_debug`, optional record-id `_call_recruit`; the F4 menu and GRUDGE app use the same helpers. Phone-kit 0.3.0 is installed into VODKA by `scripts/install-phone-kit.ps1` (SHA-256 verified); `scripts/install-to-vodka.ps1` copies the app to `Vodka\scripts\phone_kit\apps\grudge\`. Not yet included: GPS map destination, callable contacts/native call screen, stock WhatUp/reminder/feed writes.
- **Tests**: now 58 across 24 files including `safety_guardrails` (busy gate, ambient eligibility, damage attribution, vehicle/phone action guards, masked death), `safety_calm` (load/post-busy settle, scripted-scene hold and mid-encounter scene pause, HUD cache, fast-travel jump cleanup, read-only save fail-safe, refused-vs-empty gameui reads, gameui write generation) and `world_budget_stress` (worst-case save budget), all offline with VISE Mod Test Kit; `scripts/validate-safety.ps1` enforces the 29-native allowlist, pure-core boundaries, save blob budget, phone input patch allowlist, required safety/calm markers and production entry calm options, and runs from both `run-tests.ps1` and `package.ps1`. Full GTA VI-native gap status in `docs/gap-analysis.md`; safety design in `docs/safety-guardrails.md`; RDR2 enRAGE compatibility findings in `docs/rdr2-enrage-compatibility-notes.md`.

## 7. Failure handling

- All native calls via `native_call`/pcall; failed calls return false and are treated as unavailable (e.g. player missing -> skip polling).
- Busy gate (mission/cutscene/fade/player dead/player not playing) pauses all spawns, target actions, ambient adoption, native hints, speech and name tags; active encounter, cast and companions are cleaned up, prompt removed, and behavior resumes on `safety gate: clear` followed by a 2.5 s settle. Load grace (3 s), fast-travel jump cleanup + 4 s settle (companions kept) and a best-effort 15 min scripted-scene/random-event hold share the same `_safety_hold()` surface; an unreadable existing save switches the runtime to read-only until explicit Reset world.
- External/non-player damage or death is rejected by `HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY` attribution (health-drop fallback only when no native signal exists); mission-entity/vehicle/own actors are never adopted.
- Encounter spawn failure/timeout -> abort cleanly, short cooldown, record kept; stale async callbacks are ignored by generation token.
- Director cleanup on resolution/reload/remove (`Runtime:cleanup` calls `_cleanup_encounter_actors`, flushes dirty world except `"shutdown"`).
- Decoded saves sanitise `next_id` above the highest existing record id and ignore malformed interrogation data instead of crashing.
- GRUDGE phone `hit_operation` only accepts the hideout in the current district, and stale async tab/detail loads cannot overwrite newer views.
- Save failure logs and retries; offline host without backend disables further save attempts after one log.
- Phone requests are pcall-wrapped; handler errors become `{id, ok=false, v="..."}` replies so the page never hangs on a bad call. If phone-kit/WebView2/phone-kit event transport is unavailable, the bridge stays detached, the app shows a waiting state, and the F4/F8 UI remains functional.
- `enrage_vi.luau` wraps `runtime.tick` in pcall and logs tick errors.
