# Installing enRAGE VI (Alpha)

**Status: alpha / work in progress — loads in game on VODKA 0.8.1 + VISE 0.9.1 and open for testing.** Back up your save before installing. Use an offline, single-player Story Mode save; never use modding frameworks in GTA Online or any multiplayer service.

enRAGE VI is a **VISE Luau mod** with a **phone-kit** iFruit phone app. It does not include GTA VI, a compatibility layer or third-party framework binaries in this repository.

## What you need

| Component | Version tested | What it does | Where to get it |
| --- | --- | --- | --- |
| **GTA VI** Xbox Series build | `1.0.2.1` | Story Mode game copy you already own and run offline | Your own game files (never included here) |
| **Runner / layer** | **VODKA 0.8.1** on Windows (tested) | Runs the Xbox build on PC and loads mods | [skuza-oss/vodka](https://github.com/skuza-oss/vodka) |
| larp-family runner | VISE-supported build | Upstream family that VODKA forks; VISE runs on larp-family layers too | Install VISE for your larp-family runner (see VISE docs) |
| **VISE** (VI Script Extender) | `0.9.1` | Required Luau runtime, native bridge, save blobs, F4 menu and phone APIs | [letilav0/VISE](https://github.com/letilav0/VISE) / [VISE docs](https://letilav0.github.io/VISE/) |
| **phone-kit** | `0.3.0` | Required for the GRUDGE iFruit phone app; our installer downloads it from its official release and verifies SHA-256 | Installed by `install-phone-kit.ps1` ([dazacode/phone-kit](https://github.com/dazacode/phone-kit)) |
| **Microsoft Edge WebView2 Runtime** | Current | Renders the GRUDGE phone app; usually already present on Windows 11 | Microsoft / Windows Update |
| **enRAGE VI** | `0.1.0-alpha.3` | This mod | [Releases](https://github.com/peva3/enrage-vi/releases) |

### Common launchers and tools people use right now

- **VODKA launcher + `vodka.exe`** — tested runner for this alpha. Put VISE and the phone-kit files in the same VODKA folder that contains `vodka.exe` and `vise_core.dll`.
- **larp / LarpCity-family layers** — the upstream family VISE supports. Install VISE into that layer's folder first; the enRAGE VI files go into the same `scripts\` and `scripts\lib\` layout. Pass your runner folder with `-Target`. The one-command installers here target the Windows VODKA/larp-folder layout; Linux/Proton larp builds may need VISE's Linux loader steps and manual file copies (see VISE docs).
- **VISE `vise-manage.py` / `Install-VISE.cmd`** — use these to install/repair VISE and run `vise-manage.py doctor --target "<RunnerFolder>"` before installing enRAGE VI.
- **ViceHook / Kerosene / ViceMenu** — optional community menu/trainer stack; **not required** by enRAGE VI. Our F4 fallback menu is VISE's own menu. Coexistence with other mods is not exhaustively tested in alpha.
- **VIper Mod Manager / aVIary / Keystone / other mod managers** — optional; enRAGE VI is not yet packaged as a Keystone/aVIary package. If a manager moves files, keep the VISE paths below intact.

## 1. Install VISE into your runner folder

The **runner folder** is the folder containing the game launcher/runtime (`vodka.exe` on VODKA). After installing VISE it must contain:

```text
<RunnerFolder>\
  vise_core.dll
  xinput1_4.dll            (VISE proxy on Windows; Linux builds use their own loader)
  scripts\lib\npc_director.luau
  scripts\lib\...          (VISE shared libraries)
  plugins\
  mods\
```

Follow VISE's install instructions for your runner. For example with VISE's manager:

```powershell
python vise-manage.py install --target "C:\path\to\Vodka" --bundle VISE-Runner-Bundle-0.9.1-windows-x64.zip
python vise-manage.py doctor --target "C:\path\to\Vodka"
```

Use whatever folder your runner lives in; the examples below use `C:\Games\GTA-VI\Vodka`.

## 2. Install from the release zip (recommended)

1. Download **`enrage-vi-v0.1.0-alpha.3.zip`** and its `.sha256` from
   [Releases](https://github.com/peva3/enrage-vi/releases).
2. Verify the download in PowerShell:

   ```powershell
   Get-FileHash -Algorithm SHA256 .\enrage-vi-v0.1.0-alpha.3.zip
   Get-Content .\enrage-vi-v0.1.0-alpha.3.zip.sha256
   ```

3. Extract the zip to a folder, for example `C:\Games\enrage-vi-alpha`.
4. **Close GTA VI / your runner** before replacing phone-kit plugin files.
5. Open PowerShell in the extracted folder and run the two installers:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\install-phone-kit.ps1 -Target "C:\Games\GTA-VI\Vodka"
   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\install-to-vodka.ps1 -Target "C:\Games\GTA-VI\Vodka"
   ```

   `install-phone-kit.ps1` downloads phone-kit 0.3.0 from its official GitHub release, verifies
   SHA-256 `85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539`,
   installs `phone-kit.asi` + `PhoneKit\phone-kit-host.exe` + `phone_kit_runtime.luau` + SDK, and
   applies the local PS5 controller input patch. It skips identical plugin/host files, so it can
   be re-run safely when the game is closed.
6. Start GTA VI through your runner, load your backed-up Story Mode save, and wait for free roam.
   Open the phone with **D-pad Up**, focus the **GRUDGE** tile and press **Cross / A**.

If Windows blocks downloaded scripts, unblock the extracted files once:

```powershell
Get-ChildItem -Path .\tools\*.ps1 | Unblock-File
```

## 3. Install manually (or from a git clone)

### Option A: git clone

```powershell
git clone https://github.com/peva3/enrage-vi.git
cd enrage-vi
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-phone-kit.ps1 -Target "C:\path\to\Vodka"
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-to-vodka.ps1 -Target "C:\path\to\Vodka"
```

### Option B: copy files by hand

Install VISE and phone-kit first (step 1 and `tools\install-phone-kit.ps1`), then copy:

| From the release zip | To your runner folder |
| --- | --- |
| `scripts\enrage_vi.luau` | `<RunnerFolder>\scripts\enrage_vi.luau` |
| `scripts\lib\evi_*.luau` (10 files) | `<RunnerFolder>\scripts\lib\evi_*.luau` |
| `scripts\phone_kit\apps\grudge\*` (`app.json`, `index.html`, `icon.png`) | `<RunnerFolder>\scripts\phone_kit\apps\grudge\` |
| `tools\install-phone-kit.ps1` + `tools\patch-phone-kit-input.ps1` | Run with `-Target "<RunnerFolder>"` (installs phone-kit + patch) |

After the phone-kit installer runs, your runner folder should also contain:

```text
<RunnerFolder>\plugins\phone-kit.asi
<RunnerFolder>\plugins\PhoneKit\phone-kit-host.exe
<RunnerFolder>\scripts\phone_kit_runtime.luau   (patched for PS5/game-control input)
<RunnerFolder>\scripts\phone_kit\sdk\phone-kit.js
<RunnerFolder>\scripts\phone_kit\sdk\phone-kit.css
```

Do **not** delete VISE's own `scripts\lib` files or phone-kit's runtime/SDK files.

## Where the files go (quick map)

```text
<RunnerFolder>\
  vodka.exe / larp runner files
  vise_core.dll
  xinput1_4.dll
  plugins\
    phone-kit.asi
    PhoneKit\phone-kit-host.exe
  scripts\
    enrage_vi.luau                 <- mod entry point
    phone_kit_runtime.luau         <- from phone-kit installer + patch
    lib\
      evi_codec.luau
      evi_data.luau
      evi_json.luau
      evi_persist.luau
      evi_phone.luau
      evi_presenter.luau
      evi_rng.luau
      evi_runtime.luau
      evi_speech.luau
      evi_world.luau
      ... VISE's own libraries (npc_director.luau, etc.)
    phone_kit\
      sdk\phone-kit.js
      sdk\phone-kit.css
      apps\grudge\app.json
      apps\grudge\index.html
      apps\grudge\icon.png
```

## First launch checks

1. Open `<RunnerFolder>\vise.log` if you want to watch the mod load. Look for:
   - `[evi] phone bridge: attached`
   - `[phone-kit] 0.3.0 loaded`
   - `[phone-kit] app grudge on the home screen`
   - `[evi] safety gate: settling (3.0s) after loading` then `[evi] safety gate: settled (loading)`
   - `[evi] loaded world: ...` or `[evi] new world created: ...`
2. In game:
   - **D-pad Up** opens the phone; focus **GRUDGE**, press **Cross / A**.
   - **F8** toggles the debug panel (off by default; no persistent bottom-left hint).
   - **F4** opens VISE Menu → **Extensions & Custom Menus** → **enRAGE VI** for fallback actions.
3. Run the manual checklist in [docs/manual-test-checklist.md](docs/manual-test-checklist.md) (smoke M1-M4, GRUDGE P1-P9, safety S1-S9).

## Updating and uninstalling

- **Update:** close the game, run the new release's `tools\install-phone-kit.ps1` (if phone-kit version changed) and `tools\install-to-vodka.ps1`. Your `enRAGE VI` save blobs are kept per save; world data stays compatible within the `EVIW2` schema.
- **Uninstall:** delete `<RunnerFolder>\scripts\enrage_vi.luau`, the `evi_*.luau` files listed above and `<RunnerFolder>\scripts\phone_kit\apps\grudge\`. Leave VISE and phone-kit in place if other mods use them. Remove phone-kit only if nothing else needs it. Existing `enRAGE VI` save blobs are harmless but remain in your save unless overwritten/reset.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Installer says VISE is not installed | `vise_core.dll` and `scripts\lib\npc_director.luau` must exist in `<RunnerFolder>`; install/repair VISE first and run `vise-manage.py doctor` |
| GRUDGE tile missing | `vise.log` should show `[evi] phone bridge: attached`, `[phone-kit] 0.3.0 loaded`, `app grudge on the home screen`; check `phone_kit_host.log` and that WebView2 is installed |
| Phone opens but controller does nothing | Check `vise.log` for `[phone-kit] input mode: ...`; re-run `install-phone-kit.ps1` so the input patch is applied; keyboard arrows/Enter/Backspace work as a fallback |
| Phone screen stuck | Hold **Circle / B** for ~1.2 s to force-close, or put the phone away; keyboard Esc/Backspace also backs out |
| Mod doesn't appear in game | Confirm the entry is `<RunnerFolder>\scripts\enrage_vi.luau` (not inside a nested `scripts\scripts` folder) and check `vise.log` for `Luau` errors |
| Save warning / `SAVE READ-ONLY` in F8 | The existing `enRAGE VI` blob was unreadable; the mod refuses to overwrite it. Restore a save backup or use Reset world in the GRUDGE Lab / F4 menu to start fresh |
| Game or runner issue | Close the game before replacing plugin binaries; verify the release SHA-256; keep `save-backups` outside the repo |
