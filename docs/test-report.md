# Test Report — 2026-12-19 (expanded build + depth pass + GTA VI-native adaptation + GRUDGE phone app + safety guardrails + RDR2 enRAGE compatibility pass)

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

Result: **58 passed, 0 failed (24 files)**, duration ~3–4 s (`vise.mod_test_report.v1`). `scripts/run-tests.ps1` also runs `scripts/validate-safety.ps1` after the suite.

| File | Tests | Coverage |
| --- | --- | --- |
| `tests/core_identity.test.luau` | 4 | 8 factions × 4 ranks seeded (32 records), identity fields, temper hate multipliers, Resentful/Vengeful/Murderous escalation + cooling/kindness floor, non-witnessed deeds ignored |
| `tests/core_social.test.luau` | 7 | Ambient adoption + relation ties + cap, active-encounter ally pruning protection and no-growth refusal when all ambient slots are recruited, killing → succession/promotions/backfill, multi-seat vacancy repair, kin grudge inheritance, death chronicle/news, interrogation (leader/stash/plans/grudge, including malformed faction/deed data), burner messages (peace/threat/payoff including paid-off clearing and masked), recruit (fills the vacated crew seat via succession)/release |
| `tests/core_encounters.test.luau` | 2 | Encounter eligibility/selection by district/mission/hate/truce/cooldown, one-active rule, unknown-outcome rejection; outcomes killed/survived/escaped/player_died/aborted + scar on survival + succession on kill + world-side kill resolves active encounter |
| `tests/core_world.test.luau` | 2 | 12-day simulation (cooling, faction economies, wars, promotions, newspapers), presenter cards/newspaper/chronicle/debug/faction lines, newspaper reader lines and full faction hierarchy lines |
| `tests/core_expanded.test.luau` | 3 | 8 gang hideouts per crew (product/cash/guards, reveal, hit operation once/day, product/cash loot + leader robbery deed, seizure by crew war), mask hides deeds unless `unmasked`, wound generation/severity/cap + trauma summary, deterministic routines, spare-in-encounter recruit clears active encounter, debug lines with mask/companions/prompt |
| `tests/safety_guardrails.test.luau` | 5 | Safety gate pauses/cleans active encounters, companions, prompts, hints and ambient adoption and blocks spawn/target actions during missions/cutscenes/fades, then holds content for the 2.5 s settle after clear; ambient eligibility excludes mission entities, own companions, vehicles, already-fighting and newly-mission-flagged peds; damage attribution rejects external damage/death, falls back to health-drop when native signal is unavailable, records player one-shot kills; vehicle guard defers auto encounters and blocks action/phone spawning until on foot; masked death of a known nemesis kills without a witnessed killing deed/wounds/hate |
| `tests/safety_calm.test.luau` | 7 | Load grace (3 s) and post-busy settle (2.5 s) hold adoption/encounters and block F4/phone spawn actions until time passes; story-scene hold follows a non-owned mission entity after a cutscene, blocks spawns/phone actions/adoption and releases when it leaves (HUD reads the cached hold without calling native hooks); a scripted scene appearing mid-encounter aborts the encounter and dismisses companions; fast-travel jump clears active encounter/prompt/tracking while keeping companions and settles for 4 s; unreadable saved world enters read-only mode, auto-save and `flush_save()` refuse to write, F8 shows `SAVE READ-ONLY`, explicit Reset world re-enables saves; refused `save_get` fails safe to read-only; gameui save path writes manifest/chunks with the current generation |
| `tests/runtime_core.test.luau` | 2 | Runtime load/new world, nearest-ped tracking, health-drop → ambient adoption + Assault, death → Killing, persistence save + reload, VISE save-generation change reloads the new save's world and settles and resets clock tracking (an earlier hour on the new save does not phantom-advance the day); debug actions: assault, kindness, interrogation, peace/threat messages, advance day, chronicle/local news/factions, F8 toggle, recruit, reset |
| `tests/runtime_encounters.test.luau` | 3 | Runtime ambush spawn hook → active encounter → killed / escaped / mission abort; world-side kill reconcile; auto-selection after check interval with mission gating and post-mission settle deferral; stale async spawn callback cannot attach to a later encounter |
| `tests/runtime_prompts.test.luau` | 1 | Native prompt created on active nemesis (`INTERROGATE`), presses cycle interrogation questions (leader → stash), weakened nemesis prompt becomes `SPARE & RECRUIT`, pressing it recruits the nemesis, clears the encounter and emits hint/toast/log |
| `tests/runtime_companions.test.luau` | 2 | In-world name tags drawn per tick and hidden by toggle, call recruit spawns companion callback, companion-down detection on poll, dismiss, mask toggle, trauma/routine panels, gang hideout hit action, hierarchy/local news reader panels in overlay state; pending companion spawn blocks duplicate calls and is invalidated by busy cleanup |
| `tests/core_depth.test.luau` | 3 | Needs/stress/goals generated, stress moves with hostile deeds and kindness, `need` interrogation question, presenter card lines; crew agendas valid & shown in hierarchy with turf/product, initial/declared crew wars, street-memorial scheduling + next-day candlelight-vigil chronicle/local news/event, turf counts on hideout seizure; squad allies by hate tier (Resentful 0, Vengeful 1, Murderous 2) drawn from living crew members |
| `tests/runtime_squad.test.luau` | 1 | Runtime ambush at Murderous spawns 2 allies via `spawn_ally` hook, stores handles, speaks taunt on main + both allies, debug line `squad 3`, cleanup clears ally handles and encounter on main death |
| `tests/world_roundtrip_depth.test.luau` | 1 | Codec round-trips needs/stress/goals, crew agendas, declared crew war relations, street memorials and active encounter `ally_ids` deterministically |
| `tests/phone_model.test.luau` | 2 | GRUDGE phone snapshots: pulse stats/chrome/settings, sorted targets, full dossier (backstory, needs/stress/goal, relations, ledger, routine, questions), 8 crews + rosters + local hideout, undiscovered non-local hideouts hide stock/guards (`intel = false`), district paper/chronicle/upcoming street memorial, allies/called state, settings, ping/unknown-function; phone actions: peace message, stash interrogation, remote-district hideout rejection, local hideout hit + once-per-day rejection, recruit/call/dismiss, mask/speech/name-tag/debug toggles, advance day, burner message while masked, masked assault rejection with no ambient record created, then success after unmasking |
| `tests/phone_runtime.test.luau` | 1 | Phone event queue/reply path with injected emit: detached/other-app calls ignored, pulse reply, unknown-function error reply, `trigger_ambush` and `reset_world` queued from the phone and executed in the same `Runtime:tick`, active encounter/pulse updates, detach clears inbox |
| `tests/speech.test.luau` | 2 | Existing ambient voice context hashes + interaction mapping (`encounter_start`, `assault_victim`, `interrogate`, `spare_recruit`, `recruit_spawn`, `kindness`, etc.) and exact 0x48-byte `PLAY_PED_AMBIENT_SPEECH_NATIVE` request layout (context, force id, variation, params hash, template qwords) |
| `tests/runtime_speech.test.luau` | 1 | Runtime plays existing ambient contexts on ambush spawn (`taunt`), interrogation press (`taunt`), spare/recruit (`thanks`), tracked assault (`insult`) and kindness (`thanks`) with fresh force ids; toggle speech off/on suppresses and resumes calls; logs `speech: ...` |
| `tests/serialize.test.luau` | 4 | Deterministic RNG; JSON encoder/decoder primitives/objects/arrays; chunked persistence save/load/corruption/missing chunk/empty/too-large; stale `next_id` in a decoded save never reuses an existing record id |
| `tests/world_roundtrip.test.luau` | 1 | Full world encode/decode round trip on compact `EVIW2` codec (schema 2), deterministic re-encode, bad schema and bad magic refusal |
| `tests/world_roundtrip_legacy.test.luau` | 1 | Legacy `EVIW1` save text (`CAMP`/`FUNERAL` tags, schema 1) decodes into schema 2 hideout/memorial fields and re-encodes as `EVIW2` |
| `tests/world_roundtrip_expanded.test.luau` | 1 | Codec round-trips gang hideouts (product/cash/guards), masked flag, wounds and recruit/cooldown state deterministically |
| `tests/world_budget.test.luau` | 1 | 42-record world fits VISE chunk budget (≤ 15 × 3500 bytes) and round-trips through `evi_persist` |
| `tests/world_budget_stress.test.luau` | 1 | Worst-case 48-record world (16 ambient records, capped deeds/wounds/relations) fits the 15 x 3500-byte VISE save budget |

## Static validation

```powershell
python <vise-src>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

Result: `OK: 11 .luau file(s) checked (0 errors, 0 warnings)` — all 28 native names used resolve in the 1.0.2.1 profile and are on the audited safety allowlist: player/entity/ped read queries, cutscene/fade/control safety queries, mission-entity/vehicle/combat/damage attribution guards, companion group/relationship/config setup, and `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE`, plus `prompt_helpers`/`game_ui`/`debug_draw` library natives (validated through the VISE shared libs they wrap).

## Safety guardrail verification (static)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1
```

Result:

```
OK: safety validation passed
  source files checked: 11
  audited native allowlist: 28 natives (all others rejected)
  pure core modules isolated: 8 + evi_phone
  save blob budget: <= 15 chunks + manifest, <= 3500 bytes/chunk
```

- Native allowlist rejects any unaudited `NAMESPACE::NAME` string in the mod source.
- Forbidden base-game mutation patterns (mission flow, player/ped/entity mutation/deletes, pause/clock/weather/time-scale/wanted/shock events, global control disabling) are rejected.
- Pure-core modules (`evi_world`, `evi_data`, `evi_rng`, `evi_codec`, `evi_persist`, `evi_presenter`, `evi_speech`, `evi_json`) must not reference `vise` or game natives; `evi_phone` may only use VISE events.
- `evi_runtime.luau` must keep exactly one guarded `native.call` invocation and the required safety gate/eligibility/calm-window/story-scene/save-readonly markers; `enrage_vi.luau` must configure `initial_settle_seconds`, `settle_seconds` and `jump_settle_seconds`.
- `evi_persist.luau` must keep the 15-chunk + manifest / 3500-byte budget.
- `scripts/patch-phone-kit-input.ps1` may only use the three audited `PAD::` natives, and `install-phone-kit.ps1` must keep applying it.
- The validator runs inside `run-tests.ps1` and `package.ps1`, so a safety regression fails tests and packaging. Runtime behavior is covered by `tests/safety_guardrails.test.luau` + `tests/safety_calm.test.luau` and the S1-S9 manual checks in `docs/manual-test-checklist.md`.

## Phone app verification (non-live)

- phone-kit 0.3.0 release zip downloaded from the official GitHub release; SHA-256 matched `85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539` before installing into `Vodka` (`plugins\phone-kit.asi`, `plugins\PhoneKit\phone-kit-host.exe`, `scripts\phone_kit_runtime.luau`, `scripts\phone_kit\sdk\*`).
- **Host preview (WebView2, no game):** `phone-kit-host.exe --vise <preview folder> --demo --render grudge --frames 3` exited 0, logged `WebView2 started`, `opened grudge`, `phone-kit-host ready` with no page errors, and wrote three 690x1206 JPEG frames showing the GRUDGE shell (iFruit status bar, title, pink rule, single-row tabs, single-column content, footer).
- **Headless Edge CDP harness (mock snapshots, Chromium 158, exact 345x603 CSS viewport at 2x):** 10 cases covering PULSE, TARGETS, TARGET detail, CREWS, WIRE Local/Chronicle/Vigils, ALLIES, LAB and an action-click flow rendered the expected content with zero JS errors, zero horizontal overflow, no offline/fallback view, and toast `Operation complete.` on the action flow. Layout screenshots confirm the single-column large-type design: stacked stat tiles, full-width buttons/rows, horizontally scrollable large tabs, and no clipped content.
- **Input compatibility patch (v3):** `scripts/patch-phone-kit-input.ps1` patches installed `phone_kit_runtime.luau` to enable and read the game's own control actions (`PAD::IS_CONTROL_PRESSED`) in both control groups 0 and 2, including GTA VI's `INPUT_FRONTEND_NAV_*`, `INPUT_FRONTEND_SELECT` and `INPUT_CELLPHONE_CANCEL`, then disable them again so the stock phone does not react; VISE pad fallback, 0.2 s open settle window, repeat and held-B emergency close are kept. Patched runtime passes Luau syntax validation (0 errors; 2 pre-existing phone-kit noop-stub warnings) and offline mod tests remain 58 passed / 24 files. Controller navigation in the live game is pending the next user run. A headless Edge offline smoke check after the alpha.3 JS edits confirmed the page parses, boots without script errors and shows its waiting-for-bridge state.
- WebView2 Runtime found at `C:\Program Files (x86)\Microsoft\EdgeWebView\Application\158.0.4370.61`.

## Deployment verification

- VISE v0.9.1 installed into `C:\Games\GTA-VI\Vodka`; `vise-manage.py doctor` → `Status: HEALTHY (23 ok, 0 warnings, 0 errors)`.
- `scripts\install-phone-kit.ps1` installs phone-kit 0.3.0 into `Vodka` and applies `scripts\patch-phone-kit-input.ps1` to `scripts\phone_kit_runtime.luau`; `scripts\install-to-vodka.ps1` deploys `enrage_vi.luau` + 10 `evi_*.luau` modules to `Vodka\scripts` / `Vodka\scripts\lib` and `mod\phone_app\grudge\*` to `Vodka\scripts\phone_kit\apps\grudge\`; SHA-256 matched after deployment. The installer skips plugin/host copies when the installed bytes already match (so it can run while the game is open).
- Package: `scripts\package.ps1` produces `dist\enrage-vi-v0.1.0-alpha.4.zip` + `.sha256` including the GRUDGE app, phone-kit and mod installers (`tools\install-phone-kit.ps1`, `tools\install-to-vodka.ps1`, `tools\patch-phone-kit-input.ps1`), `README.md`, `INSTALL.md`, `INSTALL.txt`, `LICENSE`, community/security docs, full `docs\` tree, flat checklist/safety/compatibility copies and third-party notices. The release asset `.sha256` is the source of truth for the archive hash.
- Negative validator check: injecting `PLAYER::SET_PLAYER_MODEL` into a temp copy of `evi_runtime.luau` failed validation with both an allowlist violation and a forbidden-mutation violation.

## Live observations so far

- Observed in `Vodka\vise.log`: GRUDGE tile registered and landed on the home grid, `[phone-kit] opened grudge`, frames rendered on the handset, keyboard navigation worked in GRUDGE (arrows/Enter/Backspace), and closing returned to the phone. Controller input and the full GRUDGE P1-P9 flows remain pending.
- Safety checks S1-S9 (mission, cutscene/fade/story-scene hold, random-event/scripted peds, blocked actions, vehicle guard, reload cleanup, save/load + read-only fail-safe, general free-roam, fast-travel jump cleanup) are pending live verification. The RDR2 enRAGE compatibility research is recorded in `docs/rdr2-enrage-compatibility-notes.md`.
- Post-alpha hardening pass (`0.1.0-alpha.1`): fixed masked burner messages and masked ambient-adoption roster pollution, added VISE story-save generation switching + `not_read` read-only handling and removed silent storage mirroring on gameui write failure, aligned GRUDGE/F4 version wording, removed dead helpers and corrected docs that overclaimed live controller confirmation.
- Deep sweep (`0.1.0-alpha.2`): cached safety hold for the HUD render thread (no native calls from `get_overlay_state`), filled crew vacancies on recruit, reset clock tracking on save switch, throttled persistent save-failure logging, hid undiscovered non-local hideout intel, fixed GRUDGE back handling during the reset dialog, and added the worst-case save-budget stress test. Offline result: 49 passed across 24 files; strict Luau + safety validators clean.
- Third sweep (`0.1.0-alpha.3`): refused `save_get` now fails safe to read-only (never mistaken for an empty save); scripted scenes appearing mid-encounter abort encounters/dismiss companions; generation-tagged async encounter/companion spawn callbacks plus pending-companion duplicate-call blocking; world-side encounter reconcile and resolved stat; ambient pruning protects squad allies and refuses cap growth; multi-gap vacancy repair and release-recruit rank; masked death of known records kills without a witnessed deed; stale decoded `next_id` sanitised; interrogation guards malformed faction/deed data; threaten clears paid-off; GRUDGE action refresh, stale-load sequencing, non-bridge error handling, wire-mode focus stability and local-only hideout hits; dead code removed. Offline result: 58 passed across 24 files; strict Luau + safety validators clean; GRUDGE offline headless boot check clean.
- Live-log fix (`0.1.0-alpha.4`, 2026-12-21): the first extended in-game session log showed `safety gate: paused (fade)` with no later `clear` and no tracking/deed/action logs; a temporary read-only live probe confirmed `PLAYER::IS_PLAYER_CONTROL_ON(0)=false` while `PLAYER::IS_PLAYER_PLAYING(0)=true` and the player ped was alive. Removed the misused interaction-validity native from the busy gate/allowlist (28 natives now), added `PED::IS_PED_DEAD_OR_DYING` player-dead check and busy-reason transition logging, and removed the temporary `evi-probe` diagnostic scripts from `Vodka\scripts`. Offline result: 58 passed across 24 files; strict Luau + safety validators clean.

## Not yet verified (requires the game)

- Live in-game behaviour of: controller d-pad/A/B/put-away input in GRUDGE, every GRUDGE tab/action, the base-game safety checks S1-S9, `npc_director` spawn, `TASK_COMBAT_PED`, damage/death observation and native damage attribution, native prompt rendering/press (`prompt_helpers`), in-world name tag rendering (`debug_draw`), game hint box (`game_ui.hint`) suppression during busy/calm holds, companion group follow behaviour, `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` voice/subtitle playback, `vise.gameui.save_get/save_set` blob persistence, and F4/F8 overlay/menu interactions. Offline tests cover runtime logic with injected hooks/fakes; `docs/manual-test-checklist.md` is the in-game script (starting with phone checks P1–P9, safety S1–S9, plus hideout/street-memorial/agenda/squad checks and V1–V9 for voice reuse). Local voice generation is scoped only (`docs/voice-acting.md`) and has no code yet.
