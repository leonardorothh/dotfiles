# Settings: Keyboard & Mouse section (phase 4, part 1)

## Intent
Make the Settings window complete: the user should be able to change keyboard, pointer and touchpad behavior and every global shortcut from the window, without editing Lua. Hand-written Hyprland Lua stays the base; the window saves a layer on top of it.

## Goals
- Keyboard: layouts (several, searchable from xkb), layout switch shortcut, Caps Lock behavior (normal, Ctrl, Esc, off), repeat delay and rate, Num Lock on at start, a test field.
- Pointer: speed, acceleration (adaptive | flat), scroll speed, natural scroll, left-handed, focus follows mouse.
- Touchpad (card only when a touchpad exists): natural scroll, tap to click, disable while typing, click method (areas | fingers), 3-finger swipe for workspaces.
- Shortcuts: list every keyboard bind with a readable name, grouped by category, searchable. Base binds: change keys, disable, reset to default. Custom binds: create, edit, delete, with name, keys and an action. Conflict detection with "Replace".
- Save / Revert for the whole page: the draft applies live as a preview; Save writes `settings.json`; Revert or closing the window restores the saved state (same as Appearance / `Look`).

## Non-goals
- Per-device input settings (the `epic-mouse-v1` device block stays hand-written in `input.lua`).
- Showing the active layout in the bar island (later).
- Editing mouse binds, XF86 media/brightness keys, lid and power-button binds: listed read-only.
- Changing the action of a base bind (delete-and-create is the path; base binds cannot be deleted, only disabled).
- Quickshell `GlobalShortcut`: none exists; shell shortcuts are Hyprland binds that call `qs ipc call ...`.
- Moving all Hyprland config to one data/global file (user wants this reviewed later; noted in `docs/rice-progress.md`).

## Constraints
- Hyprland 0.57.2 with Lua config. Verified: `hl.bind(keys, dispatcher, { description = "..." })` shows up in `hyprctl binds -j` (`description`, `has_description`); `hl.unbind(keys)` works live through `hyprctl eval`. `hyprctl binds -j` does NOT show the command of a bind (`"dispatcher": "HL.Dispatcher(exec_cmd)", "arg": "6"`), so it cannot be the source of a readable list.
- Input settings apply live with `hyprctl eval 'hl.config({ input = {...} })'`, like blur and shadows today.
- xkb layout and variant names: `/usr/share/X11/xkb/rules/evdev.xml` (or `evdev.lst`).
- Verified: the `hyprctl eval` Lua state is the config's own state (`package.loaded["config.vars"]` and globals set by one eval are visible in the next), so the shell can call helper functions by id live. `hl.config({ input = { kb_layout = "br,us" } })` and `repeat_rate` apply live (`hyprctl devices`, `hyprctl getoption`). `hl.gesture` returns nothing and there is no way to remove a gesture except `hyprctl reload`.
- Saved settings reach Hyprland at start and reload through `lua/config/rice.lua`, which runs last (after `config.binds`).
- Screen is 1366x768; window is 900x600.

## Approaches
1. Overlay in `rice.lua` keyed by key combo, list read from `hyprctl binds -j`. Rejected: list shows opaque dispatchers, and a key changed by hand in Lua orphans the saved override.
2. **Helper with ids in `binds.lua` + overlay in `rice.lua` (chosen by the user).** Every bind goes through a helper that registers it in a catalog (id, name, category, keys, readable action, editable flag) and exports the catalog for the shell. Overrides and custom binds are keyed by id. Lua stays hand-written and the list is readable; it is also a first step toward the later "one global Lua" refactor.
3. Binds become data (JSON read by Lua and the page). Rejected for now: the big refactor the user deferred, and the hand-written Lua would be lost.

## Design

### Lua side
- New `lua/lib/binds.lua`: `bind(id, name, category, keys, dispatcher, opts)` with a readable `action` string (e.g. `"exec: kitty"`, `"window.close"`, `"qs ipc call launcher toggle"`), calls `hl.bind(keys, dispatcher, opts + { description = name })` and records the entry. Groups: the workspace loop registers one catalog entry per group (`workspace.focus`, `workspace.move`) with `keys` as a pattern (`SUPER + 1…0`) and `editable = false` for keys in v1 (the group can be disabled as a whole? builder's call, see below). Mouse, XF86, lid and power binds are registered with `editable = false`.
- After all binds, the helper writes the catalog to `~/.cache/rice/binds.json` (base entries only, before overrides).
- `config/binds.lua` rewritten to use the helper; same binds, same keys, ids stable and human-readable (`app.terminal`, `shell.launcher`, `window.close`, ...). Categories follow today's comments: Apps, Shell, Screenshot, Windows, Focus, Workspaces, Mouse, Media, System.
- The helper module keeps every base entry (dispatcher + opts) in memory and exposes `rebind(id, keys)`, `disable(id)`, `restore(id)`, `custom_bind(entry)`, `custom_unbind(id)`; it is reached from `hyprctl eval` through `require("lib.binds")` (same Lua state). The shell previews with these calls, so the catalog only needs readable strings.
- The 3-finger gesture moves from `input.lua` to the helper/`rice.lua` path, registered only when `swipeWorkspaces` is on. Builder's call settled: it cannot be removed live, so this one toggle applies on Save (via `hyprctl reload`), and the row says so.
- `config/rice.lua` reads `settings.input` and `settings.shortcuts`: applies `hl.config({ input = ... })`; for each override `{ id, keys | disabled }` unbinds the base keys and re-binds (or not) with the catalog's dispatcher (the helper keeps dispatchers in memory by id); then binds each custom entry.
- Custom actions are stored as data, not Lua: `{ type: "exec", command }`, `{ type: "shell", target, fn, args }` (becomes `qs ipc call ...`), `{ type: "window", action, arg }` from a fixed list mapped to `hl.dsp.*` (close, float toggle, fullscreen, pseudo, move to workspace N, focus workspace N). Unknown types are skipped with a `print`.

### Shell side
- Sparse storage (settled, follows "hand-written Lua stays the base"): `settings.input` holds only keys the user changed; a missing key keeps `input.lua`'s value. The page reads current values from Hyprland (`hyprctl getoption` / `hl.get_config`) for display, and each row can go back to "default" (removes the key). Global sensitivity does not touch the `epic-mouse-v1` device block.
- `Settings.input` (layouts: list of `{layout, variant}`, switchKeys, capsLock, repeatDelay, repeatRate, numlock, sensitivity, accelProfile, scrollFactor, naturalScroll, leftHanded, followMouse, touchpad {naturalScroll, tapToClick, disableWhileTyping, clickMethod, swipeWorkspaces}) and `Settings.shortcuts` (`overrides: [ { id, keys?, disabled? } ]`, `custom: [ { id, name, keys, action } ]`; arrays, because `JsonObject` has fixed properties). Defaults equal today's `input.lua` so an empty file changes nothing.
- Service `Input` (draft pattern like `Look`): draft for input + shortcuts, `dirty`, `set`, `save`, `revert`; every draft change applies live through `hyprctl eval` (input config; unbind/bind for shortcuts); revert re-applies the saved state. Reads `~/.cache/rice/binds.json` (FileView, watched) for the catalog; reads xkb layouts once.
- Conflicts: a combination is normalized (modifier order, case) and compared against every active bind (catalog after overrides + custom, including read-only ones). On conflict the editor shows the owner and offers Replace (disables the other bind in the draft) or Cancel.
- Captured combos are stored as keysym names in Hyprland's syntax (`SUPER + SHIFT + C`), like the hand-written binds; Qt keys are mapped to xkb keysym names (Qt `nativeVirtualKey` gives the keysym). Normalization: modifiers in a fixed order, key name compared case-insensitively. Esc cancels capture and cannot be bound from the editor; a lone modifier is not accepted.
- Key capture: while capturing, the shell switches Hyprland to an empty submap (`hl.define_submap` + `hl.dispatch` submap) so bound combos reach the window; Esc cancels; capture always leaves the submap (on accept, cancel, focus loss, page hide, and a timeout); a shell restart during capture must not leave the user stuck (reset submap on `Input` start).
- Page `modules/settings/InputPage.qml`: cards Keyboard, Pointer, Touchpad (shown when `hyprctl devices` lists a touchpad), Shortcuts (search, category groups, rows with name + key chips + edit / menu; custom rows with delete; disabled rows dimmed with Reset; Add opens an editor: name, keys capture, action type + fields). Save bar shared with the page. Section `input` registered ready.
- IPC `qs ipc call input get|set <key> <value>|save|revert` and `qs ipc call shortcuts list|set <id> <keys>|disable <id>|reset <id>` for testing without clicks.

## Left to the builder
- Exact slider ranges and steps (repeat delay 150–1000 ms, rate 10–60/s are reasonable), Caps Lock xkb option strings (`ctrl:nocaps`, `caps:escape`, `caps:none`), layout switch options (`grp:alt_shift_toggle`, `grp:win_space_toggle`, ...).
- Whether workspace groups can be disabled as a whole in v1 (marked as the builder's call; default: read-only).
- Catalog file format details, id names, row layout.

## Verification
- `hyprctl binds -j` after the rewrite has the same keys and count as before (57) plus descriptions; `hyprctl configerrors` clean.
- Via IPC: change repeat rate, layout list, sensitivity, natural scroll: `hyprctl getoption` / `hyprctl devices` reflect them; revert restores; save + `hyprctl reload` keeps them.
- Shortcuts via IPC: change a base bind's keys, disable one, add a custom exec bind, conflict detected; save + reload keeps them; reset restores.
- Capture submap is left in every exit path (`hyprctl submap` / `get_current_submap`).
- Page screenshots in dark and light; log clean.
- Not verifiable here: real key capture clicks, an external mouse.
