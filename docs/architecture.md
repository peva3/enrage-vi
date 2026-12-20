# Architecture

> Implemented architecture of the enRAGE VI proof of concept (2026-12-19). The pure core has no VISE/game calls; the runtime adapter owns all native, UI and persistence side effects.

## 1. Layers and modules

```
enrage_vi.luau (entry)          F8 HUD overlay (name card, toasts, debug panel), tick + unload wiring
  |
evi_runtime.luau                adapter + hooks: ped tracking, ambush spawn, day rollover, menu, saves
  |-- evi_presenter.luau        cards, toasts, newspaper/chronicle/debug/faction text (pure)
  |-- evi_persist.luau          chunked save/load with manifest + checksum (pure, injected API)
  |-- evi_speech.luau           existing ambient voice contexts + 0x48-byte speech request builder (pure)
  |-- evi_world.luau            domain core: records, grudges, factions, relations, encounters... (pure)
        |-- evi_data.luau       authored content and tuning
        |-- evi_rng.luau        deterministic Park-Miller RNG
        |-- evi_codec.luau      compact EVIW1 world codec (encode/decode)
  (evi_json.luau is a small JSON helper kept for tests/tooling; world persistence uses EVIW1)
```

**Rule:** `evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_persist`, `evi_presenter` never touch `vise` or natives. `evi_runtime` wraps every native call in `pcall`, exposes injectable `hooks` for offline tests, and uses VISE's built-in `npc_director`, `world_nav` and `menu_bridge` libraries from `scripts/lib/`.

## 2. Domain model

| Type | Fields | Notes |
| --- | --- | --- |
| `WorldState` | `schema_version=1`, `rng_state`, `day`, `next_id`, `record_order`, `records`, `faction_order`, `factions`, `newspapers`, `chronicle`, `news_queue`, `active_encounter`, `cooldowns`, `recruits`, `stats` | One world per story save |
| `NemesisRecord` | `id`, `name`, `temper`, `traits[2]`, `quirk`, `trade`, `faith`, `family`, `backstory[2]`, `faction_id`, `rank` 1..4, `hate` 0..100, `status` (`alive`/`dead`/`recruited`), `scars[]`, `wounds[]` (`part`, `severity`, `kind`, `day`, `cause`), `district_id`, `source` (`faction`/`ambient`), `model`, day counters (`first_day`, `last_day`, `last_deed_day`, `truce_until_day`, `recruited_day`, `death_day`, `promoted_day`), `paid_off`, `interrogated`, `deeds[]`, `relations[]` | Tier is derived from `hate`; handles are never stored; routines are derived deterministically |
| `Camp` | `id`, `name`, `faction_id`, `district_id`, `supplies`, `treasury`, `defenders`, `discovered`, `last_raid_day` | One per faction home district; changes owner on war capture |
| `WorldState` extras | `masked` (bool), `camps`, `camp_order` | Encoded in `EVIW1` META/CAMP/WOUND lines |
| `Relation` | `id`, `kind` (`kin`/`friend`/`rival`), `strength` 0..1 | Symmetric; created at world seed and ambient adoption |
| `Faction` | `id`, `name`, `home`, `roster` `{[1]=ids,[2]=ids,[3]=ids,[4]=ids}`, `supplies`, `treasury`, `relations` `{[other]=-100..100}` | War when relation <= -60 |
| `Encounter` | `record_id`, `started_day`, `state`, `record_name`, `district_id` | Runtime-only ped handle kept outside state |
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

- `kill_record`: sets `dead`, removes from roster, clears active encounter/recruit, writes chronicle + news; each alive kin/friend relation gets a `kin_killed` deed scaled by relation strength (plus mourning chronicle/news); rivals get a chronicle mention; then `fill_faction_vacancy`: promotes top of rank r+1 into empty rank r (1..3), generates new Soldiers at rank 4, records promotions in chronicle/news.
- World seeds 8 factions × (Leader, Underboss, Captain, Soldier) = 32 records. Ambient adoption cap 16; hard record cap 64. Pruning removes lowest-hate/dead ambient records not active/recruited.

### Interrogation, telegraphs, recruits

- `interrogate(id, question)`: `leader` (name + district), `supplies` (crate count + treasury + home district), `plans` (factions with relation <= -40), `grudge` (last deed + tier + hate); sets `interrogated`, adds chronicle.
- `send_telegraph(id, action)`: `peace` (peace_offer deed, hate capped at 24, truce_until_day = day+3), `threaten` (threaten deed, truce cleared), `payoff` (payoff deed, `paid_off=true`, truce +3).
- `recruit_record` / `release_recruit`: recruited removed from faction roster/encounters/recruits list; release restores alive with hate <= 10 and roster slot.

### Encounters

Eligibility: `status == alive`, `hate >= 25`, `truce_until_day < day`, cooldown expired (`cooldowns[id] <= day` or nil), district matches (unless `allow_any`), no active encounter. Selection: highest `hate + tier_index*10`, tie lowest id. Mission flag or `encounters_enabled=false` blocks selection.

State machine (runtime): `Idle -> (auto every 5 s or debug action) -> begin_encounter -> spawn hook/default NpcDirector spawn_async -> handle known -> monitor ped alive, distance > 85 m for 4 s -> escaped, `vise.story.is_mission_active` -> aborted, timeout 120 s -> aborted, ped dead -> killed`; `_cleanup_encounter_actors` calls `Director:cleanup("delete")`.

Outcomes: `killed` (dead + succession), `survived` (scar added, +10 hate via assault deed, alive), `escaped` (+5 hate), `player_died` (+8 hate), `aborted` (no hate, cooldown 1 day; others 2 days).

### Daily tick (`advance_day`)

1. Grudges of alive records with `last_deed_day < day - 1` cool by temper `cool_rate`.
2. Each faction gains supplies (1..4) and treasury (10..35), capped.
3. Faction pairs at war (relation <= -60) have a 45% daily skirmish chance: random member of the defender is killed via `kill_record("faction_war")`, relation drops 5, war chronicle/news events; otherwise relation drifts toward 0. Non-war negative/positive relations drift toward 0 at 25% chance.
4. `publish_newspapers`: newest queued items per district become article list (max 6) or a filler; stored under `newspapers[district_id]`.
5. `world.rng_state` updated deterministically.

## 3. Persistence

- **Codec:** `evi_codec.luau` writes line-oriented `EVIW1` text (META/STAT/FAC/FR/REC/DEED/REL/CHR/NEWS/ART/CD/RECRUIT/ACTIVE lines with `|` separators and escapes). Chosen over JSON to stay within Luau's per-tick step budget.
- **Chunking (`evi_persist.luau`):** manifest at story-save blob name `enRAGE VI`: `EVI1|<chunk_count>|<total_len>|<checksum>`; chunks at `enRAGE VI 1..N`, each <= 3500 bytes, max 15 chunks (~52.5 KB) + manifest = 16 blob names (VISE's documented limit: 16 names, 4096 bytes each). djb2-style checksum and length verified on load.
- **Runtime saving:** first tick calls `_load_now`: tries `vise.gameui.save_get` -> `Persist.load`; on missing blob creates `World.new`; uncacheable/failed read logs and starts fresh. Saves debounced every 2 s while dirty; major actions mark dirty. If `vise.gameui` is unavailable, falls back to `vise.storage` key `enrage_vi_world_text`; if both unavailable (offline test host), disables saves once with a log line.
- **Generation safety:** `save_set(name, generation, payload)` uses the generation returned by `save_get` (captured on first read).

## 4. Runtime hooks (injectable for tests)

Default hooks: `log`, `pressed_debug` (F8), `get_player` (PLAYER_PED_ID + coords + heading radians), `get_hour` (CLOCK::GET_CLOCK_HOURS), `mission_active` (`vise.story.is_mission_active`), `nearest_ped` (`PED::GET_CLOSEST_PED` with 16-byte out buffer), `ped_model` (`ENTITY::GET_ENTITY_MODEL`), `ped_health` (`ENTITY::GET_ENTITY_HEALTH`), `ped_exists`, `ped_dead` (`PED::IS_PED_DEAD_OR_DYING` fallback `ENTITY::IS_ENTITY_DEAD`), `ped_coords`, `damaged_by_player` (health-drop tracking primary; hook advisory). Runtime options allow overriding any hook plus `spawn_nemesis`, `load_saved_text`, `save_text`, `log`.

Polling: every 0.5 s `_poll_game` refreshes mission state, detects clock wrap (hour < last_hour-12 -> advance day), refreshes player/district, runs `_poll_ambient` (nearest ped within 35 m; capture health; drop -> adopt + Assault; dead -> Killing) and `_poll_encounter`.

## 5. UI

- `enrage_vi.luau` registers `vise.ui.on_hud(draw_overlay)` using `vise.ui.draw_rect`, `draw_text`, `viewport_size` in pcall.
- Name card: top center, 540 px wide, dark panel + red accent, title/subtitle + lines (temper+rank+faction, traits+quirk, district+trade+hate+tier, temper description, scars/status).
- Toasts: top-right stack up to 4, colored accent by kind (info/danger/warn), 5 s lifetime, max 6 queued.
- F8 debug panel: top-left, 700 px wide, `Presenter.debug_lines` (day/district, counts, mission/encounter state, top 8 nemeses, recruits, latest 4 chronicle lines).
- F4 VISE Menu -> Extensions & Custom Menus -> enRAGE VI: 14 actions via `menu_bridge` (`bridge:poll()` each tick).

## 6. Expanded build additions (offline-verified, in-game pending)

- **Camps / holdings**: `World.new` seeds 8 camps (one per faction home) with supplies, treasury, defenders, `discovered`, `last_raid_day`. `reveal_camp`; `raid_camp` (once per day): loot = min(stock, cap, 50%) subtracted from camp and faction, applies a scaled Robbery deed to the faction leader, chronicle + news; `capture_camp` on a 25% war-skirmish roll transfers ownership and clears discovery with news/chronicle. Daily tick grows camp supplies/treasury.
- **Disguise**: `world.masked` toggled by `World.set_masked`/menu; `apply_hate_only` ignores deeds while `world.masked` or `deed.masked` is true unless `deed.unmasked == true`.
- **X-ray / wounds**: `World.add_wound(record_id, cause, day)` creates deterministic part/kind/severity (`critical` at Murderous, `deep` at Vengeful, `graze` otherwise), capped at 8. Called automatically for Assault/Killing deeds (including Survived encounters) before death. `World.wound_summary` used by presenter/panel/log.
- **Routines**: `World.routine_for(record, hour)` returns deterministic `{period, spot, activity, district_id, district_name, text}` for morning (<12), afternoon (<18) and night.
- **Recruit in encounter**: `recruit_record` now clears a matching `active_encounter`, increments `encounters_resolved`, sets a 2-day cooldown, removes from roster, adds to `recruits`.
- **Codec**: `EVIW1` META has a 6th `masked` field; adds `CAMP|...` lines for camps and `WOUND|...` lines per record; `records[*].wounds` decoded; deterministic re-encode preserved.
- **Runtime prompts**: `prompt_helpers` (via `Prompt.on(entity, text, 0,0,1.0)`) on the active nemesis within 8 m. Healthy -> `INTERROGATE <NAME>`; pressing cycles `leader -> supplies -> plans -> grudge` through `_interrogate_record`. Health <= 60 -> `SPARE & RECRUIT <NAME>`; pressing calls `World.recruit_record`, clears encounter actors and shows hint/toast/log. Prompt is removed on encounter cleanup/unload.
- **In-world name tags**: `debug_draw.text(handle, text, {lift=1.4})` draws `Name - Tier` over the active nemesis and `Name (Tier)` over tracked adopted records; toggled via menu (`name_tags_enabled`).
- **Recruit companions**: `_call_recruit` spawns the first idle recruit via `NpcDirector.Director` near the player (separate `companion_cast`), then default `on_companion_spawned` joins the player's ped group using `PED::GET_PED_GROUP_INDEX` ("h->h"), `PED::SET_PED_AS_GROUP_MEMBER` ("h,h->"), `PED::SET_PED_CONFIG_FLAG` ("h,i32,b->", flag 222) and shares the player's relationship group hash. `_poll_companions` removes dead followers (`ped_alive`/`ped_dead` hooks); `_dismiss_companions` cleans up the director; reset/unload cleanup both.
- **Native hint box**: `game_ui.hint(title, body, 6)` via `show_hint` hook for encounter start/resolution, interrogation, spare/recruit, camp raids, hierarchy/x-ray/routine actions.
- **Reader panels**: runtime `panel = {title, lines, expires}` opened by newspaper/chronicle/faction hierarchy/X-ray/routine actions; `get_overlay_state().panel` drawn by `enrage_vi.luau` bottom-left with wrapped newspaper lines and highlighted headlines. Presenter adds `newspaper_lines` and `hierarchy_lines`.
- **Existing NPC voice reuse**: `evi_speech.luau` holds the VISE-confirmed default ambient context hashes (`greet`, `greet_friendly`, `taunt`, `thanks`, `bye`, `insult`, `cheer`), the interaction mapping (`encounter_start -> taunt`, `assault_victim -> insult`, `interrogate -> taunt`, `spare_recruit -> thanks`, `recruit_spawn -> greet_friendly`, `kindness/peace -> thanks`, `threaten/survivor -> taunt`) and `build_request(context_hash, force_id, variation)` for the 0x48-byte `PLAY_PED_AMBIENT_SPEECH_NATIVE` request. Runtime default hook `play_speech` calls `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` (`h,buf->b`) with a fresh force id per call; `_speak(ped, kind)` is invoked on ambush spawn, ambient assault, interrogation presses/actions, spare/recruit, companion spawn, kindness/payoff/peace/threaten telegraphs and survival/escape/player-death outcomes. Toggle via F4 action `toggle_speech`; debug line shows `Speech: on/off`; logs `speech: <kind> -> <context>`. Missing contexts fall back to our hint/toast/subtitle text. Details/scoping for local voice generation in `docs/voice-acting.md`.
- **Menu**: 23 actions on the F4 VISE page (added toggle mask, show x-ray, locate, raid camp, call recruit, dismiss companions, toggle name tags, show hierarchy, toggle speech).
- **Depth pass**: per-record `need`/`stress`/`goal` (stress +floor(delta/2) on hostile deeds, −5 on kindness; new `need` question in `interrogate`; record card line); faction `agenda` (`expand`/`money`/`revenge`/`hold`) with daily growth bonuses, strike/capture chance modifiers and camp stock bonus; `World.declare_war` + initial war chronicle/news; `funerals` scheduled next day on every death and processed by `advance_day` (chronicle/news/event); `faction_territory` and agenda shown in hierarchy/faction lines; `begin_encounter` fills `ally_ids` by tier (`SQUAD_ALLY_BY_TIER`: Vengeful 1, Murderous 2) from living faction members. Runtime `_spawn_encounter_allies_if_needed` spawns each ally via `spawn_ally` hook or `_default_spawn_ally` on the encounter's `NpcDirector` (same combat target, cleanup by `Director:cleanup`), stores handles in `encounter_ally_handles`, speaks the ambush context on each, logs and clears on encounter cleanup. Codec: REC fields 31–33 (`need`, `stress`, `goal`), FAC field 11 (`agenda`), `FUNERAL|...` lines, `ACTIVE` field 7 (comma-joined `ally_ids`).
- **Tests**: now 36 across 18 files (new `core_expanded`, `runtime_prompts`, `runtime_companions`, `world_roundtrip_expanded`, `speech`, `runtime_speech`, `core_depth`, `world_roundtrip_depth`, `runtime_squad`), all offline with VISE Mod Test Kit. Full gap status in `docs/gap-analysis.md`.

## 7. Failure handling

- All native calls via `native_call`/pcall; failed calls return false and are treated as unavailable (e.g. player missing -> skip polling).
- Encounter spawn failure/timeout -> abort cleanly, short cooldown, record kept.
- Director cleanup on resolution/reload/remove (`Runtime:cleanup` calls `_cleanup_encounter_actors`, flushes dirty world except `"shutdown"`).
- Save failure logs and retries; offline host without backend disables further save attempts after one log.
- `enrage_vi.luau` wraps `runtime.tick` in pcall and logs tick errors.
