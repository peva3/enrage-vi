# Contributing to enRAGE VI

Thanks for testing and helping improve **enRAGE VI**. The project is in **alpha
(work in progress)**: the mod loads in game on VODKA 0.8.1 + VISE 0.9.1 and is
open for testing, but many live flows are still being verified.

## Reporting bugs and suggesting features

- Use the issue templates on the [New Issue](https://github.com/peva3/enrage-vi/issues/new/choose)
  page. Blank issues are disabled so reports include the details needed to help.
- Include your exact release/commit, runner (VODKA, larp-family or other),
  VISE version, phone-kit version, Windows version, GPU, and whether a save was
  loaded from an existing playthrough or a fresh save.
- Attach only the relevant log lines (`[evi]`, `[phone-kit]`, `Luau` errors from
  `vise.log`, and `phone_kit_host.log` if the phone UI is involved). Redact
  personal paths if you prefer.
- **Never upload game files, `game_scarlett_master.exe`, RPF archives, VODKA/larp
  binaries, save files or third-party mod binaries.** A save backup stays on your
  machine; reproduce on a throwaway or backed-up save.
- For security issues, follow [SECURITY.md](SECURITY.md) instead of opening a
  public issue with exploit details.

## Development setup

Requirements for offline checks:

- Windows PowerShell 5.1+ (or PowerShell 7)
- A VISE 0.9.1 installation or extracted VISE Developer SDK with the offline
  Mod Test Kit (`bin/vise-mod-test.exe`)
- Optional: Python 3 and the VISE source tree's
  `scripts/validate-luau-scripts.py` for strict Luau syntax validation

Run the full offline suite and static safety validator from the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<path to extracted VISE Developer SDK>"
```

Run the safety validator on its own:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1
```

Strict Luau syntax check (when you have the VISE source tree):

```powershell
python <VISE-Repo>\scripts\validate-luau-scripts.py mod\enrage_vi.luau mod\lib --strict --check
```

Build the release archive:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\package.ps1
```

Expected baseline: **58 tests passing across 24 files**, safety validator clean,
strict Luau check **0 errors / 0 warnings**, package built in `dist\`.

## Code and design rules

- **Pure core first:** `evi_world`, `evi_data`, `evi_rng`, `evi_codec`,
  `evi_persist`, `evi_presenter`, `evi_speech` and `evi_json` must not reference
  `vise` or game natives. Runtime/native access belongs in `evi_runtime.luau`;
  `evi_phone.luau` may only use VISE events and JSON-safe data.
- **One guarded native wrapper:** all game native calls go through the single
  `native.call` wrapper in `evi_runtime.luau`. Every native name must be on the
  audited allowlist in `scripts/validate-safety.ps1`.
- **Adding a native or VISE API:** document why it is needed, add it to the
  allowlist, add an offline test for the new path, and keep the change minimal.
  Never add base-game mutation, mission-flow, entity-delete, wanted/time/weather
  or global-control calls.
- **GTA VI-native vocabulary:** use crews, hideouts/operations, product/cash,
  guards, districts, street memorials, burner messages and "roll with me". Do
  not reintroduce RDR2 frontier mechanics (camping, trains, wagons, horses,
  saloons, frontier towns, epilogue).
- **Tests with every behavior change:** keep tests independent and runnable in
  any order; no `time.sleep()`/timer-based test flakiness. Update the relevant
  docs (`docs/architecture.md`, `docs/safety-guardrails.md`,
  `docs/manual-test-checklist.md`, `README.md`) in the same change.
- **Docs stay honest:** distinguish offline-verified behavior from live-tested
  behavior, and record known limits instead of overclaiming.
- **Never commit** game files, `Vodka/`, saves, `dist/`, logs, third-party
  binaries or secrets. `dist/` and local saves are gitignored.

## Pull requests and commits

- Open a focused pull request (one concern per PR) against `main`; keep changes
  reviewable and describe **what changed and why** in the PR template.
- Use Conventional Commits for commit messages, for example
  `fix: guard phone input after closing the app` or
  `feat: add hideout intel to the GRUDGE wire tab`.
- By contributing, you agree that your contributions are licensed under the
  project's [MIT License](LICENSE) and that you have the right to submit them.
- Be respectful and follow the [Code of Conduct](CODE_OF_CONDUCT.md).
