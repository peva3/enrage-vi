# Architecture (Strawman)

> Status: strawman for scoping. Depends on confirmation of `SCOPE.md` D2–D11 and on Spike 0 results. Keep the pure domain core free of game-native calls so it can be unit-tested offline.

## 1. Layers

```
+--------------------------------------------------------------+
| Presentation (VISE overlay/UI)                               |
|  NameCard queue | Notifications | Debug menu (F8) | Log      |
+--------------------------------------------------------------+
| Encounter Director                                           |
|  eligibility -> spawn -> approach/combat -> resolve -> cooldown |
+--------------------------------------------------------------+
| Domain Core (pure Luau, no native calls)                     |
|  WorldState | NemesisRecord | Grudge rules | Deeds | RNG     |
|  Relation graph | Death propagation | Name/temper generator  |
+--------------------------------------------------------------+
| Runtime Adapter (native calls + persistence + UI backend)    |
|  peds/tasks/relationships/damage/mission state/save_get-set  |
+--------------------------------------------------------------+
| VISE + VODKA + GTA VI build 1.0.2.1                          |
+--------------------------------------------------------------+
```

**Rule:** the Domain Core receives plain data (deed events, tick time, RNG draws) and returns decisions (updated state, spawn requests, UI events). It never calls a native. The Runtime Adapter owns every native call and every save/UI side effect. This is what makes offline tests possible and what lets hot paths move to C++ later without rewriting the rules.

## 2. Domain model (v1)

| Type | Fields (draft) | Notes |
| --- | --- | --- |
| `WorldState` | `schema_version`, `records: {[id]: NemesisRecord}`, `relations: {[id]: {[otherId]: Relation}}`, `chronicle: ChronicleEntry[]`, `active_encounter`, `cooldowns`, `next_id`, `rng_state`, `created_day`, `updated_day` | One `WorldState` per story save |
| `NemesisRecord` | `id`, `name`, `temper`, `traits[2]`, `faction_id`, `hate` (0–100), `status` (`alive`/`dead`), `scars[]`, `source` (`ambient`/`spawned`), `look` (`model`, `district`, optional fingerprint), `first_deed_day`, `last_seen_day`, `deeds[]` (bounded log), `relations[]` | Tier is derived from `hate`, not stored |
| `Relation` | `other_id`, `kind` (`kin`/`friend`/`rival`), `strength` (0–1) | Used for death propagation and later social features |
| `Deed` | `kind`, `target_id`, `witnessed` (bool), `weight` (config), `game_day`, `location_tag` | e.g. `Assault`, `Robbery`, `VehicleTheft`, `Killing`, `KinKilled`, `Kindness` |
| `Encounter` | `record_id`, `state`, `started_at`, `ped_handle` (runtime only, never persisted), `ally_used`, `outcome` (`pending`/`survived`/`killed`/`escaped`/`aborted`) | Runtime-only while active; history summary persisted in `chronicle` |
| `ChronicleEntry` | `game_day`, `kind`, `record_id`, `summary` | Bounded ring buffer in v1; display later |
| `Config` | Temper table, hate weights per deed, tier thresholds, cooldown days, ambush radius, squad sizes, suppression radius | Authored data, overridable in tests |

### 2.1 Identity model (record-first hybrid)

- **Records are durable; peds are ephemeral.** A `NemesisRecord.id` is assigned at creation and never changes. Ped handles are held only by the active encounter and are never persisted.
- **Creating a record (ambient adoption):** when a qualifying witnessed deed happens to an ambient ped (direct victim, or a nearby witness for certain deeds), the adapter captures the ped's model/look, district and coarse fingerprint, creates a record, and stores it. For v1 the newly created record is a target for later encounters; the original ambient ped is not modified beyond the normal game reaction.
- **Materializing a record:** when the Encounter Director selects a record, the adapter spawns a fresh ped of the stored model in the record's district (off-screen), applies relationship groups, and binds it to the encounter. If the model or spawn fails, the encounter aborts cleanly and is logged; the record remains intact.
- **Outcome recording:** when the encounter resolves (nemesis dies, player escapes, player dies, mission starts, cleanup timeout), the adapter reports the outcome and the core updates the record.

## 3. Grudge rules (v1 defaults, tunable)

| Deed | Hate delta | Tier contribution | Notes |
| --- | --- | --- | --- |
| Assault (player damages ped) | +10 | victim becomes candidate | Detected from damage events in the adapter |
| Robbery / hold-up | +12 | candidate | Only if GTA VI exposes a reliable signal; otherwise drop from v1 |
| Vehicle theft from victim | +6 | candidate | Deferred unless a reliable signal exists |
| Killing | +20 to victim before death; death propagation | — | Victim record marked dead; relation inherits 50% of victim's hate (rounded) |
| Kin/associate killed | +15 × relation strength | candidate | Only one relation in v1 |
| Insult/taunt | +4 | candidate | Optional; requires verifying interaction events |
| Kindness/greeting | −3 | — | Floor 0 |

- **Tiers:** Resentful 25–49, Vengeful 50–74, Murderous 75–100. A record below 25 exists but is not eligible for an encounter.
- **Invariants:**
  - `0 <= hate <= 100` at all times.
  - A `dead` record is never selected for an encounter and never gains hate.
  - Deeds with `witnessed = false` do not create/alter records.
  - One active encounter at a time.
  - Active encounters are aborted if a story mission starts.
  - Every state mutation is expressed as a core function returning a new state plus UI events — no hidden mutation from the adapter.
  - RNG is seeded and stored in `WorldState`; replaying the same events and tick inputs yields the same state.

## 4. Core loop

Each game tick (throttled by adapter):

1. Adapter collects events since last tick: damage dealt by player, deaths, mission state, player position/district, elapsed game time.
2. Core applies deed transitions; records are created/escalated/dead as needed; UI events emitted (notification when tier changes, chronicle entries).
3. Encounter Director evaluates eligibility (if idle) or advances the active encounter (if running).
4. Adapter executes requested side effects: spawn ped, assign tasks/relationship groups, clean up peds, redraw overlay.
5. On state change, adapter schedules a debounced save (`save_set`).

## 5. Encounter Director state machine

```
Idle
  | every N seconds, if not in mission, player on foot/in vehicle allowed,
  | no recent encounter, candidate(s) exist in current district, cooldown elapsed
  v
Eligible -> Select highest-priority record (hate tier, proximity weight, recency)
  v
Spawning -> request off-screen spawn point near player; spawn ped (+ optional ally)
  |        apply relationship group hostile to player; verify ped valid
  v
Approaching -> TASK_GO_TO_ENTITY / aim+go while enemy relationship drives hostility;
  |            show name card once when first in view
  v
Fighting -> TASK_COMBAT_PED; monitor health/damage
  |  nemesis dies            -> resolve("killed")   -> status dead, propagate to relation, chronicle
  |  player escapes (dist > X for T seconds) -> resolve("escaped") -> hate +5, cooldown, chronicle
  |  player dies             -> resolve("player_died") -> hate +10, cooldown, chronicle
  |  mission starts/timeout/nemesis invalid -> resolve("aborted") -> no penalty, short cooldown, cleanup
  v
Cooldown -> store cooldown day; clean up any remaining peds; back to Idle
```

A minimal **resolution** for a "survived" state: if the game supports reviving/knocking out the nemesis reliably (Spike 0 P6) and the player leaves, the record gets `survived` with a scar flag and +10 hate instead of death. If that proves unreliable, the POC uses only `killed`/`escaped`/`aborted`.

## 6. Persistence

- **Primary:** VISE per-save blob (Luau `save_get` / `save_set`) under a single key such as `enrage_vi.world`; value is the serialized `WorldState` (JSON string or table as supported). `schema_version` is mandatory; load function migrates or refuses unknown newer versions and logs.
- **Writes:** debounced (e.g. no more than once every few seconds, and immediately on major events such as death). Never block the tick on I/O; Spike 0 confirms whether VISE writes are synchronous.
- **Debug export/import:** optional JSON file under the mod folder for inspection and test fixtures. No game save files are read or written by the mod.
- **Save identity:** if blobs prove to be global rather than per-save in practice, fall back to files named by a save fingerprint (e.g. protagonist + chapter + playtime/in-game day + a stored random world id once written). Spike 0 P7 tests the real behavior.

## 7. Runtime adapter — native candidates to validate

From the 1.0.2.1 VISE native catalog; every item is unverified until Spike 0 passes.

| Need | Candidate natives / APIs |
| --- | --- |
| Nearby peds | `PED::GET_PED_*` family, game pools; VISE helpers if provided |
| Spawn / cleanup | `PED::_CREATE_PED_WITH_FLAGS` / `_CREATE_PED_VARIANT`, model request/release, `ENTITY::SET_ENTITY_AS_MISSION_ENTITY`, `STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED`, `PED::SET_PED_AS_NO_LONGER_NEEDED` |
| Hostility groups | `PED::ADD_RELATIONSHIP_GROUP`, `SET_RELATIONSHIP_BETWEEN_GROUPS`, `SET_PED_RELATIONSHIP_GROUP_HASH`, `GET_RELATIONSHIP_BETWEEN_PEDS` |
| Approach / combat | `TASK::TASK_GO_TO_ENTITY_WHILE_AIMING_AT_ENTITY`, `TASK_COMBAT_PED`, `TASK_COMBAT_HATED_TARGETS`, `TASK_WANDER_STANDARD` |
| Behaviour tuning | `PED::SET_PED_COMBAT_ATTRIBUTES`, `SET_PED_COMBAT_ABILITY`, `SET_PED_ACCURACY`, `SET_BLOCKING_OF_NON_TEMPORARY_EVENTS`, `SET_PED_FLEE_ATTRIBUTES` |
| Damage / death | `ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY_RECENTLY`, `HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED`, `PED::IS_PED_DEAD_OR_DYING`, `GET_PED_BONE_COORDS`, `PED::RESURRECT_PED` / `REVIVE_INJURED_PED` (spike only) |
| Mission state | VISE `vise.story.*` / `mission_flow` helpers; verify against an active mission |
| UI | VISE overlay / UI kit: draw text/rects, notifications, menu page for debug; F8 toggle |
| Persistence | `save_get` / `save_set`; `vise.storage`; own-folder files |
| Logging | VISE log API / mod-folder log file with `[evi]` prefix |

## 8. Planned file layout (pending VISE scaffold from Spike 0)

```
enrage-vi/
  README.md
  SCOPE.md
  TODO.md
  PROJECT.md
  docs/
    architecture.md
    native-spike-plan.md
    spike-0-report.md          (after Spike 0)
    adr/
      0001-vise-luau-first.md
      0002-record-first-npc-identity.md
  src/                          (exact layout set by `vise-manage new-mod --lang luau`)
    core/                       pure domain: records, grudge, encounter selection, names, serialize
    adapters/                   native access, persistence, overlay backend
    ui/                         name card, notifications, debug menu
    data/                       authored JSON/Luau tables (tempers, names, traits, deeds, factions)
  tests/                        offline unit tests + fixtures
```

## 9. Failure handling

- Every native call path is wrapped by the adapter so a failing native is logged with its name and the feature depending on it disables itself rather than killing the tick.
- Encounter spawn failure -> abort and short cooldown; never delete the record.
- Save failure -> log and retry next debounce; never partially overwrite the previous blob.
- Panic/debug key in the debug menu: despawn active encounter peds and clear `active_encounter` without altering records.
- Feature flags in config: `encounters_enabled`, `ambient_adoption_enabled`, `debug_overlay_enabled`.

## 10. Open architectural questions (resolve during Spike 0 or scoping)

1. Exact VISE Luau module layout, entry point, `save_get`/`save_set` semantics (global vs per-save, value type, size limits).
2. Whether VISE's `npc_director` / `spawn_hooks` libraries already provide reliable ped spawning and mission gating we should use instead of raw natives.
3. Reliable signals for robbery/hold-up/insult; if absent, v1 uses assault + killing only.
4. Whether "survived with scar" is achievable via revive/knockout natives or should be deferred until after the POC.
5. Overlay drawing capabilities in VISE Luau (text, fonts, images, layout) and the cheapest way to render a name card attractively.
