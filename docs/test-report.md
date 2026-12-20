# Test Report — 2026-12-19 (expanded build + depth pass + GTA VI-native adaptation + GRUDGE phone app)

## Offline test suite (VISE Mod Test Kit, real Luau plugin + fake game)

Command (from `C:\Games\GTA-VI\enrage-vi`):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<extracted VISE-Developer-SDK>"
# or directly:
& "$ViseSdkRoot\bin\vise-mod-test.exe" "C:\Games\GTA-VI\enrage-vi\mod" `
  --lib "$ViseSdkRoot\scripts\lib" `
  --natives "$ViseSdkRoot\profiles\natives.1.0.2.1.json" `
  --plugin "$ViseSdkRoot\bin\vise-luau.asi" `
  --json "$env:TEMP\evi-test-report.json"
```

Result: **40 passed, 0 failed (21 files)**, duration ~3–4 s (`vise.mod_test_report.v1`).

| File | Tests | Coverage |
| --- | --- | --- |
| `tests/core_identity.test.luau` | 4 | 8 factions × 4 ranks seeded (32 records), identity fields, temper hate multipliers, Resentful/Vengeful/Murderous escalation + cooling/kindness floor, non-witnessed deeds ignored |
| `tests/core_social.test.luau` | 5 | Ambient adoption + relation ties + cap, killing → succession/promotions/backfill, kin grudge inheritance, death chronicle/news, interrogation (leader/stash/plans/grudge), burner messages (peace/threat/payoff), recruit/release |
| `tests/core_encounters.test.luau` | 2 | Encounter eligibility/selection by district/mission/hate/truce/cooldown, one-active rule; outcomes killed/survived/escaped/player_died/aborted + scar on survival + succession on kill |
| `tests/core_world.test.luau` | 2 | 12-day simulation (cooling, faction economies, wars, promotions, newspapers), presenter cards/newspaper/chronicle/debug/faction lines, newspaper reader lines and full faction hierarchy lines |
| `tests/core_expanded.test.luau` | 3 | 8 gang hideouts per crew (product/cash/guards, reveal, hit operation once/day, product/cash loot + leader robbery deed, seizure by crew war), mask hides deeds unless `unmasked`, wound generation/severity/cap + trauma summary, deterministic routines, spare-in-encounter recruit clears active encounter, debug lines with mask/companions/prompt |
| `tests/runtime_core.test.luau` | 2 | Runtime load/new world, nearest-ped tracking, health-drop → ambient adoption + Assault, death → Killing, persistence save + reload; debug actions: assault, kindness, interrogation, peace/threat messages, advance day, chronicle/local news/factions, F8 toggle, recruit, reset |
| `tests/runtime_encounters.test.luau` | 2 | Runtime ambush spawn hook → active encounter → killed / escaped / mission abort; auto-selection after check interval with mission gating |
| `tests/runtime_prompts.test.luau` | 1 | Native prompt created on active nemesis (`INTERROGATE`), presses cycle interrogation questions (leader → stash), weakened nemesis prompt becomes `SPARE & RECRUIT`, pressing it recruits the nemesis, clears the encounter and emits hint/toast/log |
| `tests/runtime_companions.test.luau` | 1 | In-world name tags drawn per tick and hidden by toggle, call recruit spawns companion callback, companion-down detection on poll, dismiss, mask toggle, trauma/routine panels, gang hideout hit action, hierarchy/local news reader panels in overlay state |
| `tests/core_depth.test.luau` | 3 | Needs/stress/goals generated, stress moves with hostile deeds and kindness, `need` interrogation question, presenter card lines; crew agendas valid & shown in hierarchy with turf/product, initial/declared crew wars, street-memorial scheduling + next-day candlelight-vigil chronicle/local news/event, turf counts on hideout seizure; squad allies by hate tier (Resentful 0, Vengeful 1, Murderous 2) drawn from living crew members |
| `tests/runtime_squad.test.luau` | 1 | Runtime ambush at Murderous spawns 2 allies via `spawn_ally` hook, stores handles, speaks taunt on main + both allies, debug line `squad 3`, cleanup clears ally handles and encounter on main death |
| `tests/world_roundtrip_depth.test.luau` | 1 | Codec round-trips needs/stress/goals, crew agendas, declared crew war relations, street memorials and active encounter `ally_ids` deterministically |
| `tests/phone_model.test.luau` | 2 | GRUDGE phone snapshots: pulse stats/chrome/settings, sorted targets, full dossier (backstory, needs/stress/goal, relations, ledger, routine, questions), 8 crews + rosters + local hideout, district paper/chronicle/upcoming street memorial, allies/called state, settings, ping/unknown-function; phone actions: peace message, stash interrogation, hideout hit + once-per-day rejection, recruit/call/dismiss, mask/speech/name-tag/debug toggles, advance day, masked-assault rejection then success |
| `tests/phone_runtime.test.luau` | 1 | Phone event queue/reply path with injected emit: detached/other-app calls ignored, pulse reply, unknown-function error reply, `trigger_ambush` and `reset_world` queued from the phone and executed in the same `Runtime:tick`, active encounter/pulse updates, detach clears inbox |
| `tests/speech.test.luau` | 2 | Existing ambient voice context hashes + interaction mapping (`encounter_start`, `assault_victim`, `interrogate`, `spare_recruit`, `recruit_spawn`, `kindness`, etc.) and exact 0x48-byte `PLAY_PED_AMBIENT_SPEECH_NATIVE` request layout (context, force id, variation, params hash, template qwords) |
| `tests/runtime_speech.test.luau` | 1 | Runtime plays existing ambient contexts on ambush spawn (`taunt`), interrogation press (`taunt`), spare/recruit (`thanks`), tracked assault (`insult`) and kindness (`thanks`) with fresh force ids; toggle speech off/on suppresses and resumes calls; logs `speech: ...` |
| `tests/serialize.test.luau` | 3 | Deterministic RNG; JSON encoder/decoder primitives/objects/arrays; chunked persistence save/load/corruption/missing chunk/empty/too-large |
| `tests/world_roundtrip.test.luau` | 1 | Full world encode/decode round trip on compact `EVIW2` codec (schema 2), deterministic re-encode, bad schema and bad magic refusal |
| `tests/world_roundtrip_legacy.test.luau` | 1 | Legacy `EVIW1` save text (`CAMP`/`FUNERAL` tags, schema 1) decodes into schema 2 hideout/memorial fields and re-encodes as `EVIW2` |
| `tests/world_roundtrip_expanded.test.luau` | 1 | Codec round-trips gang hideouts (product/cash/guards), masked flag, wounds and recruit/cooldown state deterministically |
| `tests/world_budget.test.luau` | 1 | 42-record world fits VISE chunk budget (≤ 15 × 3500 bytes) and round-trips through `evi_persist` |

## Static validation

```powershell
python <vise-src>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

Result: `OK: 11 .luau file(s) checked (0 errors, 0 warnings)` — all 17 native names used resolve in the 1.0.2.1 profile, including the new companion group and speech natives:
`PLAYER::PLAYER_PED_ID`, `ENTITY::GET_ENTITY_COORDS`, `ENTITY::GET_ENTITY_HEADING`, `CLOCK::GET_CLOCK_HOURS`, `PED::GET_CLOSEST_PED`, `ENTITY::GET_ENTITY_MODEL`, `ENTITY::GET_ENTITY_HEALTH`, `ENTITY::DOES_ENTITY_EXIST`, `PED::IS_PED_DEAD_OR_DYING`, `ENTITY::IS_ENTITY_DEAD`, `PED::GET_PED_GROUP_INDEX`, `PED::SET_PED_AS_GROUP_MEMBER`, `PED::SET_PED_CONFIG_FLAG`, `PED::GET_PED_RELATIONSHIP_GROUP_HASH`, `PED::SET_PED_RELATIONSHIP_GROUP_HASH`, `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE`, plus `prompt_helpers`/`game_ui`/`debug_draw` library natives (validated through the VISE shared libs they wrap).

## Phone app verification (non-live)

- phone-kit 0.3.0 release zip downloaded from the official GitHub release; SHA-256 matched `85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539` before installing into `Vodka` (`plugins\phone-kit.asi`, `plugins\PhoneKit\phone-kit-host.exe`, `scripts\phone_kit_runtime.luau`, `scripts\phone_kit\sdk\*`).
- **Host preview (WebView2, no game):** `phone-kit-host.exe --vise <preview folder> --demo --render grudge --frames 3` exited 0, logged `WebView2 started`, `opened grudge`, `phone-kit-host ready` with no page errors, and wrote three 690x1206 JPEG frames showing the GRUDGE shell (iFruit status bar, title, pink rule, single-row tabs, single-column content, footer).
- **Headless Edge CDP harness (mock snapshots, Chromium 158, exact 345x603 CSS viewport at 2x):** 10 cases covering PULSE, TARGETS, TARGET detail, CREWS, WIRE Local/Chronicle/Vigils, ALLIES, LAB and an action-click flow rendered the expected content with zero JS errors, zero horizontal overflow, no offline/fallback view, and toast `Operation complete.` on the action flow. Layout screenshots confirm the single-column large-type design: stacked stat tiles, full-width buttons/rows, horizontally scrollable large tabs, and no clipped content.
- **Input compatibility patch (v3):** `scripts/patch-phone-kit-input.ps1` patches installed `phone_kit_runtime.luau` to enable and read the game's own control actions (`PAD::IS_CONTROL_PRESSED`) in both control groups 0 and 2, including GTA VI's `INPUT_FRONTEND_NAV_*`, `INPUT_FRONTEND_SELECT` and `INPUT_CELLPHONE_CANCEL`, then disable them again so the stock phone does not react; VISE pad fallback, 0.2 s open settle window, repeat and held-B emergency close are kept. Patched runtime passes Luau syntax validation (0 errors; 2 pre-existing phone-kit noop-stub warnings) and offline mod tests remain 40 passed / 21 files. Controller navigation in the live game is pending the next user run.
- WebView2 Runtime found at `C:\Program Files (x86)\Microsoft\EdgeWebView\Application\158.0.4370.61`.

## Deployment verification

- VISE v0.9.1 installed into `C:\Games\GTA-VI\Vodka`; `vise-manage.py doctor` → `Status: HEALTHY (23 ok, 0 warnings, 0 errors)`.
- `scripts\install-phone-kit.ps1` installs phone-kit 0.3.0 into `Vodka` and applies `scripts\patch-phone-kit-input.ps1` to `scripts\phone_kit_runtime.luau`; `scripts\install-to-vodka.ps1` deploys `enrage_vi.luau` + 10 `evi_*.luau` modules to `Vodka\scripts` / `Vodka\scripts\lib` and `mod\phone_app\grudge\*` to `Vodka\scripts\phone_kit\apps\grudge\`; SHA-256 matched after deployment. The installer skips plugin/host copies when the installed bytes already match (so it can run while the game is open).
- Package: `scripts\package.ps1` produces `dist\enrage-vi-poc.zip` + `.sha256` including the GRUDGE app, phone-kit installer tool and third-party notices.

## Not yet verified (requires the game)

- Live in-game behaviour of: the **GRUDGE iFruit tile insertion/launch**, phone-kit handset render-target swap and WebView2 frame streaming, d-pad/A/B/put-away input, every GRUDGE tab/action, `npc_director` spawn, `TASK_COMBAT_PED`, damage/death observation, native prompt rendering/press (`prompt_helpers`), in-world name tag rendering (`debug_draw`), game hint box (`game_ui.hint`), companion group follow behaviour, `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` voice/subtitle playback, `vise.gameui.save_get/save_set` blob persistence, and F4/F8 overlay/menu interactions. Offline tests cover runtime logic with injected hooks/fakes; `docs/manual-test-checklist.md` is the in-game script (starting with phone checks P1–P9, plus hideout/street-memorial/agenda/squad checks and V1–V9 for voice reuse). Local voice generation is scoped only (`docs/voice-acting.md`) and has no code yet.
