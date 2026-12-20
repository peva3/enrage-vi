# In-Game Phone App — Feasibility, Integration & Style Research

> Research date: 2026-12-19. Scope: how to add an **enRAGE VI phone app** to GTA VI `1.0.2.1` on our VODKA + VISE 0.9.1 stack, what the app should do, and how to match the stock iFruit phone's layout and visual language.
>
> **Status: Tier B is implemented.** The user chose the seamless handset render-target route. The shipped build uses phone-kit 0.3.0 + a WebView2 HTML/CSS/JS app (`mod/phone_app/grudge/`) and the `evi_phone.luau` Luau bridge; see §4.3 for the implementation map and current scope. In-game manual verification is still pending; the save backup should be kept before the first live phone test.

## 1. Executive summary

Adding a phone app is not only possible — it is the most natural primary UI for enRAGE VI on GTA VI. It turns the F4 debug page into an in-world object the player already uses: the **iFruit phone**.

There are two practical implementation tiers in the current GTA VI modding scene:

| Tier | How it draws | Fit for enRAGE VI | Main cost / risk |
| --- | --- | --- | --- |
| **A. VISE tile + PhoneApp overlay** | Real home-screen tile via `vise.gameui.phone.app_add`; app screen drawn by `scripts/lib/phone_app.luau` in the calibrated phone screen rectangle using the VISE DX12 overlay (`enable_overlay = true`) | **Fastest, all-Luau, no new dependencies.** Ships with VISE 0.9.1, which is already in our VODKA install. | Overlay is drawn over the phone rectangle, not on the physical handset texture. Needs phone-rect calibration and input handling. |
| **B. Tile + true handset render target** | Home tile via VISE; while open, a 690x1206 render target is swapped onto the phone entity's screen; app is HTML/CSS/JS rendered by a WebView2 host (phone-kit) or by a custom renderer | **Most seamless.** App appears on the actual phone in the player's hand, catches scene lighting, closes cleanly when the phone is put away. Proven by `phone-kit` apps in the wild. | Extra third-party mod layer (`phone-kit`, MIT/Apache-2.0) + WebView2 host process (300–500 MB while open, 15–30 fps). More moving parts than our current single-script Luau mod. |

**Decision (user):** go straight to **Tier B**, so the app lives on the real handset screen and remains useful for end users. Tier A (VISE `PhoneApp` overlay) was not built; the F4/F8 interfaces remain as fallback/debug controls.

The delivered architecture keeps the game-side data/action layer UI-agnostic: `evi_phone.luau` exposes JSON-safe snapshot builders and an action dispatcher; phone-kit carries calls between the page and Luau and renders the page on the handset's render target.

## 2. What the platform and community actually provide

### 2.1 VISE 0.9.1 phone APIs (our stack)

Sources: local VISE source `docs/ui/phone.md`, `scripts/lib/phone_app.luau`, `scripts/lib/game_ui.luau`, `sdk/luau/vise.d.luau`, `docs/re-deep/phone-3d-apps-1.0.2.1.md`, `docs/re-deep/phone-contacts-1.0.2.1.md`.

**Home tile and launch**
- `vise.gameui.phone.app_add(id, label, icon_key[, stock_id])` adds a custom tile to the phone home grid. `app_remove(id)` removes it. Up to 32 custom apps are tracked; when more apps exist than free slots VISE can cycle or reserve a `Next Page` tile, but the stock grid normally has 15 stock tiles in 16 slots, so **one app tile is the safe choice**.
- A tile uses a 64-bit picture key from `vise.gameui.picture_load(path, name)` (or a stock asset key). Phone tiles are **144x144 panels with 8 units inset**; stock app icons are 128x128 round `blip_app_*` textures. A custom app should ship an **original 128x128 square PNG with round icon art**.
- Tile launches are consumed by calling `GameUI.update()` once per tick (or `vise.gameui.phone.app_poll(id)` directly). `GameUI.phone.app({ id, label, icon_path, on_open })` returns a tile id and invokes `on_open` on press.
- `phone.app_lock(id, true)` gives our tile the stock “not available” line; `phone.app_add(..., stock_id)` can clone a stock app tile to borrow a stock screen.
- `phone.home_apps()`, `unlocked_apps()`, `home_status()`, `selected_app()` inspect the grid; `phone.open_app(id_or_name)` can queue a launch of an ordinary custom app while home inputs are active; `phone.messages()` is read-only.

**Phone lifecycle and overlay targeting**
- `phone.is_open()` is a lock-free check for whether the phone home object is registered; safe on tick and HUD threads.
- `phone.screen_rect()` returns normalized `(x, y, w, h)` phone screen rect; default `0.775, 0.445, 0.175, 0.485` for 16:9. `phone.set_screen_rect(x, y, w, h)` recalibrates for ultrawide/custom aspect.
- `phone.screen_state()` returns lifecycle/focus/overlay status; `phone.overlay_set(token, active, label)` lets a custom app claim overlay ownership of the phone home screen while open (auto-clears on close/unregister/unload).
- `phone.select_watch(hash, on)` / `phone.select_poll(hash)` and `text_override(hash, text)` can turn a stock phone screen row (e.g. Settings) into a native-looking control, but that is not needed for a dedicated app.

**PhoneApp toolkit (`scripts/lib/phone_app.luau`)**
- `PhoneApp.create_app({ id, title, subtitle, theme, rows, uninstallable, on_uninstall, on_back, ... })` builds a clipped, scrollable phone screen with status bar, header, rows (`action`, `toggle`, `choice`, `header`, `info`, `uninstall`), keyboard/gamepad navigation (`UP/DOWN/LEFT/RIGHT/ENTER/BACKSPACE/A/B` via `vise.input`), and `:draw()` inside `vise.ui.on_hud`.
- `PhoneApp.create_canvas(w, h)` gives a live RGBA8 canvas (up to 1024x1024) for custom-drawn content.
- Requires `enable_overlay = true` in `vise.ini` (already true in our `Vodka\vise.ini`).
- Default theme: bg `#0F121A`, header `#1C2133`, accent `#FA478F`, row `#1C212E`, selected `#382E4D`, text `#F2F5FC`, muted `#9EA8C2`, danger `#EB4052`, border `#3D455C`. The default status bar says `VISE OS`; for a seamless iFruit look we should supply our own drawing/theme rather than accepting that label.

**Native call screen and contacts**
- `phone.contact_add/remove/clear/poll/choose` adds callable rows to the Contacts app and intercepts Select/Call; `phone.call_show/call_update/call_end/call_state` overrides the native `UiCallScreen` caller name, status, icon, background and ringing/connected state. This is implemented and ready for a later “burner call / crew contact” feature. Programmatic call-screen launch from a closed phone is not verified; calls should be triggered from the Contacts UI.
- Stock WhatUp/reminder/feed writes (`phone.reminder_add`, `message_send`, `feed_post`, `picture_set`) are still `NOT_SUPPORTED` in the 0.9.1 phone API; wallpaper (`wallpaper_set`) works. Do not plan app features around writing stock texts/reminders/feed.
- `phone_app.luau` / VISE docs warn that home-grid app insertion writes the title's script-heap objects; it is guarded and bounded, but this is a path to test carefully in-game (save backup first).

**Overlay caveat**
- VISE's phone overlay draws inside the screen rectangle; it does not draw into the phone's in-world render target. Tier B exists precisely to solve that.

### 2.2 Community approaches

Researched 2026-12-19:

- **`dazacode/phone-kit`** (MIT/Apache-2.0): the main open-source framework for real GTA VI phone apps. Apps are HTML/CSS/JS loaded from a local folder (`https://app.phone-kit/`); a hidden WebView2 host renders the page at **690x1206**, writes a JPEG only when the page changes, and the Luau runtime puts the newest frame on the **handset's actual render target** by swapping it in with the game's render-target natives. It uses VISE home tiles and `app_poll`, blocks phone controls while open, forwards D-pad/A/B/X/Y and keyboard input, and gives pages a `phone` JS object (`call`, `on`, `emit`, `close`) backed by VISE events. Pages get a controller focus engine and optional **shadcn-vi** components/themes. Built-in calls: `money.get`, `money.move`, `clock`, `notify`, `phone.version`; arbitrary calls go to Luau as `phone_kit.call` and are answered with `phone_kit.reply`.
  - Known limits from its docs: one added tile per app and VISE caps added tiles (8 in its tested VISE 0.5.2; our VISE 0.9.1 tracks up to 32 custom apps and paginates), 16 live pictures shared across mods (phone-kit uses 3 frame slots + one icon per app), ~300–500 MB WebView2 memory once an app opens, 15–30 fps (fine for list/settings apps), requires WebView2 runtime (included with Windows 11), no Rockstar art or fonts.
  - Page details: HTML pages are **345x603 CSS px at 2x** (handset target 690x1206); base stylesheet uses `#0b0b0c` background, `#1a1a1d` surface, `#f4f4f5` text, 15px body, focus outline, `Segoe UI Variable`; shadcn-vi brings 11 themes and controller-ready components. Pages can bundle CSS/JS/fonts; `localStorage`/`IndexedDB` persist; no navigation off `https://app.phone-kit/`.
  - Working apps built on it: `real-garages-vi` (Sunshine Storage & Registry: company, lots, vehicles via phone app), `leonida-registry` (Wing It / Berth Control / Yachts Baby!), phone-kit's Wallet and VI Menu examples. This is the strongest evidence that the approach is production-viable.
- **`vise-apps`** (`bagelshootingvertigo/vise-apps`): because the stock grid has 16 spots and stock apps take 15, a mod adds a folder tile that gathers other VISE mod apps into a 3-column folder. We do **not** need it if we ship one `GRUDGE` tile; it is useful context for keeping our footprint to one tile.
- **`sjackp/nmvi`**: ViceHook-based framework for adding screens to native shop and phone menus; different stack (not VISE), noted as an alternative only.
- **`FruitBasket`** (PS5): an app store/SDK for the iFruit phone with pages, tabs and payload menus. Not usable on our PC/VODKA stack, but confirms the app-page/tab/payload interaction model.
- **Palmshift / vise-trailer**: worked out the render-target swap sequence used by phone-kit (phone entity from the player's right/left hand, `HUD::_GET_ENTITY_RENDER_TARGET_ID`, `GRAPHICS::_ALLOCATE_RENDER_TARGET` / `_UPDATE_RENDER_TARGET_ON_ENTITY`, restore on close). If we build Tier B in-house later, those are the relevant native hooks to RE-verify, not copy-paste.

### 2.3 How the stock GTA VI phone is laid out and styled

Sources: public GTA VI phone guides/screenshots (GTA Bites, AllThings, GTA Vice Guides, GTA6.house, UX News) plus VISE's measured GTA VI UI look (`scripts/lib/ui_kit_look.luau`, `docs/ui/kit.md`, `docs/re-deep/phone-3d-apps-1.0.2.1.md`). These are observations for style matching, not assets to copy.

**Home screen**
- Phone is opened with **D-pad Up**; the game keeps running. Home shows **time + weather/temperature at the top**, a large **Reminders** card with notification count, then a **grid of round app icons** (4 per row), with the selected app's name in a **pill at the bottom** and a focus ring around the icon.
- Stock launch apps include WhatUp, Contacts, Camera, Gallery, Snapmatic, Fitness, News, Weather, Settings; story unlocks include WAiNK, BuckMe, RydeMe, Scooter Bros and Vice City Real Estate. ~10–13 apps visible; **15 stock tiles / 16 grid slots**.
- Icons are 128 px round (`blip_app_*`); tile panel is 144x144 with 8 inset. App name is one short word or two (“WhatUp”, “Contacts”, “Snapmatic”, “WAiNK”, “BuckMe”, “RydeMe”, “Scooter Bros”).
- Our app should **not replace the home screen, wallpaper, or hide stock apps**. It only adds one original round icon and its app screen.

**Inside apps**
- App pages fill the phone screen. Dark near-black/charcoal translucent panels, white primary text, muted grey secondary text, thin low-alpha white dividers, **pink accent** (`#FD8AB4` / `#FF86AE`) for active sliders, switches, detail rules, selected-tab underlines and highlights, rounded cards/tabs, list rows with icons and right-aligned values/chevrons, bottom controller hint strip (`A SELECT`, `B BACK`).
- Titles are **ALL CAPS condensed/heavy with letter spacing**; body text is a regular sans; values are right-aligned; small captions are muted. A selected row gets a clear fill/left bar, not just a colour change.
- Controls: D-pad/arrow keys move, left/right adjust values/change tabs (in many apps), A/Enter selects, B/Backspace goes back (and closes the app from the root). Touch is not used; everything must be reachable with focus navigation.
- The phone is held in the player's hand and the game is live behind it. Apps should be glanceable, list-first and safe against accidental destructive picks.

**Measured GTA VI palette (VISE UI kit measurements on 1.0.2.1)**
| Role | Value | Note |
| --- | --- | --- |
| Primary text | `#F9F9F9` | row words and hint words |
| Dark panel / card | `#20202C` (`rgb 32,32,44`) | pause side panel / info box |
| VI logo pink | `#FF86AE` | brand accent |
| Interactive pink | `#FD8AB4` | sliders, switches, detail rule, tab underline |
| Ink on highlight | `#20202C` | text placed on a light row |
| Muted / footer | `#86868C` | secondary/footer text |
| Locked / off text | `#A5A3A6` (`#A3A3A3` neutral) | disabled rows |
| Divider | `rgba(255,255,255,0.13)` | row lines (`0.20` for the stronger list line) |
| Tab fill / edge | `rgba(255,255,255,0.09)` / `0.20` | page tab chips |
| Switch off | `rgba(255,255,255,0.30)` | toggles |
| Danger | `#FF6467` (phone-kit destructive) / `#EB4052` (VISE PhoneApp danger) | destructive actions only |
| Positive | `#22C55E` / `#00BC7D` | truce/recruit success, used sparingly |

**Recommended GTA VI-native app tokens (to use in our own theme)**
- Background: `#0F1016` (or `#09090B`); cards/rows: `#20202C`; selected: `#382E4D` with a 3 px `#FD8AB4` left bar or a 1.5–2 px pink outline.
- Header: dark translucent strip with **ALL CAPS** title (letter spacing ~0.9–1.6 px), optional subtitle in `#A5A3A6`, and a **2 px pink rule** under the header.
- Body rows: 44–56 CSS px in the 345x603 web design space (phone-kit draws the page at 2x onto 690x1206), 14–16 px horizontal inset, title white, secondary muted, value right-aligned; touch/click not needed; focus row always visible.
- Typography (phone-kit web design space): body 15px/1.35 (avoid text under 13px), headings 22–26px bold, section labels 12–13px uppercase muted; screen padding 22px 16px 28px. The stock phone's titles are condensed/heavy with letter spacing; in HTML use Segoe UI Variable/system font and optionally an open-licensed condensed font bundled with the app (never Rockstar's fonts).
- Status bar: `iFruit` wordmark left, clock/5G/battery right (drawn on our app screen so it blends with the phone; do not put `VISE OS`).
- Footer: compact hint strip `A SELECT   B BACK   LB/RB TABS` (adapt to actual controller glyphs if available).
- Icons: original simple white/pink glyphs in a round badge; no Rockstar-art reuse, no game fonts shipped. Use system UI font (Segoe UI Variable) in HTML; in Tier A the overlay font is VISE's default unless we draw through `ui_kit`/game atlas.

**Reference base theme from phone-kit's plain SDK (match or override with the GTA VI tokens above)**
`--pk-bg #0b0b0c`, `--pk-surface #1a1a1d`, `--pk-line #2c2c31`, `--pk-text #f4f4f5`, `--pk-muted #9a9aa3`, `--pk-radius 14px`, `--pk-pad 16px`, screen padding `22px 16px 28px`, focus outline `2px solid` plus offset. shadcn-vi's default `zinc` dark theme is `#09090B` background, `#18181B` card, `#FAFAFA` text, `#FF6467` destructive; its `rose` primary is `#E11D48`. For a seamless GTA VI look, start from those structures but set our own pink `#FD8AB4` / `#FF86AE` and the measured `#20202C` panel colour.

## 3. Proposed app: `GRUDGE` (working title)

> In-world framing: a street-intel / crew-tracker app on the iFruit phone. The mod's debug/menu functions become an app the player can plausibly have on their phone. All labels can be renamed; the data comes from the existing `World` state.

**One tile, one app.** Add a single home-screen tile labelled **GRUDGE** (short, one word) with an original 128x128 round icon: e.g. a pink/white stylised eye or tally mark on a dark badge. Do not add multiple tiles; expose sub-pages inside the app.

### 3.1 Information architecture (bottom tab bar or LB/RB tabs)

1. **PULSE** — at-a-glance status
   - Day, current district, active encounter state (name, tier, squad size, prompt hint) or “No active encounter”.
   - Top nemesis card (name, crew/rank, hate/tier, stress, need, goal) with shortcut to dossier.
   - Current mask/speech/name-tag state; current companion count; hideouts found count.
   - Quick toggles: Mask, Voice barks, Name tags.
   - If an ambush is active: a “You are being hunted” danger card (in-world flavour; actual fight happens in the world).

2. **TARGETS** — nemeses and records
   - Scrollable list sorted by hate: name, crew/rank, tier badge, district, stress/need. Filter: Top / All alive / Recruited maybe later.
   - Record detail page:
     - Dossier: temper, traits, quirk, trade, faith, family, 2 backstory beats.
     - Grudge: hate bar/tier, last deed, stress/need/goal, scars and trauma/X-ray summary.
     - Routine: now/morning/afternoon/night; action **Set GPS** to the current routine spot (uses `GameUI.map.destination` / custom blip when available).
     - **Send message**: peace / threaten / payoff (with confirm for payoff). Result updates hate/truce and logs to chronicle.
     - **Interrogate**: cycles/asks the five questions when the record is the active/tracked nemesis; otherwise shows latest known answers or explains it must be done in person.
     - **Recruit** when the record is an alive recruit target / weakened encounter; otherwise disabled with reason.
   - This moves the phone's “Messages” metaphor into the mod: burner messages are sent from the `GRUDGE` app instead of a debug menu.

3. **CREWS** — crews, turf and hideouts
   - Eight crew cards: agenda, turf `N/8`, product, cash, active wars, leader.
   - Expand crew roster: Leader / Underboss / Captain / Soldier with temper, hate/tier; selecting a member opens their dossier.
   - **Hideout** section for the current district (or all discovered hideouts):
     - name, owner, district, product, cash, guards, discovered, `last_hit_day`.
     - **Hit hideout** button with loot preview and once-per-day disabled state; result toast and refreshed numbers.
     - **Set GPS** to the hideout district/location when coordinates are available.
   - War status: who is at war, recent war/skirmish headlines; future operation/contraband-run objectives can live here.

4. **WIRE** — news, chronicle, memorials
   - Segmented tabs: **LOCAL** (district newspaper reader: headline list → article body), **CHRONICLE** (recent events), **MEMORIALS** (upcoming/held street memorials and candlelight vigils).
   - This replaces the overlay reader panels with a phone-native reader; in-world reading while walking/driving is the GTA way.

5. **CREW / ALLIES** — recruits and companions
   - List of recruited allies with name, former crew/rank, status.
   - **Call / Roll with me** (calls companion; existing `_call_recruit`), **Dismiss** (`_dismiss_companions`), companion count.
   - Future: laid-up timer, vehicle entry/riding shotgun, send home.

6. **SETUP / LAB** - settings and alpha controls
   - Toggles (voice reuse, in-world name tags, debug overlay/F8 if needed).
   - Alpha test actions, visually separated as “SIMULATION / DEBUG” so the app still feels in-world: Simulate assault, Simulate kill, Show kindness, Trigger ambush now, Advance world day, Reset world (long confirm).
   - About: version, day/records, “enRAGE VI” credit.
   - Uninstall option hides the tile (persist uninstall flag in `vise.storage`) and a way to restore via F4 menu for testing.

### 3.2 Features that fit the phone particularly well (later phases)
- **Burner call screen**: add callable contacts for tracked nemeses/crew leaders (`phone.contact_add` + `phone.call_show`) that show their name and a “burner call” status on the native call UI; the call can trigger a message offer or a taunt. This is the most native-feeling extension beyond the app screen.
- **Map-first actions**: custom blips for discovered hideouts and active nemesis; “Set destination” from a crew/hideout/target card using `GameUI.map.destination` / `map.style`/`map.sprite`.
- **Operation alerts**: when contraband runs / stash spots are added, the phone can show a timed alert card and GPS route. Timed notifier text stays in-app; native reminders are not supported by VISE yet.
- **Home tile notification**: VISE does not currently expose a public API for the tile badge dot; show unread counts inside the app and use game hint/toasts for real-time alerts. If VISE later adds dot/picture APIs, wire them in.
- **Street rep**: district reputation/heat page once we implement it.

### 3.3 What does **not** fit / is blocked now
- Writing stock WhatUp messages, reminders, social feed posts or changing stock picture fields: VISE 0.9.1 returns `NOT_SUPPORTED` for those writers.
- Opening a custom app programmatically from a closed phone: `open_app` works while home inputs are active and custom app is registered; do not rely on launching from the world without the phone UI. Use game hint/toast, not forced app launch.
- Native call-screen launch from a closed phone is unverified; use the callable contact row so the player answers/calls from Contacts.
- Hiding stock apps or replacing the phone home screen: not supported; keep the phone the game's.
- Multiple tiles: avoid; stock grid is 15/16 full and other mods share the remainder. One `GRUDGE` tile.

## 4. How to integrate with enRAGE VI

### 4.1 Tier A architecture (not built — kept as fallback reference)

Add a phone module pair while keeping the pure core clean:

```
mod/
  lib/
    evi_phone_model.luau     -- pure snapshot builders: pulse/targets/crews/wire/allies rows and detail pages (unit-testable)
    evi_phone_ui.luau        -- pure-ish phone layout/state: tabs, selection, rendering calls behind a tiny draw adapter
    evi_phone.luau           -- VISE runtime glue: home tile, PhoneApp or custom draw, input, GameUI.update, open/close lifecycle
  lib/evi_runtime.luau       -- owns PhoneService/actions; exposes snapshot() and phone_action(name, payload)
  enrage_vi.luau             -- wires phone on_tick/on_hud/unload (or evi_runtime requires evi_phone)
```

- **Home tile at runtime start:** after `vise.gameui.available()` and phone bridge check, call `vise.gameui.picture_load("enrage_vi/icons/grudge.png", "evi_grudge_icon")` then `GameUI.phone.app({ id = "enrage_vi_grudge", label = "GRUDGE", icon_key = key, on_open = ... })`. Store tile id, unregister in `on_unload`, release icon picture. On reload, check `vise.gameui.generation()` and re-register if host replaced.
- **Action dispatcher on `Runtime`:** `Runtime:phone_snapshot()` returns a compact table (no ped handles, no functions); `Runtime:phone_action(name, payload)` maps to existing methods: `message`, `interrogate`, `hit_operation`, `recruit`, `call_recruit`, `dismiss_companions`, `locate`, `set_gps`, `toggle_mask`, `toggle_speech`, `toggle_name_tags`, `advance_day`, `simulate_*`, `trigger_ambush`, `reset_world`. Every action marks `dirty` as appropriate and returns `{ ok, text, kind }`. This service can be exercised offline by unit tests without any UI.
- **Input ownership:** when the app is visible, phone navigation uses UP/DOWN/LEFT/RIGHT/ENTER/BACKSPACE and controller D-pad/A/B. While open, avoid F8/F4 conflicts. On `B` at root or `phone.is_open() == false`, hide the app. `PhoneApp.handle_input` already does this; for a custom GTA-styled renderer we replicate the same `vise.input.just_pressed` checks and block phone inputs only while handling.
- **Draw:** `PhoneApp.screen_pixels()` gives the live calibrated rect. If using `PhoneApp.create_app`, pass a custom theme and optionally use `custom_body`; to remove the `VISE OS` status bar and fully match iFruit, implement our own compact renderer (`evi_phone_ui`) with the tokens in §2.3 (status bar, header with pink rule, tabs, rows, focus bar, footer hints, wrapped reader). Clip to the phone rect with `push_clip_rect`/`pop_clip_rect`, keep row count <= 7 visible, use paging/scrolling for long dossiers.
- **Performance:** build snapshots only when the app opens or after an action/day tick; do not scan all 64 records every frame. Keep draw to a handful of rects/texts per frame; no per-pixel loops (20k-step callback budget).
- **Asset packaging:** add `mod/enrage_vi/...` or `mod/assets/enrage_vi/icons/grudge.png`; update `install-to-vodka.ps1` and `package.ps1` (currently copy only `.luau` files) to copy the icon/asset folder and package README/INSTALL references. VISE's `picture_load` reads under the scripts folder (or packages assets); verify path in live test.

### 4.2 Tier B architecture (implemented, seamless handset)

The shipped build uses **Option B1 (phone-kit)** directly; Option B2 remains an in-house fallback if the dependency ever becomes undesirable.

- **Option B1 — depend on `phone-kit` (chosen):** package our app as a phone-kit app (`app.json` with `label`/`entry`/`icon`, `index.html` designed for **345x603 CSS px** drawn at 2x, CSS/JS, 128x128 `icon.png`) and add a small Luau bridge script listening to `phone_kit.call`/`phone_kit.reply` + `vise.events.on("phone_kit.app")`. The bridge delegates to the same `Runtime:phone_snapshot()` / `phone_action()` used by Phase 1. UI is HTML/CSS with `shadcn-vi` (custom theme tokens matching §2.3) and phone-kit's controller focus navigation (D-pad focus, A/Enter click, B/Backspace back, dialog focus trap, `phone.raw` custom cursor option, `phone.on('pad')`). Requires user approval for adding phone-kit as a dependency (MIT/Apache-2.0, third-party plugin + WebView2 host) and a VODKA `plugins/` deploy step; update docs/package/install and licensing notice.
- **Option B2 — in-house renderer:** reuse the same native render-target swap sequence phone-kit documents (`_GET_MOBILE_PHONE_MODEL_FOR_PED`, hand attachment lookup, `_GET_ENTITY_RENDER_TARGET_ID`, `_ALLOCATE_RENDER_TARGET(690,1206,28,false)`, `_UPDATE_RENDER_TARGET_ON_ENTITY`, `SET_TEXT_RENDER_ID` + `ui_kit_draw` drawing, restore original target on close) with our own Luau screen renderer in `ui_kit` style. No WebView dependency, but more native surface and in-game verification; only pursue if we do not want the phone-kit dependency.
- Keep the app's IA, copy and actions identical across tiers so players get the same `GRUDGE` app either way.

### 4.3 What the Tier B build actually contains

- **Dependency:** phone-kit `0.3.0` (SHA-256 `85332443295f42342b239212cfea98dff1822609f5476ad7ac627c6690140539`) installed into VODKA by `scripts/install-phone-kit.ps1`; license/notice texts in `third_party/phone-kit/` and `THIRD_PARTY_NOTICES.md`. WebView2 Runtime 158+ is present on this machine.
- **App (`mod/phone_app/grudge/`):** `app.json` (label `GRUDGE`, entry `index.html`, 128x128 original pink-eye `icon.png`), single-page HTML/CSS/JS. It uses phone-kit's page SDK base style and a simplified single-column phone layout: large tiles and text, full-width rows and buttons (no multi-column stat/button grids), one horizontal scrollable tab strip, custom GTA VI tokens (background `#0b0c11`, surface `#1b1c25`, pink `#fd8ab4`, muted `#bcbac4`, white 3px focus outline, status bar `iFruit`, compact footer). phone-kit handles D-pad focus, Cross/A, Circle/B, dialogs and closing. Tabs: **PULSE**, **TARGETS**, **CREWS**, **WIRE**, **ALLIES**, **LAB**.
- **Luau bridge (`mod/lib/evi_phone.luau` + `evi_runtime.luau`):** `Phone.attach` subscribes to `phone_kit.call`; calls are queued and processed inside `Runtime:tick` (script tick) then answered with `phone_kit.reply`. RPCs: `grudge.ping`, `grudge.pulse`, `grudge.targets`, `grudge.target`, `grudge.crews`, `grudge.wire`, `grudge.allies`, `grudge.settings`, `grudge.action`. Actions: burner messages (peace/threaten/payoff), interrogation questions, recruit, hit hideout, call/dismiss companions, mask/speech/name-tag/debug toggles, simulate assault/kill/kindness, trigger ambush, advance day, reset world.
- **Runtime helpers added:** `_send_message_to`, `_recruit_record_target`, `_hit_hideout`, `_toggle_mask`, `_toggle_speech`, `_toggle_name_tags`, `_toggle_debug`, optional-record-id `_call_recruit`; F4 menu actions reuse the same helpers so phone and menu behave identically.
- **Input compatibility patch (live finding + controller pass):** on this VODKA + Kerosene setup, `vise.input.pad_connected()` reports `false` with a PS5 DualSense pad: VISE 0.9.1's `vise.input.pad_*` only reads XInput or already-opened SDL3 gamepad handles (the runner reads the DualSense through GameInput/SDL3 without giving VISE an opened gamepad handle), so phone-kit 0.3.0's `vise.input.pad_*` loop never saw it. The game's own control actions do see the pad, but phone-kit both disables the actions it would read and only listed older action names. `scripts/patch-phone-kit-input.ps1` patches the installed `phone_kit_runtime.luau` to:
  - read the game's own action families for D-pad, accept, back, X and Y, including GTA VI's frontend UI actions (`INPUT_FRONTEND_NAV_UP/DOWN/LEFT/RIGHT`, `INPUT_FRONTEND_SELECT`, `INPUT_GAME_MENU_SELECT`, `INPUT_SCRIPT_SELECT`, `INPUT_CELLPHONE_CANCEL`);
  - check both control groups 0 (player) and 2 (frontend), since the phone is a frontend UI state;
  - enable the read actions for the current tick, read `PAD::IS_CONTROL_PRESSED`, then disable them again so the stock phone UI does not react behind GRUDGE;
  - keep the VISE pad path when `vise.input.pad_connected()` is true (XInput pads/mods that open SDL3 gamepads), with d-pad auto-repeat, a 0.2 s settle window after opening so the Cross press that launched the tile cannot select something inside the app, a held-B (1.2 s) emergency close, and an `input mode: ...` log line.
  Mouse navigation is not part of the stock iFruit/phone-kit model; keyboard arrows + Enter + Backspace work through phone-kit's keyboard bridge. Controller D-pad + Cross/Circle are wired through the patched game actions, but live controller navigation is still pending confirmation on the next in-game run.
- **Not in this first build (future):** GPS/map destination buttons, callable Contacts/native `UiCallScreen` integration, stock WhatUp/reminder/feed writes (VISE 0.9.1 `NOT_SUPPORTED`), and in-app notes/objectives for physical operations. The original proposal for GPS buttons is deferred until authored coordinates/z-values are verified.
- **Verification:** offline tests in `mod/tests/phone_model.test.luau` and `phone_runtime.test.luau`; host preview rendered via `phone-kit-host.exe --render grudge --demo --frames 3` and headless Edge DOM checks across every tab with mock data; live in-game checklist is `docs/manual-test-checklist.md` section "GRUDGE phone app tests". The script performs 2-second snapshot polling only for the active tab and only re-renders when the JSON snapshot changes.

## 5. Verification plan (implemented and pending live checks)

1. **Offline tests (VISE Mod Test Kit):**
   - `evi_phone_model` snapshot builders for pulse/targets/crews/wire/allies, after messages/hideout hit/day tick/memorial/recruit.
   - Action dispatcher delegates to `World`/`Runtime` and returns expected results; disabled states (hideout hit already done today, message invalid, recruit unavailable).
   - UI state machine: tab switching, selection wrap, scroll bounds, focus skip of non-selectable rows, B at root closes, back returns to tab root; input keys map correctly.
   - Home tile registration uses fake `vise.gameui.phone` hooks; unload removes tile/releases picture; host generation change re-registers.
2. **Static validation:** all new Luau files pass strict validator (native names only from existing profile; `picture_load`/`phone.app_add`/`app_poll`/`is_open`/`screen_rect` are VISE APIs, not game natives).
3. **Manual in-game checklist (new section):**
   - Save backup first. Open phone with D-pad Up; tile `GRUDGE` appears on home grid with original round icon; focus shows label; A opens app; B/put-away closes/hides overlay.
   - In `GRUDGE`: navigate every tab/row with d-pad; trigger a message, hideout hit, recruit/call companion, toggle mask/speech/name tags, open local news/chronicle/memorials, set GPS to routine/hideout (when added); confirm game toasts/logs match F4 menu behavior.
   - Save/reload: tile still appears, app opens, world state persists, no duplicate tiles or leaked icon pictures; reload script in VISE => tile removes/re-adds cleanly.
   - Log checks in `vise.log` for tile add/landing, app open/close, image load, and any `Luau` errors.
4. **Style review in game:** check phone screen rect alignment at the player's display resolution (especially non-16:9), contrast/readability of rows at phone scale, focus bar visibility, header/tab/footers, no `VISE OS` leftover in the final theme.

## 6. Risks, limits and open questions

- **Script-heap writes / stability:** home tile insertion is the riskiest native path in VISE's phone surface. Keep the save backup, test on a disposable save first, and keep a F4 menu/overlay fallback if the tile path fails on our build. VISE 0.9.1 has fixes for phone grids; still verify on our exact install.
- **Overlay availability:** the shipped Tier B app does not depend on the VISE overlay; `enable_overlay = true` only matters for the existing F8 HUD/fallback overlays. (Tier A, if ever used as fallback, would need the calibrated phone rect.)
- **Input conflicts:** D-pad/Enter/Backspace are also phone navigation keys; while the app is open, our script should consume/ignore them appropriately and not also trigger world prompts. `phone.is_open()` is the source of truth; verify put-away closes the app immediately.
- **Grid capacity:** only one tile; if other mods add apps, VISE 0.9.1 handles cycles/pages, but do not add a second enRAGE tile.
- **Third-party dependency (Tier B, chosen by user):** `phone-kit` adds a Rust WebView2 host + C plugin, 300–500 MB memory while open, extra install footprint, and a dependency to track for updates/licensing (MIT/Apache-2.0; notices kept; no Rockstar art/fonts). Pinned to 0.3.0 with SHA-256 verification in `scripts/install-phone-kit.ps1`. If phone-kit or WebView2 fails live, F4/F8 still work and the phone app can be debugged via `Vodka\vise.log` and the phone-kit host log.
- **Stock phone writes unavailable:** no stock WhatUp/reminders/feed writes; don't promise them. Native call screen via contacts is promising but needs live verification.
- **Fonts/art:** do not ship Rockstar icons/fonts. Use an original round icon and system/open-licensed fonts; match layout/colour/spacing rather than copying art.
- **Resolved decisions:** in-world app name is **GRUDGE**, route is **Tier B (phone-kit handset render target)**, first build scope is six tabs (PULSE/TARGETS/CREWS/WIRE/ALLIES/LAB). Open follow-ups are listed in `TODO.md` N9 (GPS, contacts/call screen, in-app operation notes).

## 7. Sources

- Local VISE 0.9.1 source/docs (in `%TEMP%\opencode\vise-src`): `docs/ui/phone.md`, `docs/ui/kit.md`, `docs/re-deep/phone-3d-apps-1.0.2.1.md`, `docs/re-deep/phone-contacts-1.0.2.1.md`, `scripts/lib/phone_app.luau`, `scripts/lib/game_ui.luau`, `scripts/lib/game_ui_native.luau`, `scripts/lib/ui_kit_look.luau`, `scripts/examples/phone_app_arcade.luau`, `sdk/luau/vise.d.luau`, `CHANGELOG.md`, `docs/releases/v0.9.1.md`.
- VISE GitHub: <https://github.com/letilav0/VISE> and `docs/ui/phone.md`.
- phone-kit: <https://github.com/dazacode/phone-kit> (README, `docs/APPS.md`, `docs/DESIGN.md`, `docs/SHADCN-VI.md`, `mod/dazacode.phone-kit/scripts/phone_kit_runtime.luau`, `.../sdk/shadcn-vi/shadcn-vi.css`), site <https://dazacode.github.io/phone-kit/>.
- Real phone-kit apps: <https://github.com/korpsicle/real-garages-vi>, <https://github.com/bradl3y21/leonida-registry> (via gtavimods listing), <https://github.com/bagelshootingvertigo/vise-apps>.
- GTA VI phone layout/app coverage: GTA Bites "GTA 6 Phone Guide: Every App Explained", AllThings "GTA 6 Phone Apps", GTA Vice Guides "GTA 6 Phone Guide", GTA6.house "iFruit", UX News "GTA 6 UI Breakdown", six.mics.dev UI art (`blip_app_*` 128 px round icons).
- PS5 reference (not our stack): <https://github.com/hadobedo/FruitBasket>.
