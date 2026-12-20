# Manual In-Game Test Checklist (VODKA + VISE)

> The offline test suite and static validator already pass (see `docs/test-report.md`).
> This checklist is for the manual run inside GTA VI on VODKA. Nothing here has been run in-game yet by the agent.

## Current deployment state (local machine, 2026-12-19)

- **VISE v0.9.1** installed into `C:\Games\GTA-VI\Vodka` with `vise-manage.py install` (runner bundle `VISE-Runner-Bundle-0.9.1-windows-x64.zip`). `vise-manage.py doctor` reports `HEALTHY (23 ok, 0 warnings, 0 errors)`.
- **enRAGE VI POC** deployed to:
  - `C:\Games\GTA-VI\Vodka\scripts\enrage_vi.luau` (enabled)
  - `C:\Games\GTA-VI\Vodka\scripts\lib\evi_*.luau` (8 modules)
- `vise-manage.py scripts list --target C:\Games\GTA-VI\Vodka` shows `[ENABLED] enrage_vi.luau`.

## Before launching

1. **Back up your save** (copy the save folder/files to a safe place). Story mode only.
2. (Optional) If you want to install on another VODKA folder:
   ```powershell
   # from the enrage-vi repo root
   scripts\install-to-vodka.ps1 -Target "C:\Games\GTA-VI\Vodka"
   ```
3. Launch GTA VI through VODKA normally (launcher **Play**, or `vodka.exe run ... --execute --console series-s`).
4. Wait until you are in free roam story mode (not in a mission, not in the pause menu).

## Smoke test

| # | Action | Expected |
| --- | --- | --- |
| M1 | Look at the game; press **F8** | Dark debug panel top-left: `enRAGE VI | Day N | <district>`, `Records 32`, `Alive 32`, top nemeses list (32 faction members from 8 gangs, hate 0), footer hint at bottom-left |
| M2 | Press **F8** again | Debug panel hides |
| M3 | Open **VISE Menu (F4)** -> **Extensions & Custom Menus** -> **enRAGE VI** | A page titled enRAGE VI with actions: Simulate assault, Simulate killing, Show kindness, Trigger ambush now, Advance world day, Interrogate, Send peace telegram, Send threatening telegram, Recruit, Print chronicle/newspaper/factions, Toggle debug overlay, Reset world |
| M4 | Check `C:\Games\GTA-VI\Vodka\vise.log` | Lines starting with `[evi]` such as `new world created: day 1, 32 records` and `district: ...` appear; no `Luau ... failed` errors from `enrage_vi.luau` |

## Core loop tests

| # | Action | Expected |
| --- | --- | --- |
| T1 | Stand near any ambient ped and hit/shoot them once (non-lethally if possible) | After up to ~0.5 s: toast top-right `Assaulted <Name>: hate +...`, a name card appears top-center with generated name, temper, rank/faction, two traits, quirk, district, trade, hate and tier (Calm -> Resentful only if hate reaches 25) |
| T2 | Open F8 panel | `Records 33`, `Nemeses 1` (if hate >= 25; otherwise records count increased), top nemeses list shows the adopted ped with name/hate; log has `adopted ambient ped as ...` and `game deed assault -> ...` |
| T3 | Finish the ped (kill them) | Toast `Killed <Name>` / `<Name> is dead.`; F8 records/deaths increments; chronicle shows death; if the ped had a kin/friend relation, that relation's hate increases (inspect top list/log or use debug) |
| T4 | Save the game, quit to desktop, relaunch, load the same save | F8 panel shows the same day and record count; the adopted record is still present with the same name/status (loaded world log line in `vise.log`). If story-save blobs are unavailable, it falls back to `vise.storage` and logs it |
| T5 | In VISE Menu -> enRAGE VI, click **Advance world day** | Toast `Day N+1. The city moves on.`; F8 day increments; possible war/promotion toasts; factions with relations <= -60 may skirmish and fill vacancies; `Show newspaper` logs `NEWS The <District Paper>...` edition for the current district |
| T6 | Click **Trigger ambush now** while in free roam (not in a mission) | Name card appears for the highest-hate record; toast `<Name> is coming for you in <district>.`; a ped spawns about 22 m behind you and is ordered to fight you (`TASK_COMBAT_PED`); F8 shows `ACTIVE ENCOUNTER: <name>` |
| T7 | Kill the ambusher | Toast `You killed <Name>.`; encounter clears; record status dead and succession/promotions run; log `encounter resolved: killed` |
| T8 | Trigger another ambush, then run/drive > 85 m away for a few seconds | Toast `<Name> escaped.`; record stays alive, hate rises, cooldown 2 days; encounter actor is cleaned up |
| T9 | Trigger an ambush, then start a story mission (or use a mission save) | Encounter aborts (`<Name> slipped back into ...`); no new ambushes are selected while `vise.story.is_mission_active()` is true |
| T10 | Click **Show kindness** then **Interrogate** / **Send peace telegram** / **Recruit** on the top nemesis | Notifications/log lines show hate changes, leader/supplies/plans/grudge text, truce (`truce_until_day`), or `recruited` status (removed from faction and ambush pool; `Recruits: N` in F8 panel) |
| T11 | Click **Print chronicle to log**, **Print local newspaper to log**, **Print faction status to log** | `vise.log` gets `CHRONICLE [Dn] ...`, `NEWS THE <PAPER> - Day n ...`, `FACTION <name> | leader ... | supplies ... | $...` |
| T12 | Click **Reset world** | Toasts `enRAGE VI world reset.`; F8 shows Day 1, Records 32, 0 nemeses |

## Known limitations to expect in this POC

- Ambient adoption uses the nearest ped within 35 m and compares its health poll-to-poll (0.5 s poll); a one-shot kill still applies Assault then Killing on consecutive polls. Multiple nearby witnesses are not tracked individually yet.
- The runtime uses `a_m_y_skater_01` (VISE-verified model hash) only as a fallback when an adopted ped has no model hash; adopted peds store the model hash returned by `ENTITY::GET_ENTITY_MODEL` and `NpcDirector` spawns from that hash. If the model cannot be streamed, the encounter aborts cleanly and is logged.
- Recruits are records only; they do not yet follow you as AI companions. Interrogation/telegraphs/newspapers are driven from the debug menu and logs, not yet native prompts/phone UI.
- Faction roster targets are 1 Leader, 1 Underboss, 1 Captain, 1 Soldier per faction (32 seeded records) plus up to 16 adopted ambient records (max 48). Daily war simulation can kill and replace members.
- Story-save blobs use up to 15 chunks of 3500 bytes plus 1 manifest under names `enRAGE VI` and `enRAGE VI 1..N`; if the game UI bridge is unavailable the mod falls back to `vise.storage`.
- F8 is assumed free (VODKA's own defaults are F5-F7 and F9-F11). If it conflicts, change `pressed_debug` in `mod/lib/evi_runtime.luau` or use the VISE menu action.

## Offline verification (already passing)

```powershell
# Run the 22 offline tests (fake game, real Luau plugin) using the VISE Developer SDK
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<extracted VISE-Developer-SDK-0.9.1-windows-x64>"

# Strict static validation against the 1.0.2.1 native catalog
python <vise-src>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

## Reporting a problem

Collect `C:\Games\GTA-VI\Vodka\vise.log` lines containing `[evi]` or `Luau`, note the day/record count from F8, and describe the last debug action you clicked.
