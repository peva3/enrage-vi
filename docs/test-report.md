# Test Report — 2026-12-19

## Offline test suite (VISE Mod Test Kit, real Luau plugin + fake game)

Command (from `C:\Games\GTA-VI\enrage-vi`):

```powershell
& "$ViseSdkRoot\bin\vise-mod-test.exe" "C:\Games\GTA-VI\enrage-vi\mod" `
  --lib "$ViseSdkRoot\scripts\lib" `
  --natives "$ViseSdkRoot\profiles\natives.1.0.2.1.json" `
  --plugin "$ViseSdkRoot\bin\vise-luau.asi" `
  --json "$env:TEMP\evi-test-report.json"
```

Result: **22 passed, 0 failed (9 files)**, duration ~1.0 s (`vise.mod_test_report.v1`).

| File | Tests | Coverage |
| --- | --- | --- |
| `tests/core_identity.test.luau` | 4 | 8 factions × 4 ranks seeded (32 records), identity fields, temper hate multipliers, Resentful/Vengeful/Murderous escalation + cooling/kindness floor, non-witnessed deeds ignored |
| `tests/core_social.test.luau` | 5 | Ambient adoption + relation ties + cap (16 ambient / 64 records), killing → succession/promotions/backfill, kin grudge inheritance, death chronicle/news, interrogation (leader/supplies/plans/grudge), telegrams (peace/threat/payoff), recruit/release |
| `tests/core_encounters.test.luau` | 2 | Encounter eligibility/selection by district, mission flag, hate tier, truce, cooldown, one-active rule; outcomes killed/survived/escaped/player_died/aborted + scar on survival + succession on kill |
| `tests/core_world.test.luau` | 2 | 12-day simulation: grudge cooling, faction supplies/treasury growth, war skirmishes, full hierarchy after deaths, daily newspapers for all 8 districts; presenter cards/newspaper/chronicle/debug/faction lines |
| `tests/runtime_core.test.luau` | 2 | Runtime load/new world, nearest-ped tracking, health-drop → ambient adoption + Assault, death → Killing, persistence save + reload with same record; debug actions: assault, kindness, interrogation, peace/threat telegrams, advance day, chronicle/newspaper/factions log, F8 toggle, recruit, reset |
| `tests/runtime_encounters.test.luau` | 2 | Runtime ambush spawn hook → active encounter → killed / escaped / mission abort / escape; auto-selection after encounter check interval with mission gating |
| `tests/serialize.test.luau` | 3 | Deterministic RNG; JSON encoder/decoder primitives/objects/arrays; chunked persistence save/load/corruption/missing chunk/empty/too-large |
| `tests/world_roundtrip.test.luau` | 1 | Full world encode/decode round trip on compact codec, deterministic re-encode, bad schema and bad magic refusal |
| `tests/world_budget.test.luau` | 1 | 42-record world fits VISE chunk budget (≤ 15 × 3500 bytes) and round-trips through `evi_persist` |

## Static validation

Command:

```powershell
python <vise-src>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

Result: `OK: 9 .luau file(s) checked (0 errors, 0 warnings)` — every native name used (`PLAYER::PLAYER_PED_ID`, `ENTITY::GET_ENTITY_COORDS`, `ENTITY::GET_ENTITY_HEADING`, `CLOCK::GET_CLOCK_HOURS`, `PED::GET_CLOSEST_PED`, `ENTITY::GET_ENTITY_MODEL`, `ENTITY::GET_ENTITY_HEALTH`, `ENTITY::DOES_ENTITY_EXIST`, `PED::IS_PED_DEAD_OR_DYING`, `ENTITY::IS_ENTITY_DEAD`) resolves in the 1.0.2.1 profile.

## Deployment verification

- VISE v0.9.1 installed into `C:\Games\GTA-VI\Vodka`; `vise-manage.py doctor --target C:\Games\GTA-VI\Vodka` → `Status: HEALTHY (23 ok, 0 warning(s), 0 error(s))`.
- `vise-manage.py scripts list --target C:\Games\GTA-VI\Vodka` → `[ENABLED] enrage_vi.luau (4406 bytes)`.
- 48 shared Luau modules detected in `Vodka\scripts\lib` (40 VISE modules + 8 `evi_*.luau` modules).
- Package build: `scripts\package.ps1` produces `dist\enrage-vi-poc.zip` with SHA-256 file.

## Not yet verified (requires the game)

- In-game native behaviour (ped spawning, combat task, damage/death observation, VISE save_get/save_set blob persistence, F4/F8 menu interactions) on VODKA. Follow `docs/manual-test-checklist.md` and record results. Offline tests use injected hooks/fakes for those boundaries.
