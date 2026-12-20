# Security Policy

## Supported versions

enRAGE VI is currently an **alpha / work-in-progress** project. Security fixes
are provided for the latest published alpha release and the current `main`
branch only. Older alpha builds may not receive fixes.

| Version | Supported |
| --- | --- |
| `0.1.0-alpha.2` (latest release) | Yes |
| `main` branch | Yes |
| Older alpha/pre-release builds | No |

## Reporting a vulnerability

**Please do not disclose security issues in a public issue, discussion or pull
request.**

Use GitHub's private vulnerability reporting:

1. Open the repository's **Security** tab.
2. Select **Report a vulnerability**.
3. Describe the issue, impact and steps to reproduce without attaching game
   files, save files, personal data or secrets.

If private reporting is unavailable, open a minimal public issue titled
`Security contact request` with **no vulnerability details** and wait for the
maintainer to provide a private channel.

Include where possible:

- Affected release/tag or commit and file path.
- Which component is affected: mod Luau scripts (`mod/`), GRUDGE phone app
  (`mod/phone_app/grudge/`), installer/input patch (`scripts/`), or release
  packaging.
- Impact and realistic attack scenario.
- Minimal reproduction or proof of concept that does not contain game files or
  third-party binaries.

## Scope

**In scope:**

- `mod/enrage_vi.luau`, `mod/lib/evi_*.luau` and `mod/phone_app/grudge/`
- `scripts/install-to-vodka.ps1`, `scripts/install-phone-kit.ps1`,
  `scripts/patch-phone-kit-input.ps1`, `scripts/package.ps1` and other
  repository tooling
- Release archives and checksums published by this repository
- Save-blob handling that could overwrite, leak or corrupt an existing world
  through a flaw in this mod's own code

**Out of scope (report upstream instead):**

- GTA VI, Rockstar Games or Take-Two services, the game executable, RPF
  archives or Xbox/PS5 builds
- VODKA, larp-family runners, VISE, phone-kit, WebView2 or other third-party
  frameworks (report to their respective maintainers; phone-kit is downloaded
  from its official GitHub release by our installer)
- Antivirus false positives for unsigned native modding tools, or issues that
  require editing game files outside the paths this mod documents
- Social engineering, denial of service against GitHub, or missing best
  practices without a concrete impact

## Safe testing and supply-chain notes

- Test only in offline, single-player Story Mode. Never use modding frameworks
  in GTA Online or any multiplayer service.
- Back up your save before installing or testing an alpha build.
- Download release archives only from the
  [official Releases page](https://github.com/peva3/enrage-vi/releases) and
  verify the published SHA-256 checksum.
- `scripts/install-phone-kit.ps1` downloads phone-kit 0.3.0 from its official
  GitHub release and verifies SHA-256
  `85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539` before
  installing it. Do not use third-party mirrors.
- The GRUDGE app and mod are original code/art; do not add secrets, tokens or
  personal data to issues, logs, commits or the repository.

## Safe harbor

We welcome good-faith security research that respects users' privacy, avoids
destroying data or disrupting services, and gives the maintainer reasonable
time to fix an issue before public disclosure. We will not pursue action
against researchers who follow this policy.
