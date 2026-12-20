# Third-Party Notices

enRAGE VI's GRUDGE phone app runs on the **phone-kit** framework by dazacode. phone-kit is a separate third-party mod and is not bundled in this repository's source; `scripts/install-phone-kit.ps1` downloads the official release and verifies its SHA-256 before installing it into a VODKA/VISE folder.

| Dependency | Version | License | Source | Release asset SHA-256 |
| --- | --- | --- | --- | --- |
| phone-kit | 0.3.0 | MIT OR Apache-2.0 | <https://github.com/dazacode/phone-kit> | `85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539` (`dazacode.phone-kit-0.3.0.zip`) |

- phone-kit's license and notice texts are kept in `third_party/phone-kit/` (`LICENSE-MIT`, `LICENSE-APACHE`, `NOTICE.md`).
- phone-kit's `NOTICE.md` records that its render-target approach was worked out by vise-trailer and Palmshift (GPL-3.0), that phone-kit's code for it is its own, and that it contains no Rockstar Games or Take-Two content. Its web host uses Microsoft Edge WebView2, which is part of Windows and not shipped here.
- enRAGE VI's own app under `mod/phone_app/grudge/` (HTML/CSS/JS, `app.json`, and original `icon.png`) is original project code and art. It does not ship Rockstar fonts, icons, or other game assets.
- VISE and VODKA are existing runtime dependencies described in the repository README/SCOPE and are not vendored here.
