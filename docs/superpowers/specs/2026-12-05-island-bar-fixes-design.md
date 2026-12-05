# Island and bar fixes (batch 1)

Date: 2026-12-05. Status: awaiting user approval.

## Intent

Seven daily-use annoyances in the island, bar and settings window. Success: each
one is gone, in dark and light themes. Non-goals: new modules, the theme and
wallpaper switcher, other items from the user's notes.

## Changes

1. **Open on Overview.** The island opens on the Overview tab every time it is
   expanded. Explicit requests (`island open <tab>`) still pick their tab.
2. **Close on Esc only.** A click outside no longer closes the expanded island.
   It closes with Esc, or with the click or shortcut that opens it. Other windows
   stay usable while it is open; after using one, click the island before Esc.
   Screenshot tools no longer close it. The launcher and the other interactive
   states keep their current behaviour (the launcher still closes on a click
   outside). Existing automatic closes (password and pairing prompts, countdown,
   critical battery, display prompts) stay.
3. **Tray background.** One rounded capsule behind all tray icons, colored from
   the theme palette: a faint light veil in dark mode, a clearly visible grey in
   light mode. Per-icon hover, press and open-menu highlights stay. No capsule
   without tray items. App icons are not recolored.
4. **Seconds on the dashboard clock.** Small and translucent, next to the big
   clock. The shell ticks every second only while the dashboard is visible.
5. **Digit animation.** When the minute or hour changes, only the digits that
   changed grow briefly in the pill clock. Durations come from `config/`; with
   animations off there is no motion.
6. **Audio visualizer switch.** A toggle in Settings > Bar & Dock, on by default,
   saved with the other bar options. Off: the equalizer is hidden and cava does
   not run.
7. **Scroll bar dragging.** The vertical scroll bar of the settings window must
   follow a mouse drag. Reproduce the bug first, then fix its cause in
   `components/ScrollBar.qml`.

## Approaches

- Island closing: (A) no close on outside click, chosen: works with any
  screenshot or recording tool. (B) keep it and exempt screenshot shortcuts:
  more comfortable, but other tools would still close the island.
- Tray: (1) one circle per icon. (2) one shared capsule, chosen: cleaner look.
  Recoloring icons to one color was rejected: it loses app colors.

## Constraints

- No hex literals or per-widget fonts; colors from `Colors`, sizes from
  `Appearance`.
- Testable rules go in the `*Logic.js` files with qml tests.
- Panels must fit 1366x768.
- If the light capsule still leaves white icons unreadable, report it with a
  screenshot; the fallback (a dark capsule in light mode) needs the user's OK.

## Left to the builder

Exact opacities, sizes, spacing, animation curve and scale, and the toggle's
label and place on the page.

## Revision after the first test (approved by the user)

- **Item 2 replaced.** "Esc only" felt rigid. The control center closes on Esc
  and on a real click outside it: a transparent click catcher on every screen,
  not the focus grab, so losing focus to a screenshot or recording tool keeps it
  open. The closing click does not reach the window below. Locking the session,
  activating a tray icon and invoking a notification also close it.
- **Popups over the dashboard.** Volume, brightness and critical notifications
  show, then the control center returns on the same tab. Not while the pointer
  is on the island (its own sliders must not swap the view).
- **Item 3 revised.** The light capsule is dark (alpha 0.75). Tray icons named
  by the app are taken from the dark variant of the chosen icon theme in both
  modes, so they are always light. Icons the app draws itself are untouched.
