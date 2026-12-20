# Gap Analysis — enRAGE VI vs RDR2 enRAGE

> Comparison of the current enRAGE VI build (2026-12-19, commit after depth pass) with the RDR2 **enRAGE - Living World and Nemesis System** (v0.9.7.1) and its reconstructed 0.9.5.3 architecture (`r-metal/enrage-decomped`).
> Status legend: **Done** = implemented and offline-tested; **Partial** = core/runtime version exists with reduced depth or unverified native path; **Missing** = not implemented yet.

## 1. What enRAGE RDR2 is made of

The reconstruction lists ~150 feature files across: core/input/menus/logging; grudges/hate/rank/memory; identity and recognition (names, naming, name cards, disguise, unmasking, sightings, witnesses, crime, reputation, town reputation); people and social life (people, friends, pen pals, rivals, children, companions, social, gestures, greet scenes, voices, seating, natural spots, unease, spared, runners); encounters and fights (ambush, encounter spawn/standoff/camp, enemy dots, bands, nerve, fight reactions, fistfights, fair game, skirmishes, aftermath, survivors, hold-up, calm, tension, escalation, theft, good deeds, roadside, road ambush, hidden, saloon); interrogation/talk; factions/leaders/war (factions, affiliation, agenda, army, patrols, outlaw groups, manpower, leaders, leader fates, succession, relations, grievances, war declarations, wars, war heat, battles, war nights, reports, shelling, territory, sandbox); camps/holdings/economy (camps, sites, takeovers, doors, objectives, regard, holdings, supplies, supply wagons, town crates, treasury, stash spots, checkpoints, wagons, trains); towns/ceremonies (presence, visits, funerals, procession, ride-in, rest); story/era/epilogue/content; world simulation and saves; presentation (newspaper, map icons, game systems).

## 2. Current comparison

| enRAGE area | enRAGE RDR2 subsystems | enRAGE VI now | Status |
| --- | --- | --- | --- |
| Identity | Names, Naming, NameCards, temper, traits, quirks, trade, faith, family, backstory | Name, 7 tempers, 2 traits, quirk, trade, faith, family, 2 dated backstory beats, faction, rank, district, model, name cards | **Done** (authored pools smaller than enRAGE's content volume) |
| Psychology / minds | Minds, needs, stress, goals, tempers, backstories | `need`, `stress` 0–100, `goal`; stress rises with hostile deeds and falls with kindness; revealed by new `need` interrogation question and on name cards | **Done (this pass)** |
| Grudges / hate | Grudges, GrudgeEvents, GrudgeSocial, Hate, Rank, cooling | 10 deed types, temper multipliers, Resentful/Vengeful/Murderous tiers, cooling, witness gate, kindness, clamps, chronicle/news | **Done** |
| Recognition / disguise | Disguise, Unmasking, Sightings, Witnesses, Crime, Reputation, TownReputation, Fingerprints | World `masked` flag hides deeds unless `unmasked=true`; nearest ped tracked as single witness; no witness geometry/sightings, no town reputation values beyond news | **Partial** |
| Survival / wounds | BulletImpact X-ray, anatomy, crippling, scars, survivors | Deterministic wound records (part/kind/severity), max 8, scars on survived encounters, X-ray panel/log/summary; no rendered bullet camera, no crippling body-part effects | **Partial** |
| Death & social propagation | Casualties, DeathNews, Funerals, Procession, Friends, Kin, Rivals, Children | Kin/friend/rival relations, `kin_killed` grudge inheritance, mourning chronicle/news, rival mention; funeral scheduled for next day with procession chronicle/news/toast; no child NPCs, pen pals, seating or multi-step funeral scene | **Partial (expanded this pass)** |
| Factions & hierarchy | Factions, Affiliation, Agenda, Leaders, Succession, Manpower, Relations, Grievances, Wars, WarHeat, Territory | 8 factions, Leader/Underboss/Captain/Soldier, promotion/backfill succession, supplies/treasury, relations matrix, war skirmishes; agenda (`expand`/`money`/`revenge`/`hold`) shapes economy/war/capture; explicit `declare_war`; initial wars declared; territory = owned camp count shown in hierarchy | **Partial-to-Done** (no multi-man battles, night shelling, grievances, patrol scenes) |
| Camps & economy | Camps, Sites, Takeovers, Doors, Objectives, Regard, Holdings, Supplies, SupplyWagons, TownCrates, Treasury, StashSpots, Checkpoint, Wagons, Trains | 8 faction camps with supplies/treasury/defenders/discovered/last-raid-day; reveal, once-per-day raid with loot + leader robbery grudge + news; war capture transfers camp; daily camp growth; type | **Partial** (no physical camp interiors/doors, takeover sequence, stash spots, wagons, trains, checkpoints, town crates) |
| Interrogation & talk | InterrogationTargets, Interrogation, Talk, Questions, Convo, Telegraph | Native `INTERROGATE` prompt cycles 5 questions (leader/supplies/plans/grudge/need); telegraphs peace/threaten/payoff; no capture/surrender-to-interrogation flow or dialogue camera | **Partial** |
| Recruits & companions | Spared, Recruits, Companions, CompanionIdle, Ride With Me, Your Men | Spare & recruit prompt, recruits list, call companion via `npc_director` joined to player's ped group, companion-down detection, dismiss; companions do not enter vehicles, go home, or have laid-up timers | **Partial** |
| Encounters & fights | Ambush, EncounterStandoff/Camp, EnemyDots, Bands, Nerve, FightReactions, Fistfights, FairGame, Skirmishes, Aftermath, Survivors, HoldUp, Calm, Tension, Escalation, Theft, GoodDeeds, Roadside, RoadAmbush, Hidden, Saloons | Selection rules + single ambush encounter, outcome variants (killed/survived/escaped/player_died/aborted), **squad allies by hate tier** (Vengeful 1, Murderous 2) spawned/tracked/voiced, name tags, mission gate, timeout; no standoff dialogue, fistfight/surrender/hold-up mechanics, nerve/morale model, camp/roadside/saloon encounter types | **Partial (squads added this pass)** |
| Routines & world life | Routines, NaturalSpots, Seating, People, Social, Gestures, GreetScenes, Voices | Deterministic morning/afternoon/night routine text per record (name card, Locate panel, log); no ped-level scenario placement or seating; ambient voice reuse barks and subtitles | **Partial** |
| Towns & ceremonies | TownPresence, TownVisits, Funerals, Procession, RideIn, Rest | Funeral scheduling/procession text in chronicle/news/toast; no towns tracking player presence/visits, ride-in or rest scenes | **Partial** |
| Story / era | Story, Era, Epilogue, VanDerLinde, mission-safe guards | Mission gate via `vise.story.is_mission_active()`; encounters suppressed/aborted in missions; no chapter/era state or epilogue world transition | **Partial** (mission safety done) |
| Presentation | F11 menu (Hierarchy/World/X-ray), name cards, newspaper, map icons, war HUD, game systems (weather/music) | F8 debug panel, F4 VISE menu (23 actions), name cards, toasts, game hints, reader panels (newspaper, chronicle, hierarchy, X-ray, routine), logs, in-world name tags; no map blips/war HUD, no town-newspaper pickup item, no music/weather hooks | **Partial-to-Done** |
| Voice | Voices, greet scenes, dialogue | Existing GTA VI ambient voice contexts played on live peds for 9 interaction kinds (taunt/insult/thanks/greet_friendly etc.), toggle; local AI voice generation scoped only (`docs/voice-acting.md`) | **Partial** |
| Simulation & saves | WorldSim, Plans, SavePoints, SaveSlices, SafeFile, SlicedJson | Daily world tick (cooling, economy, agendas, wars, captures, funerals, newspapers), deterministic RNG, chunked per-save `EVIW1` codec with checksum/length/schema, storage fallback | **Done** (simplified relative to full enRAGE planning AI) |
| Settings & content | `NemesisMod.ini`, Alt+F11 settings, editable `content/*.json`, spawn/debug menus | Authored data tables in Luau, F4 debug/actions menu, F8 debug panel, toggle actions; no INI/JSON overrides, no settings persistence file yet | **Partial** |
| Tests / tooling | xUnit logic/save tests, logs | 36 offline tests across 18 files (VISE Mod Test Kit), static validator, package/install scripts, manual checklist; in-game run pending | **Done offline** |

## 3. Gaps closed in this pass

- **Minds:** `need`, `stress`, `goal` generated per record; stress responds to deeds; `need` interrogation question; name-card line.
- **Faction agendas:** `expand`, `money`, `revenge`, `hold` shape daily growth, strike chance, camp capture chance and camp stock; shown in faction/hierarchy output; persisted.
- **Funerals / processions:** every death schedules a next-day procession with chronicle/news/event toast.
- **War declarations & territory:** initial wars are declared at world creation, `declare_war` API, territory counts in hierarchy/faction lines.
- **Encounter squads:** Vengeful brings 1 faction ally, Murderous brings 2; runtime spawns/tracks/handles cleanup and plays the ambush voice context on each; debug panel shows squad size; encoded in active encounter.
- **Codec:** REC now carries need/stress/goal, FAC carries agenda, FUNERAL lines and ACTIVE ally ids; deterministic round-trip tests.

## 4. Remaining gaps and whether they can be worked now

### Can be worked on next without new RE/art (logic + existing VISE APIs)
1. **Richer encounter flow** — standoff dialogue beat, surrender/hold-up choice, nerve/morale checks, fistfight-only mode, loyal ally behaviour during fight, aftermath loot from fallen nemeses.
2. **Camps as interactive places** — camp objectives/regard, daily stash spots, supply wagons/trains as timed world events with intercept prompt, checkpoint stops, guards at camps spawned on arrival.
3. **Companion depth** — laid-up timer below 30% health, enter-vehicle task (`TASK_ENTER_VEHICLE` verified in VISE docs), send-home/call-back, companion voice barks, companion relationship to player.
4. **Witness / recognition** — multiple nearby witness tracking (needs pool enumeration or multiple closest-ped queries), greets/taunts as kindness/insult deeds via interaction target natives, town reputation numbers persisted per district.
5. **Routine presence** — spawn/route a record to its routine spot at the right hour; periodic sightings; saloon/natural-spot encounters.
6. **Map blips / war HUD** — blips for discovered camps, active nemesis and routine locations through VISE `game_ui`/`world_nav`; compact war status overlay.
7. **Settings & content packs** — persist toggles/balance to `vise.storage` or INI; editable data tables/manifest; locale-ready text keys.
8. **Phone newspaper** — iFruit phone app via `phone_app`/`game_ui.phone` when bridge is available, with reader-panel fallback.
9. **Local voice generation (scoped)** — corpus builder, generator, QA gates, `evi_voice` playback + fallback (`docs/voice-acting.md`).

### Needs more RE, C++ plugin work, or art/capture (not quick)
- Rendered bullet-camera X-ray and anatomical/crippling effects.
- In-engine custom speech slot and viseme lip-sync for generated audio (VISE Issue #278 anchors; C++/memory work).
- Multi-man battles/night shelling visuals, territory map overlays, physical camp doors/interiors/trains/wagons as world objects.
- Full scripted conversation playback (non-default contexts refused by the native ambient path).
- Story-era/epilogue world transitions tied to GTA VI story state.
- Expanded authored content pools (names, life events, traits, questions, encounters) toward enRAGE's content volume.
