# SCOPE — enRAGE VI (working title)

> Status: **draft for confirmation**, 2026-12-19. Pure proof of concept. Licensing, public-release and other legal matters are deliberately not part of this scope and will be handled before any public release.

## Goal

Prove that a GTA VI story-mode mod running under VODKA can create persistent, named NPCs who remember how the player treated them, escalate from grudges into revenge encounters, and survive save/reload — with the simulation visible in-game through a small UI.

## Non-goals (v1 proof of concept)

- Multiplayer, online, co-op or any network feature.
- Editing game archives, models, textures or other assets. Script + data + overlay UI only.
- LLM dialogue, text-to-speech, voice cloning or external AI services.
- Full faction war simulation, territory control, camps, economy, supply lines.
- Interrogation, telegrams, newspapers, recruits/companions, romance or pen pals.
- Custom animations, custom skeletal meshes, custom voices or lip sync.
- Controller-first UX, localisation, settings screens for end users.
- Mod manager, launcher, installer, public package or marketplace listing.
- Changes to story missions, story characters or the main narrative.

## Recommended decisions

Each row is a recommendation with a default choice. Treat "confirm" as accepting the recommendation; corrections are cheap now and expensive after Slice 1.

| # | Decision | Recommended choice | Why | Alternative if recommendation fails |
| --- | --- | --- | --- | --- |
| D1 | Working name | **enRAGE VI**, repository `enrage-vi` | User suggestion; working title only | Rename before any public release; internal code uses neutral prefix `evi_` |
| D2 | Runtime stack | **VISE + Luau** on VODKA 0.8.1; hot-path code moves to a VISE C++20 plugin only if Spike 0 or profiling shows Lua limits | Fastest iteration (hot reload, no compiler), 6,829 live-verified natives, per-save blobs, UI kit, offline Mod Test Kit, MIT | ViceHook C++ `.asi` + Lua 5.4 (larger ScriptHookV-style ecosystem); VIper Rust if the team prefers Rust |
| D3 | NPC identity model | **Record-first hybrid**: `NemesisRecord` is the durable entity; encounters materialize a record into a fresh ped and record outcomes back. Ambient peds can be adopted into new records when a qualifying witnessed event happens (model + district + coarse fingerprint stored, not the entity handle) | Ped handles do not survive unload/reload; record-first is the only model that persists reliably. Hybrid lets organic crimes create nemeses without pre-spawning everyone | Spawn-only records (player can only wrong pre-authored custom NPCs); or ambient-only adoption with fingerprint re-finding (higher uncertainty) |
| D4 | v1 POC feature set | **"Grudge + Ambush"**: identity (generated name, one of 7 tempers, 2 traits, faction tag), grudge score with 3 tiers (Resentful/Vengeful/Murderous), witnessed deed tracking, survival/scar flag, one ambush encounter type with optional ally, death propagation to one related record, per-save persistence, name cards + notifications + debug menu | Smallest loop that demonstrates the core promise end-to-end; mirrors Slice 1+2 below | Narrower: single hard-coded nemesis for Spike 1; broader: add faction ranks (Slice 3) |
| D5 | Factions in v1 | Data-only attribute: each record has a `faction_id` from a small authored gang list, used for flavour and squad relationships. No hierarchy, promotion, territory or wars in v1 | Keeps v1 testable; hierarchy is Slice 3 | Add rank/promotion in Slice 3 as planned |
| D6 | Presentation in v1 | Mod overlay: name card on encounter, HUD notifications for grudge changes, debug menu on a non-conflicting key (default **F8**, configurable; avoids VODKA F9/F10) listing records and triggering test encounters | No native drawing natives in GTA VI; overlay is the supported path in both VISE and ViceHook; phone/newspaper is later | VISE native pause/phone UI; phone-kit app later |
| D7 | Persistence | **VISE per-save blob** (`save_get` / `save_set`) holding a versioned `WorldState`; debounced writes; debug export/import as JSON in the mod folder if the framework permits | Ties world state to the story save; no game file edits; simple schema migration path | Per-save JSON files in the mod folder keyed by save slot fingerprint (larger code, own file management) |
| D8 | Integration | **Standalone first**: no runtime dependency on ViceNET, Kerosene or other mods. Optional ViceNET HTTP bridge or Kerosene debug addon only after the POC loop works | Fewer moving parts; POC must stand alone | Optional bridge as a later slice |
| D9 | Content source | Authored JSON/TS data inside the mod: name pools, tempers, traits, deed weights, gang tags, district list. Ped models picked from GTA VI data dumps; every model validated in Spike 0 | Deterministic, offline, easy to unit-test and tune | Generate more content procedurally if authored pools feel repetitive |
| D10 | Testing | Pure domain logic (scoring, escalation, selection, serialisation, text generation) in offline unit tests via VISE's Mod Test Kit; native-dependent behaviour through the Spike 0 probes and a manual demo checklist per slice | Matches what worked for enRAGE: test rules outside the game, verify behaviour in game with logs | Add an offline host harness if VISE test kit cannot run our modules |
| D11 | UI / log keys | Overlay toggle on **F8**; debug actions in the VISE menu and/or overlay page; `enrage-vi.log` in the mod folder; log lines prefixed `[evi]` | F8 is unused by VODKA defaults (F9 overlay, F10 settings, F11 dismiss, F7 camera, F5/F6 controls); verified in Spike 0 | Rebind in `config.luau` |

## Constraints

- **Build support:** Xbox Series `1.0.2.1` only. On another build the mod logs and disables itself.
- **Host:** VODKA v0.8.1 on Windows; VISE installed via its installer/CLI for VODKA (`xinput1_4.dll` proxy, `vise_core.dll`, `plugins/`, `scripts/`).
- **No native draw calls:** all in-game visuals use VISE overlay/UI APIs.
- **Mission safety:** encounters and grudge generation are suppressed while a story mission is active; pending encounters are dropped or postponed.
- **Save safety:** copy the test save before each in-game test session; never edit game save files directly; mod state lives in VISE's save blob or mod-folder files only.
- **Performance budget (to verify in Spike 0):** simulation tick p95 under 2 ms in free roam with 25 records loaded; no mod-attributable frame hitch over 50 ms. Measure, do not assume.
- **Determinism:** seeded RNG per save for reproducible tests; no wall-clock-dependent logic in the pure core.
- **Original code only:** no code, data or assets copied from enRAGE or other mods; public framework APIs/docs may be used and credited.

## Acceptance — proof of concept is done when

- [ ] **A1 Spike 0 passes** — all must-pass probes in `docs/native-spike-plan.md` pass and are recorded in `docs/spike-0-report.md`.
- [ ] **A2 Grudge creation** — mistreating a witness (e.g. attacking or robbing a ped) creates a `NemesisRecord` with a generated name, temper, traits, faction and starting hate; the event is visible in the debug menu and log.
- [ ] **A3 Persistence** — quit to desktop and reload the same save; the record, its hate, tier and scar state are unchanged.
- [ ] **A4 Escalation** — further negative deeds raise hate through at least one tier boundary; positive deeds lower it; tier is reflected in the name card and notification text.
- [ ] **A5 Ambush encounter** — returning to the record's district after a cooldown spawns the nemesis (plus optional ally) near the player outside missions; the encounter is recorded and cleaned up on resolution.
- [ ] **A6 Outcome loop** — winning or escaping updates the record: surviving with a scar flag and increased hate, or death setting status `dead` and transferring a reduced grudge to one related record.
- [ ] **A7 Offline tests** — unit tests cover scoring, tier boundaries, deed weights, encounter eligibility, death propagation and save round-trip; all pass.
- [ ] **A8 Demo checklist** — a written 10-minute manual demo passes from a clean save on VODKA 0.8.1.

## Vertical slices

| Slice | Deliverable (observable) | Scope | Depends on | Size |
| --- | --- | --- | --- | --- |
| **S0 Spike 0** | A tiny VISE Luau probe mod runs under VODKA and proves/denies each native, persistence and UI requirement | `docs/native-spike-plan.md` probes P0–P11; report | repo + VISE install | M |
| **S1 One grudge** | Mistreating a ped creates a named, persistent grudge record and it survives reload | Core domain (record, scoring, names/tempers, config), one deed source, debug list, per-save blob | S0 | M |
| **S2 He remembers you** | A record at Vengeful+ spawns a resolvable ambush in its district; outcome updates record; name card shows | Encounter state machine, relationship groups, task combat, spawn/cleanup, mission gate, name card | S1 | L (split into S2a eligibility/spawn, S2b resolution/UI) |
| **S3 Social web** | One relation per record inherits a fraction of a killing's grudge; factions/ranks added as data with visual rank only | Relations, death propagation, faction data | S2 | M |
| **S4 Living world** | Chronicle feed and simple faction rank changes/promotions for records | Chronicle UI, rank logic | S3 | M |
| Later (out of POC) | Newspaper/phone app, interrogation, recruits, faction wars, camps/territories, ViceNET bridge | — | after POC | — |

## Decisions to confirm

Reply with corrections or "proceed with recommendations". Inferred assumptions if proceeding:

1. **D2 stack:** VISE + Luau first (fallback ViceHook C++ if Spike 0 fails on VISE-specific features).
2. **D3 identity:** record-first hybrid; ambient adoption is limited to qualifying direct/witnessed deeds in v1.
3. **D4 v1 scope:** "Grudge + Ambush" as listed; factions are a tag only; no newspaper/recruits/interrogation yet.
4. **D6/D11 UI and keys:** overlay name cards/notifications, F8 debug overlay, logs in mod folder.
5. **D7 persistence:** VISE per-save blob first, JSON file fallback if needed.

## Open questions for the user

1. Should **adopting ambient peds** be in Slice 1, or should Slice 1 only create records for pre-spawned test peds? (Recommendation: ambient adoption in Slice 1, restricted to direct victim/witness within a small radius, because it is the natural play pattern.)
2. Do you want the first playable demo to be a specific scripted scenario (a particular district/gang) or free-roam discovery? (Recommendation: free-roam discovery in a chosen district, with a debug trigger for repeatable testing.)
3. Any naming preference beyond "enRAGE VI" for the in-game mod name and debug key prefixes? (Recommendation: keep `enRAGE VI` as working name, prefix `evi` in code and logs.)
4. Should we set up a local test save copy and a repeatable save/backup convention as part of Spike 0? (Recommendation: yes, a `saves/` backup folder outside git.)
