# Support

enRAGE VI is an **alpha, work-in-progress** GTA VI story-mode mod for VODKA/larp-family runners on VISE. The mod loads in game on VODKA 0.8.1 + VISE 0.9.1 and is open for testing, but live verification of every flow is still in progress.

## Where to get help

- **Read the docs first:**
  - [README](README.md) — features, controls, install and troubleshooting
  - [Install instructions](INSTALL.md) — VODKA/larp paths, VISE, phone-kit and launchers/tools
  - [Manual test checklist](docs/manual-test-checklist.md) — smoke, GRUDGE P1-P9, safety S1-S9 and feature checks
  - [Safety guardrails](docs/safety-guardrails.md) and [known limits](docs/rdr2-enrage-compatibility-notes.md)
- **Found a bug or want to request a feature?** Open an issue using the templates on the [New Issue](https://github.com/peva3/enrage-vi/issues/new/choose) page.
- **Security issue?** Follow [SECURITY.md](SECURITY.md) and report privately. Do not post exploit details publicly.
- **Check releases and changelog:** [Releases](https://github.com/peva3/enrage-vi/releases) and [CHANGELOG.md](CHANGELOG.md).

## What to include in a bug report

- enRAGE VI version/release tag and whether you used the release zip or a git checkout.
- Runner/launcher and version (VODKA 0.8.1, larp-family build, etc.) and whether VISE 0.9.1 is installed.
- phone-kit version (if the GRUDGE phone app is involved), Windows version and GPU.
- Relevant `vise.log` lines containing `[evi]`, `[phone-kit]` or `Luau`, plus `phone_kit_host.log` for phone host errors.
- Steps to reproduce and whether the issue happens on a fresh save or a loaded save.

**Never attach game files, saves, VODKA/larp binaries or third-party mod binaries.** Back up your save before testing and use a throwaway save when possible.
