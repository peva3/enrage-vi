# Manual In-Game Test Checklist (VODKA + VISE)

> Offline suite: **33/33 tests passing across 29 files**, strict Luau validator + safety validator clean (see `docs/test-report.md` and `docs/safety-guardrails.md`). The alpha.5 living-world feature checks are **F1-F8** below; they are offline-tested but not yet observed in a live game session. This checklist covers the live in-game run on VODKA or a VISE-enabled larp-family runner, including the base-game safety checks S1-S9. For install paths and requirements see [INSTALL.md](../INSTALL.md); the `C:\Games\GTA-VI\Vodka` paths below are the maintainer's test-machine layout.

## Current deployment state (test machine, 2026-12-19)

- **VISE v0.9.1** installed into `C:\Games\GTA-VI\Vodka`.
- **phone-kit v0.3.0** installed into `C:\Games\GTA-VI\Vodka` (required for the **GRUDGE** phone app):
  - `plugins\phone-kit.asi`
  - `plugins\PhoneKit\phone-kit-host.exe` (+ license/notice files)
  - `scripts\phone_kit_runtime.luau`
  - `scripts\phone_kit\sdk\phone-kit.js`, `phone-kit.css`
- **enRAGE VI build with GRUDGE phone app** deployed to:
  - `C:\Games\GTA-VI\Vodka\scripts\enrage_vi.luau`
  - `C:\Games\GTA-VI\Vodka\scripts\lib\evi_*.luau` (10 modules, including `evi_phone.luau`)
  - `C:\Games\GTA-VI\Vodka\scripts\phone_kit\apps\grudge\` (`app.json`, `index.html`, `icon.png`)
- On launch/load expect `[evi] safety gate: settling (3.0s) after loading` and after ~3 s `[evi] safety gate: settled (loading)`; no ambush/ped adoption is accepted during that window.
- Re-deploy any time from the repo: `scripts\install-phone-kit.ps1 -Target C:\Games\GTA-VI\Vodka` (once per machine/update) then `scripts\install-to-vodka.ps1`.

## Before launching

1. **Back up your save.**
2. Launch GTA VI through VODKA normally; wait until you are in story-mode free roam (not a mission, not paused).
3. Open `C:\Games\GTA-VI\Vodka\vise.log` if you want to watch `[evi]` log lines live.

## Smoke test

| # | Action | Expected |
| --- | --- | --- |
| M1 | Press **F8** | Debug panel top-left: `enRAGE VI | Day N | <district>`, `Records 32`, `Mask: off | Speech: on | Recruits: 0 | Companions: 0 | Hideouts found: 0/8`, top nemeses list, latest chronicle. If a calm window is active a `SAFETY HOLD: <reason> - spawning and adoption paused` line appears. No persistent footer hint is drawn at the bottom-left of the game. |
| M2 | Press **F8** again | Debug panel hides |
| M3 | **F4 -> Extensions & Custom Menus -> enRAGE VI** | Page with 26 actions: Simulate assault/killing/kindness, Trigger ambush now, Advance world day, Interrogate, Send peace/threatening message, Recruit, Call a recruit, Dismiss companions, Hit local gang hideout, Toggle mask, Print/Show trauma/X-ray wounds, Locate top nemesis, Show crew hierarchy panel, Print chronicle/local news/factions, Toggle in-world name tags, Toggle NPC voice reuse, Toggle auto ambush, Toggle calm while wanted, Toggle fists-only encounters, Toggle debug overlay, Reset world |
| M4 | Check `vise.log` | `[evi] new world created: day 1, 32 records`, `[evi] phone bridge: attached`, `district: ...`, no `Luau ... failed` from `enrage_vi.luau` or `phone_kit_runtime.luau` |

## GRUDGE phone app tests (primary interface)

Open the phone in game with **D-pad Up**. The GRUDGE tile is added to the iFruit home grid alongside the stock apps (original round pink-eye icon, label `GRUDGE` in the bottom pill when focused). Press **A / Cross** to open it. The app renders on the actual handset screen via phone-kit.

**Controls inside GRUDGE:** **PS5 D-pad** (or arrow keys) moves focus; **Cross / A / Enter** selects; **Circle / B / Backspace** goes back or closes the app (hold Circle/B for ~1.2 s to force-close if a screen ever appears stuck). **Mouse clicking is not used** — the stock iFruit is a focus/D-pad UI and phone-kit does not forward mouse clicks. On opening, phone-kit logs `[phone-kit] input mode: game-controls` (or `vise-pad` if VISE sees the pad) and logs `[phone-kit] input <button>` in `vise.log` for each recognized controller press. If controller input does not reach the app, check `vise.log` for `[evi] phone bridge: attached`, `[phone-kit] 0.3.0 loaded`, the `input mode:` line, and any `input` lines while pressing D-pad/Cross/Circle. The game no longer draws the bottom-left `enRAGE VI | F8 debug panel ...` hint; F8 still toggles the debug panel.

| # | Action | Expected |
| --- | --- | --- |
| P1 | Open phone with D-pad Up, focus the **GRUDGE** tile and press A | The GRUDGE tile shows a round pink-eye icon and its label; pressing A draws the app on the handset: `iFruit` status bar with in-game clock, `GRUDGE` title, pink rule, single-row large scrollable tabs (`Pulse`, `Targets`, `Crews`, `Wire`, `Allies`, `Lab`), single-column large tiles/text, footer `Live`. `vise.log` gets `[evi] phone action:` only when an action is used, no Luau errors. |
| P2 | Use D-pad/arrow keys, A/Cross/Enter, B/Circle/Backspace, and put the phone away | Focus ring moves through tabs and rows; A selects; B on a dossier returns to Targets; B at a root tab or putting the phone away closes the app and gives the handset screen back to the phone. Reopening the tile works. Holding B/Circle ~1.2 s force-closes a stuck screen. |
| P3 | On **PULSE**, check the hero card, single-column stat tiles, switches, top nemeses and latest chronicle | Hero shows `Hunted` during an encounter (with target, tier and squad) or `Streets quiet`; stat tiles match F8; switching **Mask / Voice reuse / Name tags** shows a toast and changes the toggle state, and F8/logs reflect the same change. |
| P4 | Open **TARGETS**, select a nemesis, try dossier actions, then Back | Dossier shows identity, backstory, needs/stress/goal, scars/trauma, ledger, routine and action buttons. **Peace / Threaten / Pay off** update hate/truce with a toast; **Interrogate** questions return answers (leader/stash/plans/grudge/need); **Recruit** turns the target into a recruit (and cleans up the active encounter if it was the active nemesis). Back returns to the list; recruited targets disappear from it. |
| P5 | Open **CREWS**, check crews, roster and local hideout; press **Hit hideout** | 8 crews show agenda, turf, product, cash, wars and roster; selecting a roster member opens their dossier. Local hideout card shows product/cash/guards. **Hit hideout** works once per day: toast `Hit <name>: +N product, +$M.`, hideout/crew stock drops, leader grudge rises; the button changes to disabled `Already hit today`; second attempt is rejected. |
| P6 | Open **WIRE**: Local, district arrows, Chronicle, Vigils | **Local** shows `THE <DISTRICT PAPER>` with today's articles; arrows cycle districts and load that district's paper. **Chronicle** lists latest events newest first. **Vigils** lists street memorials: `Upcoming` before the day, `Held` after advancing a day. |
| P3 | Open **ALLIES**: Call a recruit, then Dismiss companions | A waiting recruit shows `Waiting`; **Call / roll with me** spawns the companion (`With you` badge, F8 companions count 1). **Dismiss companions** clears companions and badge returns to `Waiting`. |
| P8 | Open **LAB**: toggle switches; try **Simulate assault/killing/kindness**, **Trigger ambush now**, **Advance world day**, **Reset world** | Toggles match F8; simulation buttons show expected toast/results; **Trigger ambush now** starts an encounter (PULSE then shows `Hunted`); **Advance world day** increments the day badge; **Reset world** opens the confirm dialog (A on Cancel closes it; A on Confirm resets to Day 1, 32 records, no active encounter). |
| P9 | Make a change (e.g. hit hideout or send a message), save the game, quit and reload | GRUDGE tile still appears, opens, and shows the persisted world state; save blobs still load (`[evi] loaded world`). Reloading the script in VISE re-adds the tile cleanly with no duplicate icons. |

Phone app limitations in this build:
- Requires **phone-kit 0.3.0** and the Windows WebView2 runtime (installed on this machine). If phone-kit or WebView2 fails, the GRUDGE tile will not appear and the F4/F8 interfaces still work. The host uses ~300–500 MB while an app is open and renders at 15–30 fps (fine for lists/settings).
- The first GRUDGE build covers the mod menu plus dossiers, burner messages, hideout hits, news/chronicle/vigils, recruits and simulation. Roadmap items not yet in the app: GPS route buttons, callable Contacts/native call screen, reading stock WhatUp messages/reminders (VISE 0.9.1 does not support writing them), and physical hideout/operation scenes.

## Living-world feature checks (F1-F8, alpha.5)

> Watch `vise.log` for `[evi] named ped: <Name>, <temper> <trade>`, `[evi] signal [...]`, `[evi] greet (prompt)`, `[evi] antagonize (F9)` and `[evi] promoted person`. If no `named ped` line appears in free roam after a few seconds, the ambient scan native may not be available on this setup: check for errors and report `vise.log` lines (the mod falls back to the single nearest ped).

| # | Action | Expected |
| --- | --- | --- |
| F1 | Free-roam on foot near pedestrians, no mission active | Within a few seconds floating nameplates appear over nearby peds (`<Name> - <trade>`), nearest first, at most ~8; `vise.log` shows `named ped: <Name>, <temper> <trade>`; no errors |
| F2 | Walk up to a stranger (within ~6 m) | Top-center first-meeting card shows name, temper, trade, traits, quirk, district, `A stranger on the street.` and `Prompt: greet \| F9: antagonize`; one card at a time (throttled ~3 s); `signal [meet]` line logs and a toast appears |
| F3 | Stand within ~4.5 m of a named ped | Native world prompt `GREET <NAME>` appears on that ped; walking away removes it. GRUDGE PULSE `Nearby faces` count is non-zero |
| F4 | Press the prompt | Toast `Greeted <Name> (...)`; name card updates to show standing/met; ped plays an ambient greet line (if the voice bank has one); `signal [greet]` logs; GRUDGE PULSE `People known` rises by 1 and the face appears under `Faces you know` |
| F5 | Press **F9** near a named ped once, wait ~1 s, press F9 again | First press: toast `Antagonized <Name> (Wary/Neutral...)`, ped plays a taunt/insult. Second press: standing turns Hostile, signal `[response]` (square_up / talk_back / walk_away / demand_payoff / call_backup) and toast `Street response: ...`; hint box may appear for square_up/call_backup; a `nemesis` signal logs and the face is promoted into the Targets list with the same name |
| F6 | Get into a fistfight or shoot the named ped once (no mission) | Existing T1/T2 flow applies, but the adopted nemesis keeps the name shown on the nameplate (`game deed assault -> <Name>`); with another named ped within ~26 m, a `signal [witness]` line logs, the witness loses standing and appears in the registry |
| F3 | Open **GRUDGE -> PULSE** after F2-F6 | Stat grid shows People known and Nearby faces; Signals section lists recent `meet`/`greet`/`antagonize`/`response`/`witness`/`nemesis` entries with day/hour; Faces you know lists people with standing/disposition and a NEMESIS badge for promoted ones |
| F8 | Walk to the center of your current district (hideout anchor) | Log/notice `Hideout found: <name>` + `signal [hideout]`; hint box `HIDEOUT FOUND`; then walk ~100 m away and try `Hit local gang hideout` in GRUDGE/F4: refused with a get-closer message; back near the anchor the hit works once per day |

## Encounter Flow 2.0 checks (EN1-EN6, alpha.6)

> Watch `vise.log` for `encounter standoff: <Name> - <demand> (nerve N hold/waver/break, variant ...)`, `standoff talk_down`, `standoff provoke`, `standoff expired` and `encounter resolved: <outcome>`. Set `encounter_standoff_seconds = 0` in `enrage_vi_settings` to return to the immediate-fight prompt flow.

| # | Action | Expected |
| --- | --- | --- |
| EN1 | Trigger an encounter (`Trigger ambush now` in F4/GRUDGE) and let the nemesis reach you | Toast/hint shows the location flavor (street/alley/parking lot/diner/waterfront/motel); `encounter standoff` log shows the temper-based demand and nerve state; while near the nemesis the native prompt reads `TALK DOWN <NAME>` (F8 shows phase `standoff`, nerve and demand) |
| EN2 | Press the `TALK DOWN` prompt against a wavering/broken nemesis (e.g. a Drifter at Resentful or a Coward) | Speech plays, toast `... backed down after a standoff.`; encounter resolves as `talked_down`, cooldown 3 days, hate drops 5, no death; prompt and spawned actors are cleaned up |
| EN3 | Press `TALK DOWN` against a hold type (Hothead/Proud, or a Vengeful+ wavering nemesis) | Log `isn't backing down`; prompt switches back to `INTERROGATE <NAME>`; encounter continues as a normal fight |
| EN4 | Press **F9** during the standoff against a broken nemesis (Coward/outnumbered); then try again against a hold type | Broken type: toast `surrendered: +$N, +M product.`, log `-> surrendered`, crew treasury drops, target stays alive with a threaten grudge. Hold type: log `squares up`, prompt becomes `INTERROGATE`, fight continues |
| EN5 | Do nothing during the standoff until the timer expires (~6 s once in range) | Broken nerve: `standoff expired: ... -> backed_down`, toast `lost their nerve and walked away.`; hold/waver: `-> fight`, prompt returns to `INTERROGATE` |
| EN6 | Open **GRUDGE -> PULSE** during a standoff; press `Talk down` or `Provoke / shake down`; toggle `Auto ambush`, `Calm while wanted`, `Fists-only encounters` in LAB | PULSE card shows Standoff badge, demand, nerve and variant; buttons resolve the standoff (or report a refusal); LAB toggles persist across script reload (`enrage_vi_settings`), and F8 shows the settings summary line |

## Wanted/interior calm checks (W1-W2, alpha.6)

| # | Action | Expected |
| --- | --- | --- |
| W1 | Get a wanted star (or use your normal wanted gameplay) and check `vise.log` / try `Trigger ambush now` | Log shows `safety gate: calm hold (wanted N)`; auto-ambushes pause and manual spawn actions are refused with `Action paused: you're wanted. Shake the heat first.`; when the wanted level clears the log shows `safety gate: calm clear (wanted)` and `settling (...s) after wanted`, then normal play resumes |
| W2 | Toggle `Calm while wanted` off in GRUDGE LAB / F4 and repeat W1 | No wanted hold is logged and encounters/actions work while wanted. (Interior hold is hook-only until a verified indoor native is added.) |

## Base-game safety checks (S1-S9)

> These are the live guardrail tests. Save backup first. Watch `Vodka\vise.log` for `[evi] safety gate: paused (...)`, `clear`, `settling (...)`, `settled (...)`, `story scene nearby`, `story scene over`, `world jump` and `save_readonly` / read-only lines.

| # | Action | Expected |
| --- | --- | --- |
| S1 | Trigger an ambush (`Trigger ambush now`), call a recruit, then start a story mission | While the mission is active the log shows `safety gate: paused (mission)`; the active ambush and spawned companions are cleaned up (nemesis/companions gone, prompt removed); no new ambush spawns during the mission; mission cutscenes, objectives and prompts are unaffected; after the mission `safety gate: clear` then `safety gate: settling (2.5s) after mission` appears, no ambush/adoption starts for ~2.5 s, `safety gate: settled (mission)` appears, and mod actions work again |
| S2 | Play through a cutscene and a screen fade/loading transition while free-roaming | No ambush spawn, ped adoption, prompt, name card or native hint box writes from enRAGE VI during cutscene/fade; log shows `safety gate: paused (cutscene)` / `(fade)`, `clear`, then `settling (2.5s) after ...`. If the game leaves scripted mission-entity peds near the player after the scene, the log shows `safety gate: story scene nearby (scripted mission entity) - holding new content up to 900s`; F4/GRUDGE spawn actions report the scripted-scene pause and nothing new spawns until the log shows `safety gate: story scene over (...)` |
| S3 | Find a random event or scripted encounter (e.g. roadside/street event), observe or fight its NPCs | Scripted/random-event peds (`IS_ENTITY_A_MISSION_ENTITY`) are never adopted as nemeses, never deleted or duplicated by the mod, and no `game deed` log is written for them; if one is the nearest ped, a story-scene hold starts and no mod encounter/adoption runs nearby; the event itself still completes normally |
| S4 | During a mission, cutscene, settle window or scripted-scene hold, try F4/GRUDGE actions `Trigger ambush now`, `Call a recruit`, `Simulate assault/killing/kindness` | Actions are rejected/blocked with `Action paused during mission or cutscene.` / `Action paused: settling...` / `Action paused: a scripted scene...` (or the phone result message), no spawns/deeds occur, `safety gate blocked action: <action> (<reason>)` is logged; toggles/status reads still work |
| S5 | While driving or riding a vehicle, wait for auto encounters and try `Trigger ambush now` / `Call a recruit` | Automatic ambush is deferred (`player in vehicle`/deferred log, no spawn); manual ambush and recruit call are rejected with `Get out of the vehicle...` / phone message; after getting out on foot, normal ambush/call works |
| S6 | Hot-reload enRAGE VI script via VISE or quit/reload the save while an ambush or companion exists | Our spawned nemesis/allies/companions and prompt are removed cleanly; no orphaned mod peds or stuck interaction prompts remain; base game cinematics/controls are normal; no Luau errors in `vise.log`; after load/clear the 3 s load grace / 2.5 s settle is logged and no encounter starts immediately |
| S3 | Save and reload mid-story (after a mission starts/completes) with mod state dirty | Story save still loads normally; mission progress intact; mod world loads from its own `enRAGE VI` blobs (`[evi] loaded world`) with no save blob errors or game-save corruption. Optional negative check on a throwaway save only: if one `enRAGE VI` blob is unreadable/corrupt, the log shows `saved world unreadable (...); running read-only`, F8 shows `SAVE READ-ONLY`, auto-save does not overwrite the blobs, and only an explicit Reset world logs `world reset: save writes re-enabled` |
| S8 | Free-roam for 10-15 minutes doing normal activities: missions, random events, wanted/police, shops, vehicles, stock phone | Random events, missions, encounters, wanted state, shops and phone still work normally; no `[evi]` errors; `safety gate`/settle/story-scene lines explain any intentional pauses; no duplicate/missing story NPCs or floating orphaned mod peds |
| S9 | While free-roaming with an active ambush or companions, trigger a fast travel / respawn / long-range teleport (or load a save at a distant location) | Log shows `safety gate: world jump <N>m in <t>s - clearing transient actors`; active encounter cast and prompt are cleaned up and tracking cleared; companions are kept across a jump (dismissed on death/mission busy gate); a 4 s settle follows and no ambush starts until `settled (fast travel / jump)` |

## Core loop tests

| # | Action | Expected |
| --- | --- | --- |
| T1 | Hit/shoot any ambient ped once | Toast `Assaulted <Name>: hate +...`, game hint box + top-center name card with name, temper, rank/faction, traits, quirk, district, trade, hate, temper text, `Needs: <need> | Stress: <n>/100 | Goal: <goal>`, `Routine (morning/afternoon/night): ...`; once hate reaches 25 a `Resentful` tier line appears |
| T2 | Press F8 | Records count increased, top nemeses shows the adopted ped; log `adopted ambient ped as ...`, `game deed assault -> ...`, `prompt:` maybe; **in-world floating name tag** appears above the tracked ped (`<Name> (Calm/Resentful)`) |
| T3 | Finish the ped | Toast/hint `Killed <Name>`; trauma/X-ray wound recorded (`show_xray` logs `XRAY <Name>: ...`, reader panel opens); death chronicle/local news; kin/friend relation hate rises and may fill vacancy via promotion |
| T4 | Save, quit, relaunch, load same save | F8 shows same day/records; adopted record persists; log `loaded world: ...` |
| T5 | Click **Advance world day** | Toast/hint `Day N+1...`; F8 day increments; possible crew-war/promotion/hideout-took-over/street-memorial toasts (`Street memorial for <name> in <district>.` on the day after a kill); hideout product/cash grow; local news republished |
| T6 | Click **Show local newspaper** (Print local newspaper) | Overlay reader panel opens bottom-left with `THE <DISTRICT PAPER> - DAY N` and article headlines/bodies; log gets `NEWS ...` |
| T3 | Click **Show crew hierarchy panel** | Overlay panel lists 8 crews with `agenda <expand/money/revenge/hold>`, `turf N/8`, product/cash/WAR status, every `[Leader]/[Underboss]/[Captain]/[Soldier]` with temper, hate and tier |
| T8 | Click **Print chronicle to log** | Overlay panel `CHRONICLE` with `[Dn] ...` entries and log lines |

## Encounter, prompts and companions

| # | Action | Expected |
| --- | --- | --- |
| E1 | Click **Trigger ambush now** in free roam | Name card + toast + hint `<Name> is coming for you in <district>.`; the nemesis spawns ~22 m behind you and attacks (`TASK_COMBAT_PED`); if its hate is Vengeful/Murderous, 1–2 faction allies spawn alongside it (same combat target, each with a floating tag + taunt bark); F8 shows `ACTIVE ENCOUNTER: <name> (approaching, squad N)`; floating name tag above the nemesis |
| E2 | Walk within ~8 m of the active nemesis while it is still healthy | A native world prompt appears on the nemesis: `INTERROGATE <NAME>`; F8 shows `Prompt: INTERROGATE ...` |
| E3 | Press the interact prompt repeatedly | Each press cycles questions: leader -> stash -> plans -> grudge -> need; toast/hint/log show the answer (`INTERROGATION <name> [question]: ...`); prompt stays |
| E4 | Damage the nemesis until its health is <= 60 (weakened) | Prompt switches to `SPARE & RECRUIT <NAME>`; pressing it turns the nemesis (`<Name> rolls with you now.`), clears the encounter, stops the fight, adds to recruits (`Recruits: 1` in F8) |
| E5 | Click **Call a recruit** | A follower ped spawns beside you, joins your ped group and follows (`companions` count 1 in F8, toast `<Name> joins you.`, hint `RECRUIT ... is rolling with you.`); log `companion spawned: ...` |
| E6 | Let the companion take damage/die or dismiss via **Dismiss companions** | On death: toast `<Name> went down.` and companion removed; dismiss: toast `Companions dismissed.` and follower deleted; F8 `Companions: 0` |
| E3 | Trigger another ambush and kill the nemesis | Toast/hint `You killed <Name>.`; record dead, succession runs, actor cleaned up; log `encounter resolved: killed` |
| E8 | Trigger ambush, run/drive > 85 m away for a few seconds | Toast/hint `<Name> escaped.`; record alive, hate rises, cooldown 2 days |
| E9 | Trigger ambush, then start a story mission | Encounter aborts (`<Name> slipped back into ...`), spawned cast/companions cleaned up, no new ambushes while `vise.story.is_mission_active()` is true; log shows `safety gate: paused (mission)`, `clear` after and then `settling (2.5s) after mission` before new content resumes |

## Gang hideouts, mask, trauma/X-ray, routine, burner messages

| # | Action | Expected |
| --- | --- | --- |
| C1 | In a district with a crew hideout (e.g. spawn in Vice Beach), click **Hit local gang hideout** | Toast `Hit <hideout>: +N product, +$M.`; hint `HIDEOUT HIT`; log `HIT ...`; hideout and crew product/cash drop; leader gets a robbery grudge; local news headline `Stash house hit at ...`; second hit same day fails (`already_hit_today`) |
| C2 | Click **Toggle mask** | Toast `Mask on...`; F8 `Mask: ON`; hitting a ped produces no grudge / `Masked: no witness saw your face.` (use debug Simulate assault); toggle again to restore |
| C3 | Click **Print X-ray wounds** | Panel `X-RAY - <NAME>` and log `XRAY ...` with wound part/kind/severity, scars, routine, hate; `Simulate killing` should add wounds first |
| C4 | Click **Locate top nemesis** | Panel `ROUTINE - <NAME>` with Now/Morning/Afternoon/Night lines and log `ROUTINE ...`; name cards also show a routine line for the current game hour |
| C5 | Use **Interrogate**, **Send peace message**, **Send threatening message**, **Recruit** | Notifications/log/hints show answers, truce/hate changes, or recruit status; peace message caps hate below 25 and sets truce; logs show `MESSAGE ...` |
| C6 | Click **Toggle in-world name tags** | Floating labels stop; toggle again to restore |
| C3 | Click **Reset world** | F8 Day 1, Records 32, 0 nemeses, companions/encounters cleared |

## Voice reuse tests (existing ambient voice acting)

Existing ambient voice contexts are short barks; lines are chosen by the ped's ambient voice. If a ped's voice has no line for a context, nothing plays and the toast/hint/subtitle text still appears. Check `vise.log` for `speech: <kind> -> <context>`.

| # | Action | Expected |
| --- | --- | --- |
| V1 | Trigger ambush and approach the nemesis | On spawn the nemesis plays a `taunt` bark in its own voice; the game may draw its subtitle; log `speech: encounter_start -> taunt` |
| V2 | Press the `INTERROGATE` prompt (or Interrogate menu action on a tracked/active nemesis) | Another `taunt` bark (fresh forced line); our interrogation answer hint appears; log `speech: interrogate -> taunt` |
| V3 | Weaken nemesis, press `SPARE & RECRUIT` | A `thanks` bark from the nemesis before it turns; log `speech: spare_recruit -> thanks` |
| V4 | Hit an ambient ped to adopt it | Victim plays an `insult` bark; log `speech: assault_victim -> insult` |
| V5 | Call a recruit as companion | Companion plays a `greet_friendly` line; log `speech: recruit_spawn -> greet_friendly` |
| V6 | Simulate kindness on a tracked ped (or peace/payoff message on an active/tracked nemesis) | `thanks` bark; log `speech: kindness -> thanks` / `speech: peace -> thanks`; threatening message uses `taunt` |
| V3 | Let a nemesis escape or survive an encounter | Surviving nemesis plays a `taunt` bark before cleanup; log `speech: survivor -> taunt` |
| V8 | Click **Toggle NPC voice reuse** | Toast `NPC voice reuse off/on`; F8 shows `Speech: off/on`; with off, no new speech calls/log lines while hints/subtitles still appear |
| V9 | Try with a different random ped model | Voice differs with the ped's ambient voice; contexts missing from its bank stay silent (text fallback) |

Local AI voice generation for the conversational gaps (interrogation answers, spare/recruit dialogue, death lines, etc.) is scoped in `docs/voice-acting.md` and not part of this build.

## Known limitations to expect in this build

- Ambient adoption uses the nearest ped within 35 m and compares health poll-to-poll (0.5 s). A one-shot kill applies Assault then Killing on consecutive polls. Only one witness (the nearest ped) is tracked.
- Prompts appear only on the active encounter nemesis within ~8 m; interrogation/message/recruit for non-encounter records are still debug-menu actions.
- Companion follow relies on `PED::GET_PED_GROUP_INDEX` / `SET_PED_AS_GROUP_MEMBER` + config flag 222 and relationship group sharing from `vise_helpers` (corroborated in VISE RE docs; in-game confirmation pending). Companions do not yet enter vehicles, ride shotgun or go home; dismiss deletes them. "Roll with me" is the GTA VI-native form of RDR2's "Ride With Me".
- Hideout ownership is core data; a **Hit local gang hideout** action hits the crew hideout in your current district from your position mapping (district centers are approximate authored coordinates). There are no physical hideout guards/interiors, no contraband cargo-run operations and no radar blips yet. No camping, trains, stagecoaches or wagons exist in this mod.
- Trauma/X-ray wounds are deterministic records/panel text, not a rendered kill-camera view.
- Name tags use `debug_draw` world labels; they need the VISE overlay (`enable_overlay = true`).
- Story-save blobs use up to 15 chunks of 3500 bytes + manifest under names `enRAGE VI` and `enRAGE VI 1..N`; falls back to `vise.storage`. An unreadable/corrupt existing blob puts the runtime in read-only mode (no auto-save overwrite) until explicit Reset world.
- Calm windows: 3 s load grace, 2.5 s settle after busy-gate release, 4 s settle after a >200 m jump (clears encounter/cast/prompt, keeps companions), and up to 15 min story-scene hold while the nearest non-owned mission entity stays within 200 m. The story-scene check is best-effort (closest ped only); random-event peds not flagged as mission entities are not detected; no explicit wanted/law, interior or weapon-banned-zone hold yet.
- F8 is assumed free (VODKA defaults F5-F3, F9-F11). If it conflicts, change `pressed_debug` in `mod/lib/evi_runtime.luau` or use the VISE menu.
- Phone app (GRUDGE): one tile only (stock grid has 15/16 slots; VISE 0.9.1 handles custom-app paging if other mods also add tiles). The tile is inserted via VISE's phone script-heap path; the save backup is your safety net for the first run. The app polls the world every 2 s while open and refreshes after each action; `vise.log` includes `[evi] phone action: ...` for dispatched actions and `[phone-kit] input ...` for recognized pad presses. Check `C:\Games\GTA-VI\Vodka\vise.log` for `phone-kit` lines and `Vodka\phone_kit_host.log` if the tile or frames fail. **Mouse clicking is not supported** by phone-kit/iFruit; use D-pad/arrows, controller, or keyboard. The patched phone-kit runtime reads PlayStation pads through the game's own control actions because VISE 0.9.1's `vise.input.pad_connected()` reported false with the DualSense pad on this setup.

## Offline verification (already passing)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<extracted VISE-Developer-SDK>"
python <vise-src>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

## Reporting a problem

Collect your runner folder's `vise.log` lines containing `[evi]` or `Luau`, note the F8 summary (day/records/mask/companions/prompt), and describe the last menu action or prompt you used. Never attach game files, saves or third-party binaries (see `SUPPORT.md`).
