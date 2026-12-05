# Settings phase 5: Displays - design

Date: 2026-12-05. Brief: `design/references/settings/brief.md` (phase 5).

## Intent

The user presents work at university on a projector, plugged into the
laptop's HDMI port, and will also use a TV at home. Today monitors are a
hand-written `hl.monitor` for `eDP-1` in `hypr/lua/config/monitors.lua`;
plugging something in gives Hyprland's `auto` placement and nothing else.
The goal: plugging a screen in "just works" (a known setup comes back by
itself, an unknown one asks one quick question), and every display setting
from the brief can be changed live from Settings > Displays without ever
leaving the user with a black screen.

Success: at university, plug the projector, pick "Mirror" in the popup,
present; next time with the same projector it mirrors by itself. At home
the TV extends the desktop at its arrangement, resolution and brightness.

## Goals

- Detect outputs live (hotplug), including projectors and TVs.
- Per output: enable/disable, resolution, refresh rate, scale, rotation,
  position (arrangement), mirror, brightness, VRR and HDR when supported.
- A primary display.
- Profiles: the layout of each set of connected screens is remembered and
  re-applied when the same set appears.
- A quick projection popup (Win+P style): Mirror / Extend / External only /
  Laptop only. Opens by itself for an unknown set and with SUPER+P.
- Settings > Displays page: arrangement canvas + per-output cards.

## Non-goals

- Night light per monitor (NightLight stays as is).
- Color calibration, ICC profiles, custom modelines.
- Per-monitor workspace rules editor (workspaces stay as today).
- Wallpaper changes beyond giving a new output the current wallpaper (the
  Wallpaper page already handles per-output images and mirror).

## Anti-goals (failure even if it works)

- Any path that leaves every output disabled or on an unsupported mode with
  no way back. Risky changes revert by themselves unless confirmed.
- Two sources of truth for monitor layout (no kanshi, no generated Lua).
- The popup appearing for a set it already knows, or during the lockscreen.

## Constraints

- Hyprland 0.57.2, Lua config. Monitor rules via `hl.monitor({...})`;
  verify every field name (`output`, `mode`, `position`, `scale`,
  `transform`, `mirror`, `vrr`, `disabled`, HDR/colour-management fields,
  `desc:` matching) against the wiki for 0.57 before writing them.
- Only `eDP-1` (Lenovo, 1366x768@60, no VRR/HDR, no DDC) is available while
  building. Ports `HDMI-A-1`, `DP-1`, `DP-2` exist. Multi-monitor paths are
  tested by the user on 2026-12-06 (TV, HDMI) and later at university.
  Anything not testable here must be listed as "Not verified".
- External brightness: `ddcutil` 3.0.2 (VCP 0x10), slow (100+ ms per call),
  needs `i2c-dev` loaded and the user in group `i2c` (the user runs the
  sudo step). Projectors usually have no DDC: hide the slider when
  `ddcutil` does not answer for that output.
- Settings store rules: defaults in `rice/.config/rice/defaults/`, user
  values in `~/.config/rice/settings/displays.json`, QML never builds
  `hl.config` strings, values applied through `lib/settings.lua` helpers.
- UI strings in English; Colors/Appearance tokens only; existing
  components (`SettingsCard`, `SettingRow`, `Dropdown`, `Segmented`,
  `SliderRow`, `Toggle`).

## Approaches

1. **Own implementation on the settings store (picked by the user).**
   Domain `displays` with profiles keyed by the set of connected screens; a
   `Displays` service listens to Hyprland monitor events and applies the
   profile through `hyprctl eval`; Lua applies the last layout at load.
   One source of truth, same pattern as every earlier phase.
2. kanshi for profiles, our UI writes its config. Rejected: extra daemon,
   two sources of truth with `hl.monitor`, kanshi and Hyprland fight on
   hotplug.
3. Manual page only, no profiles. Rejected: the projector would need the
   Settings window every time it is plugged in.

## Design

### Identity and profiles

- An output's identity is its EDID description (`make model serial`, as
  `hyprctl monitors all -j` reports `description`); port name only when the
  description is empty. Ports change between plugs, descriptions do not.
- A profile key is the sorted list of identities of the connected outputs.
- A profile stores, per identity: `enabled`, `mode` (`WxH@Hz` or
  `preferred`), `position` (`x`,`y` in logical px), `scale`, `transform`
  (0..7), `mirror` (identity of the source or ""), `vrr`, `hdr`, plus the
  profile's `primary` identity. Each profile also stores `lastUsed`.
- Domain file `displays.json`: `{ "profiles": { "<key>": {...} },
  "active": "<key>", "popupOnUnknown": true, "brightness": { "<identity>":
  0..100 } }`. Defaults file holds the empty structure and the laptop-only
  behaviour (`preferred`, scale 1).

### Applying

- Lua (`lib/displays.lua`, required from `config/settings.lua` and
  replacing the literal in `config/monitors.lua`, which keeps only a
  catch-all `preferred, auto` rule as fallback): at load, applies the
  `active` profile with `desc:` rules, so Hyprland starts in the last
  layout with no flash. `apply(profile)` and `preview(outputs)` are callable
  through `hyprctl eval` by the shell.
- `services/Displays.qml`: outputs from `hyprctl monitors all -j` (refreshed
  on Hyprland `monitoradded`/`monitorremoved`/`configreloaded` events),
  the current set key, `apply`, `preview`, `keep`, `revert`, IPC.
- Hotplug: on a set change, a known key is applied at once; an unknown key
  gets Hyprland's default (new output to the right, preferred mode) and
  the popup opens (unless locked or `popupOnUnknown` is off; while locked
  it opens after unlock).
- Safety:
  - The last enabled output cannot be disabled (UI and service refuse).
  - Mode, scale, rotation, disable and mirror changes start a 15 s
    "Keep these display settings?" confirm (Keep / Revert, countdown) shown
    in the island on the affected screens; no answer reverts. Position and
    brightness changes need no confirm.
  - If an output disappears and no enabled output is left, the internal
    panel is enabled again.
  - Lid (user decision): with an external output enabled, closing the lid
    disables the laptop panel and keeps running (clamshell) instead of the
    Power lid action; with no external, today's action. Opening the lid
    enables the panel again. Clamshell is a runtime state, not written
    into the profile. Disconnecting the last external while the lid is
    closed falls back to the Power lid action.

### Projection popup

- Island mode `displays` (same family as `bluetooth`/`auth` modes) on the
  primary screen: four tiles Mirror / Extend / External only / Laptop only,
  arrow keys + Enter, Esc closes keeping the current state. SUPER+P and
  `qs ipc call displays popup` open it.
- With more than one external, Mirror mirrors all externals of the laptop
  and External only keeps the externals extended.
- The choice is saved as the profile for this set (then fine-tuned on the
  page if needed). Laptop only and External only go through the confirm.

### Settings > Displays page

- Arrangement card: a canvas with one rectangle per enabled output, scaled
  to fit, labelled with name and resolution; drag to move, snapping edges
  together (no gaps or overlaps on apply); click selects the output for the
  cards below. Mirrored outputs drawn stacked. "Identify" shows the output
  name big on each screen for 3 s.
- Per-output card (selected output): Enabled, Use as primary, Resolution
  (dropdown of `availableModes` sizes), Refresh rate (rates for that size),
  Scale (only values Hyprland accepts for that mode, computed), Rotation
  (segmented 0/90/180/270 + flipped toggle), Mirror (dropdown: off or a
  source output), Brightness (backlight for the internal panel through
  `Brightness`, DDC for externals, hidden when unsupported), VRR and HDR
  toggles only when the output reports support.
- Profiles card: current set name, saved profiles list with forget, toggle
  "Ask when a new display is connected".
- Search keywords: display, monitor, screen, resolution, refresh, scale,
  rotation, projector, mirror, brightness, HDR, VRR.

### Brightness

- `Brightness` stays the internal-panel service. A new `DdcBrightness` part
  (inside `Displays` or its own service) maps outputs to i2c buses
  (`ddcutil detect --terse`, matched by connector), reads VCP 0x10 when the
  page is open, writes debounced (one call in flight). Saved per identity
  and restored when the output appears.
- Brightness keys act on the output under the focused workspace: backlight
  for the laptop panel, DDC for an external that supports it.

### Primary

User decision: the primary output holds workspace 1 and the cursor start
position, and shows the projection popup, the keep/revert confirm and
notifications / OSD events in its island. The bar and the dock stay on
every screen. Default primary: the laptop panel when enabled, else the
first enabled output. Primary has nothing to do with mirroring: in
Extend each screen shows its own workspace and any workspace can move to
any screen.

## Testing

- Lua: profile-to-rules conversion and the safety rules as plain Lua tests
  (pattern of existing `tests/`).
- QML logic (key building, snapping, valid scales, mode grouping, popup
  choice to profile) in a `.js` module with a `qml6` test, like
  `DockLogic.js`.
- Here: single output paths, confirm/revert on eDP-1 (resolution, scale,
  rotation), popup screenshots, page screenshots dark and light, fake
  second output via `hyprctl output create headless` for arrangement,
  mirror, hotplug and profile recall.
- User (2026-12-06, TV over HDMI): detection, modes, mirror/extend, DDC,
  profile recall on re-plug, lid behaviour. University: projector.

## Calls made by the designer (check)

- Esc on the popup saves nothing: an unknown set stays unknown and the
  popup comes back on the next plug (different university projectors are
  different sets anyway).
- Two connected outputs with the same identity (identical monitors, empty
  serial): the identity gets the port appended (`<description>@<port>`)
  for both, so keys and rules stay unambiguous.
- Mirror keeps the source (laptop) at its own mode; the mirrored output
  keeps its own mode (preferred) and Hyprland scales the copy, which can
  letterbox. The mirrored output's resolution can still be changed on the
  page.

## Open questions

- None.

## Left to the builder

- Exact Hyprland Lua field names and HDR/colour-management options.
- How VRR/HDR support is detected (hide when unknown).
- Event subscription (Quickshell.Hyprland raw events or socket2).
- The confirm UI on screens other than the island's.
