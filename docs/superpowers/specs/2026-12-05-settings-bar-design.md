# Settings phase 4c: Bar and workspaces

## Intent
Let the user choose what the resting bar shows (weather, date, time,
battery), switch the whole island to a notch attached to the top edge, and
tune the bar's geometry and the workspace indicator, from a "Bar & Dock"
settings page with live preview.

## Goals
- Pill content options: temperature, date, time, 12/24 hour clock, battery.
- Notch mode, as in `design/references/bar/images/notch-mode.png`.
- Geometry: top gap, height, horizontal padding, bar opacity.
- Workspaces: minimum number of dots, optional dots in the pill.

## Non-goals
- The dock (it does not exist yet; the page only says it comes later).
- Left or right pills, per-monitor bar settings, reordering pill segments.

## Anti-goals
- The default setup must look as it does today.
- No seams or flicker between the notch body and its top corners.
- No hex literals: colors keep coming from `Colors`.

## Constraints
- 1366x768 screen: every size option is clamped, and the layer surface must
  still fit the largest state plus the notch corners.
- Settings follow the existing draft pattern (preview live, Save / Revert in
  the window's save bar, closing the window reverts).

## Approaches (notch drawing)
- **A, chosen by the user:** one `IslandShape` component draws the whole
  outline (floating or notch). It morphs with the island states and has no
  seams, but fill, border and hover have to be rebuilt on it.
- B: keep the `Rectangle` and glue two corner pieces beside it. Less change,
  but translucent seams, mostly during the spring overshoot.

## Design

### Settings
New domain `bar` (`~/.config/rice/settings/bar.json`, in `Settings.qml`) and
a draft service `services/BarSettings.qml` (same contract as `Look`: `set`,
`save`, `revert`, `resetDefaults`, `dirty`). IPC
`qs ipc call bar get | set <key> <value> | save | revert | reset | dirty`.

| Key | Default | Range |
|-----|---------|-------|
| notch | false | |
| showWeather | false | |
| showDate | false | |
| showTime | true | |
| clock24h | false | |
| showBattery | false | |
| topGap | 6 | 0..16, floating only |
| height | 30 | 24..44 |
| padding | 14 | 8..32 |
| customOpacity | false | false follows Appearance |
| opacity | 0.72 | 0.3..1 |
| pillWorkspaces | false | |
| workspaceMin | 5 | 1..10 |

Out-of-range values from a hand edit are clamped. Sizes pass through the
interface scale like other tokens.

### Pill
Order: equalizer, focus timer, workspace dots, weather (icon + temperature,
band color), date (`Tue 24`), time, battery (icon + percentage). Thin
separators between visible groups (none between equalizer and time). The
equalizer and the focus timer are always leftmost. At least one content
option (dots, weather, date, time, battery) stays on: the last one cannot be
turned off (changed 2026-12-05, user request). Battery is drawn only when
`Power.hasBattery`; it is red at or below the low-battery alert level while
unplugged. Clicking a dot in the pill switches workspace without opening the
control center.

`clock24h` is applied in the `Time` service, so the whole shell (pill,
control center, lockscreen) uses one format.

### Notch mode
`components/IslandShape.qml`: a `Shape` with fill and optional border.
- Floating: rounded rectangle, same radius, fill, border and hover as today.
- Notch: flat top on the screen edge, concave corners ("ears") flaring
  outward at the top, rounded bottom corners. Fill is `Colors.background`,
  fully opaque, no border. Opacity options are disabled in the page.

In notch mode the top gap is 0 and the exclusive zone is the pill height.
It applies to every island state, to `AlertOverlay` and
`NotificationOverlay`, and to `LockOsd`. The tray menu stays a card.
Switching modes does not need a shell restart.

### Settings page
`modules/settings/BarPage.qml`; the sidebar section "Bar & Dock" becomes
ready, with search keywords for the options. Cards: Style (notch, top gap,
height, padding, own opacity), Content (weather, date, time, 24 hour clock,
battery row only on laptops), Workspaces (dots in the pill, minimum dots),
Dock (a line saying it comes in a later module).

## Verification
- Screenshots: pill with every option, notch pill, notch control center,
  launcher, OSD, notification, fullscreen overlay, lock OSD in a preview
  window, light theme, interface scale 1.2.
- Save, revert, reset, closing the window; settings survive a shell restart.
- `qs log` and `hyprctl configerrors` clean.
- User test: real lockscreen, clicks on the page and on the pill dots.

## Left to the builder
Ear radius, exact separator and spacing values, page copy.
