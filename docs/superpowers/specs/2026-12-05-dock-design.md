# Dock

## Intent
A dock for the Quickshell rice: pinned and running apps on a screen edge,
out of the way until wanted, with macOS-style magnification on hover.

## Goals
- Pinned apps plus running unpinned apps, one icon per app.
- Position: bottom, left or right.
- Two modes: Fixed (always visible, reserves space) and Dynamic (hidden,
  appears when the pointer touches the edge).
- An "all applications" button that opens the launcher in the island.
- Magnification: icons grow with pointer proximity and push their neighbors.
- Pin, unpin, close from a right click menu; drag to reorder.
- Options on Settings > Bar & Dock with live preview.

## Non-goals
- Window previews, notification badges, folders, trash, dropping files.
- An "hide only when a window overlaps" mode.
- Per-monitor dock settings or pinned lists.

## Anti-goals
- The dock must never steal clicks outside its visible shape (or the
  edge strip while hidden).
- No flicker or lost hover while showing and hiding.
- No hex literals; colors, fonts and motion come from `Colors` and `Appearance`.

## Constraints
- 1366x768 screen; the bar reserves the top. A vertical dock must fit the
  remaining height, so icons shrink when they do not fit.
- Hyprland with a Lua config; Quickshell 0.3.2.

## Approaches
- **A. One window (chosen).** One transparent layer surface per screen on
  the chosen edge, sized with headroom for zoom, label and menu. The input
  mask covers the dock, or a thin strip while hidden. Continuous slide
  animation and no hover handoff; needs a careful mask and blur rule.
  Same pattern as `Bar.qml`.
- **B. Trigger strip plus a separate dock window.** No large surface while
  hidden, but risks flicker and lost hover, and two states to keep in sync.
- Rejected: an external dock such as nwg-dock-hyprland (outside the shell
  and its settings, magnification not ours).

The user picked A.

## Behavior

### Content
Order: apps button, pinned apps, separator, running unpinned apps (in the
order they first appeared). The separator exists only when both groups do.
Windows from all workspaces count. Window classes map to desktop entries
with `DesktopEntries.heuristicLookup`; a class with no entry gets a
fallback icon and cannot be pinned. A pinned id whose entry is missing is
hidden but kept in the file.

### Indicators
Up to three dots per running app, on the screen-edge side of the icon. The
dots of the focused app use the primary color.

### Pointer
- Left click: not running, launch it (`Apps.launch`, so usage counts).
  Running and unfocused, focus its last used window, switching workspace.
  Already focused, focus its next window.
- Middle click: launch a new instance (builder's call).
- Right click: menu with Pin or Unpin, New window, Close (all its windows).
  It closes on outside click, Esc or a chosen entry.
- Hover: magnification and a label with the app name.
- Apps button: opens the launcher on the Apps tab in the island of the
  same screen.

### Drag
Dragging a pinned icon reorders it. Dragging a running unpinned icon into
the pinned group pins it there (builder's call). Dragging out of the dock
changes nothing.

### Magnification
Smooth (cosine) falloff over about two and a half icons on each side. The
dock grows along the edge to make room; the magnified icons overflow the
background away from the edge, as on macOS. Off when shell animations are
off or the strength is 1.0.

### Modes
- Fixed: always visible; the exclusive zone covers the resting dock and its
  edge gap, not the zoom headroom.
- Dynamic: no exclusive zone. A 2 px strip along the dock's length reveals
  it after a short delay; it slides out shortly after the pointer leaves.
  It stays while a menu is open or a drag is running.
- Fullscreen windows cover the dock in both modes (builder's call).

## Settings
Domain `dock` (`~/.config/rice/settings/dock.json`), defaults declared in
the adapter like the `bar` domain.

| Key | Values | Default |
|---|---|---|
| enabled | bool | true |
| mode | fixed, dynamic | dynamic |
| position | bottom, left, right | bottom |
| iconSize | 28 to 56 | 40 |
| magnification | 1.0 to 2.0 | 1.5 |
| appsButton | bool | true |
| edgeGap | 0 to 120, distance from the screen edge | 6 |
| fullWidth | bool, background spans the whole edge, no rounding | false |
| customOpacity | bool, off follows the panel opacity | false |
| opacity | 0.3 to 1, dock background | 0.72 |
| pinned | list of desktop ids | empty |

All keys except `pinned` follow the draft pattern of `BarSettings`
(preview, Save, Revert). `pinned` is saved at once, because it is edited on
the dock itself. The Dock card on `BarPage.qml` replaces the placeholder:
enable, mode, position, icon size, magnification, apps button.

## Structure
- `modules/dock/`: `Dock` (windows, mask, reveal state), `DockItem`
  (icon, dots, label), `DockMenu`.
- `services/DockApps.qml`: the item list, launch, focus, cycle, close, pin,
  reorder. `services/DockSettings.qml`: draft and IPC.
- `services/DockLogic.js`: grouping, cycling, reordering, magnification
  sizes, fit-to-length and value ranges; tested in
  `tests/qml/dock_logic_test.qml`.
- `ShellState` carries the "open the launcher on this screen" request from
  the dock to `Bar.qml`.
- `hypr/.config/hypr/lua/rules/layers.lua`: rule `rice-dock`, same as
  `rice-bar` (no_anim, blur, ignore_alpha).
- IPC `qs ipc call dock reveal|conceal|toggle|pin <id>|unpin <id>|get <key>|
  set <key> <value>|save|revert`.

## Verification
Logic test; clean `qs log`; screenshots in the three positions and both
modes; `hyprctl monitors` reserved area in Fixed; launcher opening from the
apps button. Hover feel, drag and clicks need the user's test.

## Left to the builder
Delays, durations, spacing, menu layout and the glyph of the apps button.
