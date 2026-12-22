# RDR2 enRAGE Compatibility and Safety Notes

> What the RDR2 **enRAGE - Living World and Nemesis System** mod actually does to stay out of the base game's way, what live play broke, and what enRAGE VI adopted from it on 2026-12-19.
>
> **Evidence levels:** the mod's own Nexus changelog/description/bug tracker are official author/player statements (latest release **0.9.7.1**, last updated 2026-11-12). The `r-metal/enrage-decomped` repository is an unofficial reconstruction of **0.9.5.3** from the shipped DLL; its file/function names are used below as evidence of how the 0.9.5.3 code behaved, not as the author's source release. We copy ideas only, never code or assets.

## Sources

- Nexus Mods 10967: [description + changelog](https://www.nexusmods.com/reddeadredemption2/mods/10967?tab=description), [bugs](https://www.nexusmods.com/reddeadredemption2/mods/10967?tab=bugs), [posts](https://www.nexusmods.com/reddeadredemption2/mods/10967?tab=posts) (fetched 2026-12-19/20).
- `r-metal/enrage-decomped` at commit on `master` (2026-12-19): `docs/ARCHITECTURE.md`, `CHANGELOG.md`, and reconstructed 0.9.5.3 files `NemesisMod.Calm.cs`, `NemesisMod.cs`, `NemesisMod.OurPeds.cs`, `NemesisMod.Names.cs`, `NemesisMod.Rest.cs`, `NemesisMod.Encounters.cs`, `NemesisMod.Feed`/`Witnesses`/`FightReactions`, `NemesisSettings.cs`.
- Local background: `research/06-enrage-rdr2-nemesis-deep-dive.md` (not committed; repo copy lives outside `enrage-vi/`).

## 1. What enRAGE actually does for base-game safety

### 1.1 Calm director: one place decides "not now"

In 0.9.5.3 `NoSpawnReason` (`NemesisMod.Calm.cs`) is the central hold used before spawning ambushes, camps, patrols, saloon fights and other new world content. Its defaults (`NemesisSettings.cs`) are `CalmEnabled = true`, `CalmGraceSeconds = 15`, `CalmLoadGraceSeconds = 10`, `CalmCampRadius = 180`, `CalmWhileWanted = true`.

It holds new content while any of these is true:

| Hold | How 0.9.5.3 detects it |
| --- | --- |
| Story mission | `MISC.GET_MISSION_FLAG()` |
| Lingering story scene after a cutscene | `NoteQuietForScene` remembers `cs_*` mission-entity peds seen within 30 m during a quiet/cutscene state; if quiet ends after at least 6 s and the player has not moved >100 m, it keeps a "story scene" hold for up to **15 minutes** while one of those peds stays within 200 m. Log line explicitly notes this catches a stranger mission with no mission flag. |
| Load / mod reload grace | `_graceUntil` for 10 s (`CalmLoadGraceSeconds`), reason `"just loaded"` |
| Fast travel / long jump | Position >200 m, speed >120 m/s, elapsed <0.6 s -> 15 s grace + `WipeWorldAfterJump()` |
| Fade / train / weapon-banned story zone | After a fade ends -> half grace (7.5 s); on a train -> 15 s hold; in Rhodes during chapter 3 it probes aim/shoot/weapon-wheel inputs to notice the story has put the player's guns away and holds new content there. |
| Gang camp / retired camp area / indoors / resting | Camp hashes or remembered camp coordinates (180 m), `GET_INTERIOR_FROM_ENTITY != 0`, `IS_PED_USING_ANY_SCENARIO` |
| Wanted / law incident | `CalmWhileWanted && (LAW.IS_LAW_INCIDENT_ACTIVE || GET_PLAYER_WANTED_LEVEL > 0)`; law-only hunter encounters can still run |
| Game's own random event nearby | `CheckGameEventNear` scans peds within 100 m for game-event models (`re_*`, non-mod peds); while one is near, the hold is `"one of the game's own events nearby (<who>)"`. Player gunfire during that window is not treated as an enRAGE attack, while actually hitting one of them still is. |

### 1.2 WorldBusy: short quiet after the game takes over

`WorldBusy` in `NemesisMod.cs` checks player dead, `!IS_PLAYER_CONTROL_ON`, `IS_PLAYER_BEING_ARRESTED`, screen faded out/fading out. It adds a **2 s** quiet window after the transition (5 s after a long jump). While quiet, world scans, prompts and NPC interactions pause; open telegraph/menus close and the menu's world-pause is released. `NoteQuietForScene` runs off this same transition.

### 1.3 Mission start cleanup and mission state

When the mission flag rises (`UpdateCalm`): companions go home, recruit offers end, hideout doors relock, world actors are wiped, and mod map icons are hidden for the mission and restored afterwards. In the 0.9.7.1 changelog the author records further fixes that came from live play:

- **No enRAGE prompts during a story mission** — a prompt could replace a mission prompt (example given: the hotel door in Valentine).
- **No ambushes in story missions**, and retrying a mission no longer rolls the world back.
- **Fights in the game's own missions and scenes** no longer set off family revenge, death news or witnesses.
- **The people in a stranger mission's scene** are left to the game until it is over, even after the mission marker goes.
- **Story-character deaths are not counted early** (Sean could be marked dead during his chapter 2 rescue; only a real death in the right chapter counts).
- **The game kills of Van der Linde members are synced**; story characters spawned by other mods get names; lore leaders are locked out of the world by default.
- **No content in zones where the story disables weapons** (Rhodes chapter 3), and **nothing comes at the player on the Wapiti reservation** where the game will not let you draw.

### 1.4 Who is "game-owned" and never touched

`OurPeds.cs`/`Names.cs` define the exclusion set used by grudges, witnesses, fights, greetings and interrogation:

- `IsStoryPed`: `cs_*` models, unique story/town cast models and lore models.
- `GameOwned`: model prefixes `msp_`, `mes_`, `rcsp_`, `rces_` (mission/random-event scripts), or any mission entity while `GET_MISSION_FLAG()` or `InStoryScene` is true that does not belong to the mod.
- `GameEventPed`: non-mod peds whose model starts with `re_` (the game's random events).
- `MissionHeld`/`MissionMemoryOk`: mission entities are left alone; only gang-model mission men, not story cast or random-event peds, can produce a mission deed.
- `LawAfterYou`/lawmen and children are separate exclusions; children never hold grudges or join fights.

### 1.5 Respawn, fast travel and reload cleanup

`WipeWorldAfterRespawn` (`NemesisMod.Rest.cs`) removes the mod's active nemesis, followers, town men, road ambush and prompts, ends conversation/interrogation, and sets quiet windows; respawn calls it on death. `Calm.UpdateCalm` calls the jump wipe on its >200 m/s jump detection. `HandlePlayerDeath` only counts a kill by a known nemesis/recruit. The 0.9.7.1 changelog adds "After you respawn, the mod's riders and wagon men near you are cleaned up instead of left in the world."

### 1.6 Saves, crashes and diagnostics from live play

- **Each game save keeps its own world**; retrying a mission no longer rolls the world back; switching to a later save no longer ends the war in the world you left.
- **Unknown save can no longer wipe nemeses**: 0.9.7.1 makes "Keep my world" the first choice, closing the card keeps the world, and "Start over" says plainly what it does. Earlier, loading a save enRAGE hadn't seen made it easy to wipe the roster.
- **Background writes**: 0.9.7.1 moves file writes off the game thread after stalls with OneDrive/antivirus caused `Script 'NemesisSystem.NemesisMod' is not responding`; it also warns once if its files are online-only.
- **Diagnostics**: `Guard(...)` wraps tick subsystems and logs instead of killing the script; `lastcrash.txt`, `lastframe.txt`, `startup.log` and `grudges.log` record what was running; 0.9.7.1 tells the player on screen if ScriptHook stops and logs where it got stuck.
- **Menu safety**: 0.9.7 fixed closing a menu with B punching a nearby NPC; 0.9.7.1 fixed "the menu could refuse to open while you're being arrested when you weren't wanted" and a graphics-driver crash from pausing the world in the menu for minutes (world now slow-motions after the first minute).

### 1.7 Live bug reports still open in December 2026

The Nexus bug tracker/posts are a useful list of what still bites a large script mod even after these guards: "Game crashes upon loading a save" (being looked at, 0.9.7.1), recurring CTD when spawns groups (0.9.7.1), a town mission ("Pretty Walk") reported bugged with 0.9.7.1, PDOR death-state mismatches, NPC dialogue options turning hostile, carrying a civilian in need turning them into an enemy, Colm O'Driscoll's story death not syncing, and a Steam Deck freeze after killing someone. The author's 17 Dec 2026 sticky says the next update is still smoothing **stacking encounters, immersion-breaking spawns and "omni-present" patrols**, plus crash handling/logging. Lesson: guards are necessary but not proof; live testing and logs remain mandatory.

## 2. What enRAGE VI changed from these findings

Implemented in this pass (all offline-tested; live checks pending):

| Finding from enRAGE | enRAGE VI change |
| --- | --- |
| Load grace / settle after the game releases control | `Runtime.new({ initial_settle_seconds = 3.0, settle_seconds = 2.5, jump_settle_seconds = 4.0 })` in `mod/enrage_vi.luau`. Load hold 3 s; every busy-gate release starts a 2.5 s settle. During any hold, spawning, adoptions, prompts, hints, speech, name tags and phone/F4 spawn actions are paused; logs `safety gate: settling (...)` / `settled (...)`. |
| Fast-travel / long-jump wipe and grace | `_poll_game` detects >200 m movement between polls within 1.5 s, logs `safety gate: world jump ...`, clears active encounter/cast/prompt/tracking while **keeping companions**, and starts a 4 s settle. |
| Story/random-event actors nearby hold new content | `_poll_scripted_scene` checks the nearest ped (existing `PED::GET_CLOSEST_PED` hook) with `ENTITY::IS_ENTITY_A_MISSION_ENTITY` when it is not ours and within 60 m. It holds new content for up to 15 minutes while that mission entity stays within 200 m, then releases with `safety gate: story scene over (...)`. |
| Unreadable save must not be overwritten | If a save blob exists but is unreadable/corrupt, or decoding fails, the runtime logs `saved world unreadable (...); running read-only ...`, creates a fresh world in memory but blocks all auto/manual saves (`save_readonly`), and shows `SAVE READ-ONLY` in F8. Only an explicit **Reset world** clears it (`world reset: save writes re-enabled`). |
| Arrest/fade/control loss and debug visibility | Already covered by the composite `game_busy` gate; F8 now also shows `SAFETY HOLD: <reason>` and `SAVE READ-ONLY`. |
| Prompt replacement during missions | Already suppressed by the gate; now also suppressed during settle/story-scene holds. |

Already present before this pass: composite busy gate, mission/cutscene/fade/dead/playing checks, abort and cleanup of own cast and companions, prompt removal, prohibition on native hints during busy states, mission-entity/player/non-human/vehicle/combat ambient exclusions, player-only damage attribution, owned-only cleanup, 28-native static allowlist, 15-chunk/3500-byte save budget, and the phone input patch's 0.3 s post-close control block (equivalent to enRAGE's "closing with B no longer punches someone").

> **Live correction (alpha.4):** on GTA VI `1.0.2.1`, `PLAYER::IS_PLAYER_CONTROL_ON` is the interaction-validity query (prompt id argument), not a player-control check; using it with the player index held the busy gate stuck on `no_control`. It was removed from the gate and allowlist; the gate now uses mission/cutscene/fade checks plus `PED::IS_PED_DEAD_OR_DYING` on the player and `PLAYER::IS_PLAYER_PLAYING`.

### Deliberately not copied or still open

| enRAGE mechanism | Status in enRAGE VI / reason |
| --- | --- |
| Model-name heuristics (`cs_`, `re_`, `msp_`, `mes_`, `rcsp_`, `rces_`) | **Open.** Our audited surface gets a numeric model hash from `GET_ENTITY_MODEL`, not model names. Mission-flagged peds are excluded; an unflagged `re_`-style event ped is not identifiable yet. Would need a verified model-name/hash map or additional native. |
| Full ped scan around the player | **Open.** `GET_CLOSEST_PED` returns one ped; a closer ambient ped can hide a mission entity/random event nearby. The story-scene hold is therefore best-effort. |
| Wanted/arrest hold (`CalmWhileWanted`) | **Open.** Cutscene/fade/dead/not-playing checks cover arrest scenes, but there is no explicit wanted-level hold. (`PLAYER::IS_PLAYER_CONTROL_ON` is an interaction-validity query on 1.0.2.1, not control loss.) 1.0.2.1 exposes candidates (`PLAYER::GET_PLAYER_WANTED_LEVEL`, `PLAYER::IS_PLAYER_BEING_ARRESTED`, `LAW::IS_LAW_INCIDENT_ACTIVE`) but their signatures are not live-verified and would need allowlist + tests. |
| Indoors / resting / weapon-banned story zones / reservation | **Open.** Candidates exist (`INTERIOR::GET_INTERIOR_FROM_ENTITY`, `PED::IS_PED_USING_ANY_SCENARIO`) but are not in the audited allowlist yet; zone-specific bans need GTA VI location data. Local player is already protected by vehicle guard and busy gate. |
| 15 s default calm grace after fade/train | Partially adopted with shorter values suited to a denser action game (2.5 s settle after busy, 4 s after jump, 3 s after load). Values are options/constants, not yet user settings. |
| Hideout door relock / map icon hiding / story-chapter checks | Not applicable yet: enRAGE VI has no physical hideout doors, map blips or chapter system. Its UI is panel/phone based. |
| Background-thread save I/O | Not available through VISE save blobs; enRAGE VI only writes when dirty every 2 s and refuses writes on an unreadable existing world. |
| Multi-mod conflict handling (PDOR etc.) | Not applicable yet: enRAGE VI does not alter weapon damage, ped health or other mods' files. |

## 3. Practical takeaway

The RDR2 mod's hard-won safety comes from **centralizing "not now" decisions**, **holding longer after interruptions** than a frame-perfect check would suggest, **cleaning up own actors on every transition**, and **failing safe on saves**. Its December 2026 bug list shows the remaining risk is mostly spawn volume/stacking and unprotected game-event peds. enRAGE VI now mirrors the first three and the save fail-safe within its smaller audited native surface; the open items above are tracked deliberately rather than guessed at with unverified natives.
