# Gap Analysis — enRAGE VI vs RDR2 enRAGE (GTA VI-native adaptation)

> Comparison of the current enRAGE VI build (2026-12-19, schema 2, depth + GTA VI adaptation pass) with the RDR2 **enRAGE - Living World and Nemesis System** (v0.9.7.1) and its reconstructed 0.9.5.3 architecture (`r-metal/enrage-decomped`).
>
> **Rule for this document:** RDR2 enRAGE is the behavioral blueprint, not a feature checklist to transplant. Every RDR2 subsystem is assessed by what it means **in spirit** inside GTA VI's modern Vice City / Leonida crime sandbox. RDR2-specific frontier mechanics (camping, trains, stagecoaches, wagons, horses, saloons, frontier towns, the Van der Linde era) are **not** gaps; only GTA VI-native equivalents belong in the backlog.
>
> Status legend: **Done** = implemented and offline-tested; **Partial** = core/runtime version exists with reduced depth or an unverified native path; **Missing** = GTA VI-native equivalent not implemented yet.

## 1. Direction check: RDR2 mechanic -> GTA VI-native adaptation

| RDR2 enRAGE mechanic | GTA VI-native meaning ("in spirit") | Decision for enRAGE VI |
| --- | --- | --- |
| Camps, camp upkeep, camp companions | **Gang hideouts, safehouses, crew operations** | Replaced by **gang hideouts** with product, cash and guards; crew operations target hideouts and (next) contraband runs. No camping or camp upkeep. |
| Trains, stagecoaches, supply wagons, town crates | **Cargo trucks, armored vans, boats, smuggling runs, contraband convoys, stash spots** | Replaced by a planned **operations** layer: hit a crew hideout, intercept a cargo/contraband run, raid a stash. No trains or wagons. |
| Frontier towns, town visits, ride-in, rest | **Districts and neighborhoods, street presence, arriving by vehicle, safehouse/hotel rest** | Replaced by **district turf / street rep** and district life; turf is measured by hideouts owned and shown in hierarchy output. |
| Saloons, natural spots, seating, wilderness | **Bars, nightclubs, gyms, marinas, motels, street corners, car washes, district hotspots** | Routines are district-based; future routine presence places people at urban hotspots. No wilderness/saloon systems. |
| Funerals and processions | **Street memorials, candlelight vigils, gang wakes** | Implemented as next-day **street memorial** events (chronicle, local news, toast). |
| Telegraphs | **Burner phone messages, texts, threats, payoff offers** | Implemented as **messages** (`World.send_message`): peace, threaten, payoff. |
| "Ride With Me" / camp companions | **"Roll with me" / riding shotgun / crew companion in a vehicle** | Recruited companions follow via ped group; next depth is vehicle entry, laid-up time and call/send-home by phone. |
| Bounty hunters, lawmen, wanted posters | **Police heat, district police response, gang bounties, fixers** | GTA VI already owns police/wanted systems. enRAGE VI uses crew grudges and district street rep; it must not reimplement or fight the game's wanted system. |
| Horse bonding, stables, saddles | **Vehicles, driving, vehicle theft** | Vehicle theft is already a grudge deed; vehicles replace horse mechanics. No horse systems. |
| Van der Linde gang, chapters, era, epilogue | **GTA VI story state and mission safety** | Not transferable. Keep the mission-safe gate (`vise.story.is_mission_active`), do not rewrite story chapters or characters. No era/epilogue system. |
| Children, pen pals, frontier social life | **Phone contacts, crew members, associates, social followers, dependents** | Kin/friends/rivals and crew succession cover the core. Future social links use phone contacts/social feed; no child NPC or pen-pal system. |
| Rendered bullet-camera X-ray, crippling | **Injury log/forensic panel, scars, gameplay injury effects** | Current wounds/scars/trauma panel are Done; a rendered kill-cam or body-part debuffs are optional polish, not a required enRAGE pillar. |
| F11 WinForms menu, map icons, weather/music | **In-game iFruit phone app (targets, messages, crews/hideouts, news, companions), F4 VISE menu, F8 overlay, radar blips, in-world news/social feed** | **GRUDGE phone app delivered (Tier B)**: single iFruit tile, phone-kit 0.3.0 handset render target, six tabs (PULSE/TARGETS/CREWS/WIRE/ALLIES/LAB), Luau bridge and offline tests; F4/F8 and reader panels remain as fallback. GPS/contact/call-screen follow-ups, radar blips and turf/operation HUD remain future GTA-native presentation work. |

**Explicitly dropped from the backlog as not GTA-natural:** camping and camp upkeep, trains, stagecoaches, wagons, horse care, frontier towns/saloons/sheriffs, wilderness natural spots, chapter/era/epilogue transitions, and RDR2-style night shelling.

## 2. Current comparison (GTA VI-native lens)

| enRAGE area | RDR2 blueprint | GTA VI-native adaptation | enRAGE VI now | Status |
| --- | --- | --- | --- | --- |
| Identity | Names, name cards, temper, traits, quirks, trade, faith, family, backstory | Same person-first identity in a Leonida crew setting | Name, 7 tempers, 2 traits, quirk, trade, faith, family, 2 dated backstory beats, crew, rank, district, model, name cards | **Done** (authored pools smaller than enRAGE's content volume) |
| Psychology / minds | Needs, stress, goals, tempers, backstories | Same drives, tuned to street/crew life | `need`, `stress` 0–100, `goal`; stress rises with hostile deeds and falls with kindness; revealed by `need` interrogation question and on name cards | **Done** |
| Grudges / hate | Grudges, grudge events, social grudges, hate, rank, cooling | Same, with GTA crimes (vehicle theft, robbery, assault, threats, killings, kindness) | 10 deed types, temper multipliers, Resentful/Vengeful/Murderous tiers, cooling, witness gate, kindness, clamps, chronicle/news | **Done** |
| Recognition / disguise | Disguise, unmasking, sightings, witnesses, crime, fingerprinting | Masks/outfits, witnesses on the street, district street rep | World `masked` flag hides deeds unless `unmasked=true`; nearest ped tracked as single witness; no multi-witness geometry, outfit visuals or district rep numbers yet | **Partial** |
| Survival / wounds | Bullet-impact X-ray, anatomy, crippling, scars, survivors | Trauma/injury log, scars, gameplay injury effects; kill-cam optional | Deterministic wound records (part/kind/severity), max 8, scars on survived encounters, trauma/X-ray panel/log/summary; no rendered kill-cam or body-part debuffs (not required) | **Partial (core complete)** |
| Death & social propagation | Casualties, death news, funerals, friends, kin, rivals | Crew/kin/rival grudge inheritance, **street memorials/vigils** | Kin/friend/rival relations, `kin_killed` grudge inheritance, mourning chronicle/news, rival mention; next-day **street memorial** with chronicle/news/toast; no multi-step vigil scene | **Partial (expanded this pass)** |
| Crews & hierarchy | Factions, leaders, succession, manpower, relations, wars, territory | **Crews**, four-rank chain of command, agendas, crew wars, **turf = owned hideouts** | 8 crews, Leader/Underboss/Captain/Soldier, promotion/backfill succession, product/cash economy, relations matrix, crew war skirmishes and hideout seizures; agendas (`expand`/`money`/`revenge`/`hold`); explicit `declare_war`; initial wars; turf counts in hierarchy | **Partial-to-Done** (no drive-by/turf-clash scenes, crew grievances or turf map overlay) |
| Hideouts & operations | Camps, sites, takeovers, doors, objectives, regard, supplies, supply wagons, town crates, treasury, stash spots, checkpoints, wagons, trains | **Gang hideouts and operations**: crew hideouts with product/cash/guards; hits, stash spots, contraband runs (cargo truck/boat/armored van), checkpoints | 8 crew hideouts (one per home district) with `product`, `cash`, `guards`, `discovered`, `last_hit_day`; reveal, once-per-day hit for product/cash, leader robbery grudge, news/chronicle; war seizure transfers hideout; daily stock growth; **no physical hideout interiors/guards, multi-step operation, stash spots, contraband runs, checkpoints or radar blips yet** | **Partial (GTA-native core in place)** |
| Interrogation & messages | Interrogation, talk, questions, convo, telegraph | **Interrogate at gunpoint** + **burner messages** | Native `INTERROGATE` prompt cycles 5 questions (leader/stash/plans/grudge/need); messages offer peace/threaten/payoff; no capture/surrender-to-interrogation flow or dialogue camera | **Partial** |
| Recruits & companions | Spared, recruits, companions, "Ride With Me", your men | **"Roll with me"**: recruited crew follow, ride shotgun, lay low after injury | Spare & recruit prompt, recruits list, call companion via `npc_director` joined to player's ped group, companion-down detection, dismiss; companions do not enter vehicles, go home or have laid-up timers | **Partial** |
| Encounters & fights | Ambush, standoff, enemy dots, nerve, fight reactions, fistfights, fair game, skirmishes, aftermath, survivors, hold-up, calm, tension, escalation, theft, good deeds, roadside, hidden, saloons | **Street encounters**: ambush, standoff, shakedown/hold-up, fistfight, alley/bar/club/motel/parking-lot encounters, squads | Selection rules + single ambush encounter, outcome variants (killed/survived/escaped/player_died/aborted), **squad allies by hate tier** (Vengeful 1, Murderous 2) spawned/tracked/voiced, name tags, mission gate, timeout; no standoff, shakedown/hold-up, surrender, fistfight, nerve/morale or location-specific encounter types | **Partial (squads added this pass)** |
| Routines & world life | Routines, natural spots, seating, gestures, greet scenes, voices | **District routines** across work, home, bars, clubs, gyms, marinas, motels | Deterministic morning/afternoon/night routine text per record (name card, Locate panel, log); no ped-level placement at urban hotspots yet; ambient voice reuse barks | **Partial** |
| Districts & ceremonies | Town presence, visits, funerals, procession, ride-in, rest | **District presence/street rep**, street memorials, arriving by vehicle, safehouse/hotel rest | Street memorial text in chronicle/news/toast; no district presence, street-rep numbers, rest scenes or vehicle arrival tracking | **Partial** |
| Story integration | Story, era, epilogue, mission-safe guards | **Mission-safe gate only**; story chapters/epilogue are GTA VI's own domain and out of scope | Mission gate via `vise.story.is_mission_active()`; encounters suppressed/aborted in missions | **Done (scope adapted)** |
| Presentation | F11 menu, name cards, newspaper, map icons, war HUD, weather/music | **F4 VISE menu, F8 overlay, local news reader, radar blips, phone news app, turf/operation HUD** | F8 debug panel, F4 VISE menu (23 actions), name cards, toasts, game hints, reader panels (local news, chronicle, hierarchy, trauma/X-ray, routine), logs, in-world name tags; no radar blips/turf HUD, no phone news app, no radio/social feed integration | **Partial-to-Done** |
| Voice | Voices, greet scenes, dialogue | Existing GTA VI ambient voices + scoped local generation | Existing GTA VI ambient voice contexts played on live peds for 9 interaction kinds, toggle; local AI voice generation scoped only (`docs/voice-acting.md`) | **Partial** |
| Simulation & saves | World simulation, save slices | Daily crew/city tick with per-save persistence | Daily tick (cooling, product/cash economy, agendas, crew wars, hideout seizures, street memorials, newspapers), deterministic RNG, chunked per-save `EVIW2` codec (legacy `EVIW1` decode), `vise.storage` fallback | **Done** (simpler than enRAGE's planning AI) |
| Settings & content | INI, settings menu, editable JSON content | VISE storage/INI-equivalent settings, content packs | Authored data tables in Luau, F4 debug/actions menu, F8 debug panel; no settings persistence/override file yet | **Partial** |
| Tests / tooling | Logic/save tests, logs | Offline VISE Mod Test Kit suite + safety validator + phone-kit host preview and headless DOM checks | 44 offline tests across 22 files, static Luau + safety allowlist validator, package/install scripts (including phone-kit installer), manual checklist with GRUDGE phone tests P1-P9 and base-game safety checks S1-S8; in-game safety run pending | **Done offline** |

## 3. Gaps closed in the depth + GTA VI adaptation pass

- **Minds:** `need`, `stress`, `goal` generated per record; stress moves with deeds; `need` interrogation question; name-card line.
- **Crew agendas:** `expand`, `money`, `revenge`, `hold` shape daily product/cash growth, strike chance, hideout seizure chance and hideout stock; shown in hierarchy/faction output; persisted.
- **Gang hideouts & operations:** refactored from the earlier camp-shaped model to GTA-native terms and fields: `hideout` with `product`, `cash`, `guards`, `discovered`, `last_hit_day`; hit operation for product/cash once per day, leader robbery grudge, local news/chronicle; war seizure transfers hideout; `turf` = owned hideouts.
- **Street memorials:** every death schedules a next-day candlelight street memorial with chronicle/local news/event toast (replacing funeral/procession framing).
- **Crew war declarations & turf:** initial wars declared at world creation, `declare_war` API, turf counts in hierarchy/faction lines.
- **Encounter squads:** Vengeful brings 1 crew ally, Murderous brings 2; runtime spawns/tracks/cleans them up and plays the ambush voice context on each; debug panel shows squad size; encoded in active encounter.
- **Burner messages:** telegraph framing replaced by messages in code, logs and docs.
- **Codec:** schema 2 `EVIW2`: REC carries need/stress/goal, FAC carries product/cash/agenda, `HIDEOUT` lines carry product/cash/guards, `MEMORIAL` lines carry street memorials and `ACTIVE` carries ally ids; legacy `EVIW1` saves decode and re-encode as `EVIW2`.
- **GRUDGE phone app (Tier B):** single iFruit tile + phone-kit 0.3.0 handset render target + HTML/CSS/JS app with six GTA VI-styled tabs; Luau bridge queues `phone_kit.call` requests and answers on the script tick; runtime helpers shared with the F4 menu; offline tests, host preview and headless DOM checks pass; live in-game tests P1–P9 pending.

## 4. Remaining GTA VI-native gaps

### Can be worked next without new RE/art (logic + existing VISE APIs)
1. **Street encounter flow** — standoff dialogue beat, shakedown/hold-up choice, surrender, nerve/morale checks, fistfight-only mode, aftermath loot (cash/product from fallen foes), drive-by variant if vehicle task natives allow.
2. **Hideout operations layer** — make hideouts physical: guard peds at authored coordinates, safe/stash objective, multi-step hit; timed **contraband runs** (cargo truck, boat, armored van) and road checkpoints as dynamic operations; daily stash spots.
3. **Companion depth** — "roll with me" vehicle entry (`TASK_ENTER_VEHICLE` verified in VISE docs), laid-up timer below 30% health, call/send-home via phone, companion voice barks.
4. **Recognition & street rep** — multiple nearby witnesses, greet/taunt deeds via interaction-target natives, per-district street rep/heat numbers, mask/outfit visuals where host assets allow.
5. **District life** — spawn/route records to urban routine hotspots (bar, club, gym, marina, motel, workplace) at the right hour; periodic sightings; bar/club/motel/parking-lot encounters.
6. **Radar blips & turf/operation HUD** — blips for discovered hideouts, active nemesis and operations through VISE `game_ui`/`world_nav`; compact crew turf/operation status overlay.
7. **GRUDGE phone follow-ups & content settings** - the Tier B app itself is delivered (single iFruit tile + phone-kit 0.3.0 handset render target + Luau bridge; see [phone-app-research.md](phone-app-research.md)). Remaining follow-ups: GPS/map destination buttons, callable Contacts/native call screen, operation alerts/notes, plus settings/content overrides in `vise.storage` or INI/JSON.
8. **Local voice generation (scoped)** — corpus builder, generator, QA gates, `evi_voice` playback + fallback (`docs/voice-acting.md`).

### Needs host RE, C++ plugin work or authored world assets (not quick)
- Physical hideout interiors, safes/stash props, guard placements and contraband-run vehicles as real world objects.
- Drive-by/turf-clash set pieces, crew war map overlay and multi-crew street battles.
- Optional rendered trauma/kill-cam and body-part injury debuffs.
- In-engine custom speech slot and viseme lip-sync for generated audio (VISE Issue #278 anchors; C++/memory work).
- Full scripted conversation playback (non-default contexts refused by the native ambient path).
- Radio/social-feed/in-world news integration with GTA VI host systems.
- Expanded authored content pools (names, life events, traits, questions, encounter barks, operations) toward enRAGE's content volume.

### Not GTA-native — kept out of scope
Camping/camp upkeep, trains, stagecoaches, wagons, horse care, frontier towns/saloons/sheriffs, wilderness natural spots, chapter/era/epilogue transitions, and RDR2-style night shelling are **not** planned. Their GTA VI equivalents (gang hideouts/operations, districts/street rep, bars/clubs/gyms/marinas, burner messages, street memorials, vehicle companions) are what this mod builds.
