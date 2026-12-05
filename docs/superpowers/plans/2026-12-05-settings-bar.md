# Bar & Workspaces Settings Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pill content options, notch mode, bar geometry and workspace options, edited on a "Bar & Dock" settings page with live preview.

**Architecture:** A `bar` settings domain with a draft service `BarSettings` (same contract as `Look`) feeds `Appearance.island`, the pill and `Time`. One `components/IslandShape.qml` draws every island outline (floating or notch). Pure rules live in `services/BarLogic.js` with an offscreen test.

**Tech Stack:** Quickshell 0.3.2, QtQuick / QtQuick.Shapes, qml6 offscreen tests.

**Spec:** `docs/superpowers/specs/2026-12-05-settings-bar-design.md` (reference image `design/references/bar/images/notch-mode.png`).

All QML paths below are relative to `quickshell/.config/quickshell/`.

## Global Constraints

- The default setup looks as it does today.
- No hex literals in QML: colors come from `Colors`. No per-widget `font.family`.
- Defaults and ranges: notch false; showWeather false; showDate false; showTime true; clock24h false; showBattery false; topGap 6 (0..16, floating only); height 30 (24..44); padding 14 (8..32); customOpacity false; opacity 0.72 (0.3..1); pillWorkspaces false; workspaceMin 5 (1..10). Out-of-range values are clamped. Sizes pass through `Appearance.s()`.
- Notch: top gap 0, exclusive zone = pill height, fill `Colors.background` fully opaque, no border. The tray menu stays a card.
- UI strings, code, comments and commits in English.
- 1366x768 screen.
- Never stage the generated theme outputs or the user's `fish` / `vscode` edits already modified in the working tree.

## Review Focus

- Hand-edited `bar.json` with out-of-range or wrong-typed values: the bar stays usable (clamped or default).
- Every pill content option off: the time is still shown.
- Machine without a battery with `showBattery` true in the file: nothing battery-related is drawn, no warning in the log.
- Toggling notch while an island state is open or animating: no leftover gap, seam or clipped corner.
- Weather not loaded (offline) with `showWeather` on: the pill shows `--°C`, not an empty or jumping segment.

---

### Task 1: Bar rules, settings domain and draft service

**Files:**
- Create: `services/BarLogic.js` (`.pragma library`), `services/BarSettings.qml`, `tests/qml/bar_logic_test.qml` (repo root `tests/`)
- Modify: `services/Settings.qml` (domain `bar`, alias `bar`, add to `loaded`), `services/Time.qml`

**Interfaces — Produces:**
- `BarLogic.defaults` (object with the keys above); `BarLogic.sanitize(key, value)` (clamps numbers, rounds integer keys, returns the default for a wrong type)
- `BarLogic.segments(opts, state) -> [string]`, `opts` = draft values, `state` = `{ focus, playing, hasBattery }`; ids in order `"workspaces","focus","weather","date","clock","battery"`; `"clock"` covers equalizer + time
- `BarLogic.showTime(opts, state) -> bool`
- `BarLogic.timeFormats(h24) -> { time, short, ampm }`
- Singleton `BarSettings`: one property per key (draft, sanitized), `dirty`, `set(key, value)`, `save()`, `revert()`, `resetDefaults()`; closing the settings window reverts. IPC target `bar`: `get`, `set <key> <value>` (strings `true`/`false`/numbers converted by the default's type), `save`, `revert`, `reset`, `dirty`

- [ ] **Step 1: Write the failing test** (harness copied from `tests/qml/notif_policy_test.qml`)

```qml
const d = B.defaults;
const none = { focus: false, playing: false, hasBattery: false };
check("default pill", B.segments(d, none), ["clock"]);
check("default time", B.showTime(d, none), true);
check("all on", B.segments(Object.assign({}, d, { pillWorkspaces: true, showWeather: true, showDate: true, showBattery: true }),
    { focus: true, playing: true, hasBattery: true }), ["workspaces", "focus", "weather", "date", "clock", "battery"]);
check("no battery machine", B.segments(Object.assign({}, d, { showBattery: true }), none), ["clock"]);
const off = Object.assign({}, d, { showTime: false });
check("empty pill keeps time", B.showTime(off, none), true);
check("battery only content on desktop", B.showTime(Object.assign({}, off, { showBattery: true }), none), true);
check("time off with date", B.showTime(Object.assign({}, off, { showDate: true }), none), false);
check("time off, playing keeps equalizer", B.segments(Object.assign({}, off, { showDate: true }), { focus: false, playing: true, hasBattery: false }), ["date", "clock"]);
check("clamp", [B.sanitize("topGap", 99), B.sanitize("height", 2), B.sanitize("padding", 12.6), B.sanitize("opacity", 0), B.sanitize("workspaceMin", 50)], [16, 24, 13, 0.3, 10]);
check("wrong type", [B.sanitize("height", "tall"), B.sanitize("notch", "yes")], [30, false]);
check("12h", B.timeFormats(false), { time: "hh:mm AP", short: "h:mm", ampm: "AP" });
check("24h", B.timeFormats(true), { time: "HH:mm", short: "HH:mm", ampm: "" });
```

`timeFormats(false).short` stays "h:mm" with the AM/PM stripped the way `Time.timeShort` does today: verify the current output and keep it.

- [ ] **Step 2: Run it, expect failure** — `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/bar_logic_test.qml` fails on the missing import.
- [ ] **Step 3: Implement** `BarLogic.js`, the `Settings.bar` JsonAdapter, `BarSettings.qml` (watch the saved values through one JSON-string property of all keys; copy the closing-window behavior from `Look`), and `Time` using `BarLogic.timeFormats(BarSettings.clock24h)` (`ampm` is "" in 24h).
- [ ] **Step 4: Run the test**, expect all PASS. Run `pkill -x qs; qs -d`, then `qs ipc call bar get` prints the defaults, `~/.config/rice/settings/bar.json` exists, `set clock24h true` changes the pill time, `revert` restores it; `qs log` clean.
- [ ] **Step 5: Commit** `feat(quickshell): add bar settings domain and draft service`

### Task 2: Pill content and workspace options

**Files:**
- Modify: `modules/bar/PillView.qml`, `modules/bar/WorkspaceDots.qml`, `modules/bar/OverviewTab.qml` and `modules/lock/LockSurface.qml` (only if an empty `Time.ampm` leaves a gap), `config/Appearance.qml`

**Interfaces — Consumes:** `BarLogic.segments`, `BarLogic.showTime`, `BarSettings.*`. **Produces:** `WorkspaceDots.minimum` defaults to `BarSettings.workspaceMin`; `Appearance.island.pillHeight` / `pillPadding` follow the draft; `eventHeight = max(s(40), pillHeight)`, `notificationHeight = max(s(36), pillHeight)`.

- [ ] **Step 1:** `PillView` draws the segments returned by `BarLogic.segments` with a thin separator between visible groups. Weather = `Weather.icon` + `Weather.temperatureText`, band color as `OverviewTab` does it. Date = `Time.dateShort`. Battery = `Power.batteryIcon` + rounded percent; `Colors.red` when `Power.unplugged`, `Settings.notifications.batteryLow > 0` and percent <= it.
- [ ] **Step 2:** Pill dots: reuse `WorkspaceDots` (its clicks must not open the control center).
- [ ] **Step 3: Verify** with `qs ipc call bar set` + `grim`: default pill unchanged; all options on; everything off shows the time; `workspaceMin 8` in pill and footer; height 24 and 44, padding 8 and 32; OSD and notification at height 44; `qs log` clean. Revert.
- [ ] **Step 4: Commit** `feat(quickshell): add pill content and workspace options`

### Task 3: IslandShape and notch mode

**Files:**
- Create: `components/IslandShape.qml`
- Modify: `config/Appearance.qml`, `modules/bar/Island.qml`, `modules/bar/Bar.qml`, `modules/bar/AlertOverlay.qml`, `modules/bar/NotificationOverlay.qml`, `modules/lock/LockOsd.qml`, `modules/lock/LockSurface.qml`

**Interfaces — Produces:**
- `IslandShape` (Item): `property real radius`, `property bool notch: BarSettings.notch`, `property bool hovered`, `readonly property real ear` (0 when floating, else `min(Appearance.island.earSize, height / 2)`), default content in an inner Item clipped to `width` x `height`. Ears are drawn outside the item's bounds, so the root never clips.
- `Appearance.island`: `gap` = notch ? 0 : s(topGap); `earSize` = s(12); `barOpacity` = notch ? 1 : (customOpacity ? draft opacity : Look.opacity). `backgroundOpacity` is unchanged (other surfaces use it).

Path (notch), clockwise, with `e` = ear, `r` = `min(radius, width / 2, height - e)`: start (-e, 0); quarter arc to (0, e), concave; line to (0, height - r); convex arc to (r, height); line to (width - r, height); convex arc to (width, height - r); line to (width, e); concave arc to (width + e, 0); close along the top. Floating: plain rounded rectangle with `radius`, 1 px border `Colors.alpha(Colors.border, 0.6)`.

- [ ] **Step 1:** Build `IslandShape` (`Shape` with `Shape.CurveRenderer`; fill `Colors.alpha(Colors.background, Appearance.island.barOpacity)`; hover = foreground at 0.05, fading with `anim.fast`).
- [ ] **Step 2:** Use it in `Island.qml` (keep the width/height/radius behaviors, the click area and the views), both overlays (window width = view width + 2 * ear, top margin = gap) and `LockOsd` (`transformOrigin: Item.Top` in notch mode; `LockSurface` top margin 0 in notch mode).
- [ ] **Step 3: Verify** floating screenshots match today's. With `bar set notch true`: pill, control center, launcher, OSD, media, notification, `alerts test plug`, fullscreen overlay, lock OSD in a preview window (copy of the config with the surface in a `FloatingWindow`, no real lock), light theme, `look set scale 1.2`; zoom into the ear joints for seams; switch notch while the control center is open; `qs log` clean. Revert.
- [ ] **Step 4: Commit** `feat(quickshell): add notch mode to the island`

### Task 4: Bar & Dock page and docs

**Files:**
- Create: `modules/settings/BarPage.qml`
- Modify: `modules/settings/SettingsWindow.qml` (section ready, page component, `draftDirty`, Revert and Save), `docs/rice-progress.md`, `design/references/bar/brief.md`

**Interfaces — Consumes:** `BarSettings` contract, `SettingsCard`, `SettingRow`, `Toggle`, `StepSlider`, `PillButton`.

- [ ] **Step 1:** Page cards: Style (Notch mode, Top gap, Height, Side padding, Own opacity, Opacity slider; gap disabled in notch mode, both opacity rows disabled in notch mode), Content (Temperature, Date, Time, 24-hour clock, Battery only when `Power.hasBattery`), Workspaces (Dots in the bar, Minimum dots), Dock (one row: "The dock comes in a later module"), and "Reset to defaults" as `AppearancePage` does it. Controls write with `BarSettings.set`.
- [ ] **Step 2:** Sidebar keywords gain "24-hour clock", "Battery in the bar", "Bar height", "Workspace dots"; aliases gain "bateria na barra", "temperatura".
- [ ] **Step 3: Verify** page screenshots (top and scrolled with `settingsView scroll`), save bar appears on `bar set`, save writes `bar.json`, restart keeps values, closing the window reverts, reset works, `qs log` and `hyprctl configerrors` clean. Leave the user's bar at the defaults.
- [ ] **Step 4:** Add the phase entry to `docs/rice-progress.md` (verified / not verified) and a "Decisions for notch mode" section to the bar brief.
- [ ] **Step 5: Commit** `feat(quickshell): add the bar settings page`
