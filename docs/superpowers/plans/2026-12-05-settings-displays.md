# Settings Displays Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Settings > Displays (arrangement, per-output mode/scale/rotation/mirror/brightness/VRR/HDR, primary), per-set profiles re-applied on hotplug, a Win+P style projection popup, keep/revert confirm and clamshell.

**Architecture:** Pure rules in `services/DisplayLogic.js` (identities, set keys, scales, snapping, popup choice -> profile, safety). `hypr/lua/lib/displays.lua` turns a profile into `hl.monitor` / `hl.workspace_rule` calls, at load (active profile) and live (`hyprctl eval` on a JSON file the shell writes). `services/Displays.qml` owns outputs, events, profiles, confirm, clamshell and IPC; `services/DdcBrightness.qml` wraps `ddcutil`. The island gets two modes (`projection`, `displayConfirm`), the settings window a `DisplaysPage`.

**Tech Stack:** Hyprland 0.57.2 Lua (`hl.monitor`, `hl.workspace_rule`), Quickshell 0.3.2 (`Quickshell.Hyprland`, `Quickshell.Io`), ddcutil 3.0.2, qml6 offscreen tests, plain Lua tests (`tests/hypr/stub.lua`).

**Spec:** `docs/superpowers/specs/2026-12-05-settings-displays-design.md`

QML paths are relative to `quickshell/.config/quickshell/` unless they start with `tests/`, `hypr/`, `rice/`, `scripts/` or `docs/`.

## Global Constraints

- Verified on this machine (2026-12-05): `hl.monitor` fields `output, mode, position, scale, transform, mirror, disabled, vrr, cm, bitdepth` (full list in `/usr/share/hypr/stubs/hl.meta.lua`, `HL.MonitorSpec`); an unknown field is an error. `hyprctl monitors all -j` gives `name, description, make, model, serial, width, height, refreshRate, x, y, scale, transform, disabled, mirrorOf` (id or `"none"`), `availableModes` (`"1366x768@60.06Hz"`), `hardwareDetails.vrrCapable`, `hardwareDetails.hdr`. `hl.workspace_rule({ workspace, monitor, default })`.
- `disabled = false` must be passed explicitly to re-enable an output.
- HDR = `cm = "hdr", bitdepth = 10`; off = `cm = "srgb"` (no bitdepth key).
- Identity: `description` (`""` -> port name); duplicates among connected outputs -> `description + "@" + port` for each of them. Set key: identities sorted, joined with `"|"`.
- Domain `displays` (`~/.config/rice/settings/displays.json`): `{ profiles: { "<key>": { primary: "<identity>", lastUsed: <ms>, outputs: { "<identity>": { enabled, mode, x, y, scale, transform, mirror, vrr, hdr } } } }, active: "<key>", popupOnUnknown: true, brightness: { "<identity>": 0..100 } }`. `mode` is `"WxH@R"` (R with 2 decimals as Hyprland lists it) or `"preferred"`; `mirror` is an identity or `""`.
- Confirm: 15 s, for mode, scale, transform, enabled and mirror changes and every popup choice except Extend; position, primary, VRR, HDR, brightness apply without confirm. HDR also confirms (a bad HDR can look black).
- The last enabled output can never be disabled; if no enabled output is left after a removal, the internal panel (port starting `eDP`) is enabled.
- Clamshell: lid closed with an enabled external -> internal panel disabled at runtime (not saved); lid opened -> enabled again; no external -> `Settings.power.lidBattery/lidAc` as today.
- Primary: workspace 1 (`default = true`), cursor start, and the island events (notifications, OSD, popup, confirm) show only on the primary screen's island; bar and dock stay on every screen. Default primary: internal panel when enabled, else first enabled output.
- Esc on the popup saves nothing. Never open the popup for a known set, nor while `LockScreen` is locked (open after unlock).
- No hex literals, no per-widget `font.family`; `Colors`, `Appearance`, existing components. UI strings in English. Code, comments, commits in English, conventional commits.
- `hyprctl output create headless` (no name) gives `HEADLESS-n`, removable with `hyprctl output remove HEADLESS-n`. A named headless output cannot be removed in 0.57.2 (only disabled until Hyprland restarts): never pass a name.

## Review Focus

1. An output with an empty description (headless, cheap projector) or two identical ones: identities stay unique and the profile still matches on re-plug (tests in Task 1).
2. A hand-edited or broken `displays.json` (unknown mode, scale not valid for the mode, mirror pointing at itself or at a missing output, every output disabled): Lua applies what is valid, never disables everything, never mirrors in a loop (tests in Task 2).
3. Unplugging the external while the confirm countdown runs or while the popup is open: confirm/popup close, nothing reverts onto a missing output, internal panel stays on (check in Task 3).
4. Lid closed then the external unplugged (clamshell end): the panel comes back before the Power lid action runs, never a black session (check in Task 3).
5. A projector with no DDC and a mode list without the laptop's resolution: no brightness slider, popup Mirror still works (tests in Task 1, check in Task 4).

---

### Task 1: Display rules

**Files:**
- Create: `services/DisplayLogic.js` (`.pragma library`), `tests/qml/display_logic_test.qml` (harness copied from `tests/qml/dock_logic_test.qml`)

**Interfaces:**
- Produces:
  - `identities(outputs) -> { <port>: <identity> }` — outputs as from `hyprctl monitors all -j`.
  - `setKey(outputs) -> string`
  - `isInternal(port) -> bool` — `port.startsWith("eDP") || port.startsWith("LVDS") || port.startsWith("DSI")`.
  - `parseModes(list) -> [{ w, h, rates: [string] }]` — sizes by area descending, rates descending, as the `"60.06"` strings.
  - `validScales(w, h) -> [number]` — from `[1, 1.25, 1.333333, 1.5, 1.666667, 1.75, 2, 2.5, 3]` keep those where `w/s` and `h/s` are integers within 0.01.
  - `logicalSize(out) -> { w, h }` — mode size / scale, swapped for transform 1, 3, 5, 7.
  - `snap(rects, movedIndex) -> [{ x, y }]` — moves the dragged rect to touch the nearest edge of another rect (no overlap, no gap), aligned on the nearer of top/left or centre; then shifts all so min x and min y are 0.
  - `profileFromOutputs(outputs, primary) -> profile` — current state as a profile (spec shape).
  - `choice(name, outputs) -> profile` — name `mirror | extend | external | internal`: mirror = externals mirror the internal panel; extend = externals right of the panel in port order, preferred mode; external = panel disabled, externals extended; internal = externals disabled. Without an internal panel, `mirror`/`internal` return `null`.
  - `needsConfirm(before, after) -> bool` — per Global Constraints.
  - `guard(profile, outputs) -> profile` — enables the internal panel (or first output) when none is enabled; drops `mirror` to itself, to a missing or disabled identity, or to an output that is itself mirroring; drops a mode not in `availableModes` (-> `"preferred"`) and a scale not in `validScales` (-> 1).
  - `defaultPrimary(profile, outputs) -> identity`

- [ ] **Step 1: Write the failing tests.** Cases (exact values):
  - `identities` of `[{name:"eDP-1",description:"Lenovo 0x9050"},{name:"HDMI-A-1",description:""}]` -> `{ "eDP-1": "Lenovo 0x9050", "HDMI-A-1": "HDMI-A-1" }`; two `description:"Acme TV"` on `DP-1`, `HDMI-A-1` -> `"Acme TV@DP-1"`, `"Acme TV@HDMI-A-1"`.
  - `setKey` is order independent: `"HDMI-A-1|Lenovo 0x9050"` for both orders.
  - `validScales(1366, 768)` -> `[1]`; `validScales(1920, 1080)` includes `1, 1.25, 1.5, 2` and not `1.75`.
  - `parseModes(["1366x768@60.06Hz","1280x720@60.06Hz","1280x720@50.00Hz"])` -> `[{w:1366,h:768,rates:["60.06"]},{w:1280,h:720,rates:["60.06","50.00"]}]`.
  - `logicalSize({width:1920,height:1080,scale:1.5,transform:1})` -> `{w:720,h:1280}`.
  - `snap` of a 1366x768 rect at 0,0 and a 1280x720 dropped at 1300,500 -> second at `{x:1366, y:48}` (centre-aligned is nearer than top); dropped at -900,10 -> first shifted, both min 0.
  - `choice("mirror", laptop+projector)` -> projector `mirror: "Lenovo 0x9050"`, panel enabled; `choice("external", …)` panel `enabled:false`; `choice("mirror", [projector only])` -> `null`.
  - `needsConfirm` true for scale/mode/enabled/mirror/hdr changes, false for x/y/primary/vrr.
  - `guard` with every output disabled -> panel enabled; mirror to self -> `""`; mode `"9999x9999@60.00"` -> `"preferred"`; scale 1.75 on 1366x768 -> 1.

- [ ] **Step 2:** `qml6 -I tests/qml/stubs tests/qml/display_logic_test.qml` -> FAIL (missing module).
- [ ] **Step 3:** Implement the functions in `services/DisplayLogic.js`.
- [ ] **Step 4:** Same command -> all PASS.
- [ ] **Step 5:** Commit `feat(quickshell): add display rules`.

### Task 2: Hyprland side

**Files:**
- Create: `hypr/.config/hypr/lua/lib/displays.lua`, `rice/.config/rice/defaults/displays.json`, `tests/hypr/displays_spec.lua`
- Modify: `hypr/.config/hypr/lua/config/monitors.lua` (keep only `hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })` as catch-all plus a comment pointing at `lib/displays.lua`; verify `output = ""` is Hyprland's catch-all in 0.57, else keep the eDP-1 rule as now), `hypr/.config/hypr/lua/config/settings.lua` (call `require("lib.displays").apply_active()` guarded), `hypr/.config/hypr/lua/lib/settings.lua` (`with_defaults.displays = true`)

**Interfaces:**
- Consumes: spec profile shape (Global Constraints).
- Produces:
  - `M.specs(profile, by_identity) -> { monitors = [HL.MonitorSpec], workspace = HL.WorkspaceRuleSpec|nil }` — `by_identity` maps identity -> output selector (live port, or `"desc:" .. description` at load). Disabled -> `{ output, disabled = true }`. Enabled -> `disabled = false, mode, position = x .. "x" .. y, scale, transform, vrr = vrr and 1 or 0, cm`, plus `bitdepth = 10` when hdr; `mirror` (selector of the source) when set. Same guard rules as `DisplayLogic.guard` for: every output disabled, mirror to self/missing/disabled/mirroring. Primary -> `{ workspace = "1", monitor = <selector>, default = true }`.
  - `M.apply_active()` — load time: `settings.load("displays")`, profile `profiles[active]`, selectors `desc:<description>` (identity with `@port` -> the port). Missing/empty -> nothing (catch-all rule applies).
  - `M.apply_file(path) -> true|nil, err` — reads `{ profile, ports: { identity: port } }` written by the shell, applies with live ports. Used through `hyprctl eval 'return require("lib.displays").apply_file("<path>")'`.

- [ ] **Step 1: Write failing specs** in `tests/hypr/displays_spec.lua` (pattern of `tests/hypr/settings_spec.lua`, run `lua tests/hypr/displays_spec.lua` from the repo root): mirror spec has `mirror = "eDP-1"` and `disabled = false`; disabled output gives only `{output, disabled=true}`; all disabled -> the `desc:`/eDP selector enabled; mirror loop A->B, B->A -> one mirror dropped; hdr true -> `cm="hdr", bitdepth=10`, false -> `cm="srgb"` and no bitdepth; primary -> workspace rule with `default=true`; `apply_active` with a temp HOME holding a profile -> `hl.monitor` called once per output with `desc:` selectors (stub records calls).
- [ ] **Step 2:** Run -> FAIL.
- [ ] **Step 3:** Implement; defaults file `{ "profiles": {}, "active": "", "popupOnUnknown": true, "brightness": {} }`.
- [ ] **Step 4:** Run the spec and the existing `lua tests/hypr/settings_spec.lua` -> PASS. `stow -R rice hypr`, `hyprctl reload`, `hyprctl configerrors` empty, eDP-1 unchanged.
- [ ] **Step 5:** Live check: `hyprctl output create headless`, write a test file with a mirror profile, `hyprctl eval 'return require("lib.displays").apply_file(...)'`, `hyprctl monitors all -j` shows `mirrorOf`; remove the headless output.
- [ ] **Step 6:** Commit `feat(hypr): apply display profiles from the settings store`.

### Task 3: Displays service

**Files:**
- Create: `services/Displays.qml`
- Modify: `services/Settings.qml` (SettingsFile `displays` with `JsonAdapter` props `profiles` (var), `active` (string), `popupOnUnknown` (bool), `brightness` (var); add to `loaded`), `services/PowerButtons.qml` (`lid()` asks `Displays.lidChanged(closed)` first), `shell.qml` (touch `Displays.outputs`)

**Interfaces:**
- Consumes: `DisplayLogic` (Task 1), `lib/displays.apply_file` (Task 2), `Wallpaper.apply(path, output)`, `LockScreen` locked state (find the existing property the island uses for `Auth`/lock), `Settings.displays`.
- Produces:
  - Properties: `outputs` (parsed `hyprctl monitors all -j`, refreshed on Hyprland raw events `monitoradded`, `monitoraddedv2`, `monitorremoved`, `monitorremovedv2`, `configreloaded`, debounced 300 ms), `key`, `known` (bool), `profile` (current), `primary` (identity), `primaryPort`, `pending` (`{ before, deadline }` or `null`), `popupRequested` (bool), `clamshell` (bool).
  - `apply(profile, save)` — guard, write `$XDG_RUNTIME_DIR/rice-displays.json`, `hyprctl eval`; if `needsConfirm(current, profile)` start `pending` (15 s timer) and save only on `keep()`; else save when `save`.
  - `keep()`, `revert()`; `choose(name)` (popup tiles), `closePopup()`; `setOutput(identity, changes)` (page edits, builds the new profile and calls `apply(…, true)`); `setPrimary(identity)`; `forget(key)`; `identify()` (sets `identifying` true for 3 s).
  - `lidChanged(closed) -> bool` — true when handled as clamshell.
  - IPC target `displays`: `info` (JSON of outputs, key, known, primary, pending), `popup`, `choose <name>`, `keep`, `revert`, `set <identity> <field> <value>`, `primary <identity>`, `identify`, `brightness <identity> <0-100>`, `brightnessStep <delta>` (Task 4 fills the last two).
  - Hotplug: set changes -> `pending` cleared without revert if its outputs changed; known key -> `apply(profiles[key], false)` and `lastUsed`; unknown -> leave Hyprland's placement and set `popupRequested` when `popupOnUnknown` (deferred until unlock). A newly added output gets the current wallpaper after the apply (`Wallpaper.apply(Wallpaper.current, port)` unless the wallpaper is mirrored, then `Wallpaper.reapply()`).
- [ ] **Step 1:** Implement. Restart the shell (`pkill -x qs; qs -d`), `qs log` clean.
- [ ] **Step 2:** Checks with `HEADLESS-n` (never named): `qs ipc call displays info` lists it; add/remove fires refresh; unknown set sets `popupRequested`; `choose mirror` then `keep` saves a profile; remove and re-add -> mirror re-applied without popup; `set eDP-1-identity scale 1` no confirm, `set <headless> mode …` starts `pending` and reverts after 15 s; remove the headless output during `pending` -> no revert error, panel on (Review Focus 3).
- [ ] **Step 3:** Lid checks by IPC: with a headless output, `qs ipc call power lid closed` -> panel disabled, no suspend; `power lid open` -> panel on; closed then remove the headless output -> panel on first, then the Power lid action (with `lidAc` set to `none` for the test; restore it after) (Review Focus 4).
- [ ] **Step 4:** Commit `feat(quickshell): add the displays service`.

### Task 4: Brightness for every output

**Files:**
- Create: `services/DdcBrightness.qml`, `scripts/brightness-step.sh`
- Modify: `services/Displays.qml` (IPC `brightness`, `brightnessStep`; restore saved DDC level on output added), `modules/bar/OsdView.qml` (brightness value from `Displays.osdBrightness` when set), `hypr/.config/hypr/lua/config/binds.lua:84-87` (exec `scripts/brightness-step.sh +5` / `-5`)

**Interfaces:**
- Produces:
  - `DdcBrightness`: `supported(port) -> bool`, `level(port) -> int` (-1 unknown), `read(port)`, `set(port, percent)` — bus map from `ddcutil detect --terse` (`I2C bus: /dev/i2c-N` + `DRM connector: card1-<port>`), refreshed on output changes; one `ddcutil --bus N` call in flight, latest value wins; `available` false when ddcutil fails with a permission error (log once, hint `i2c` group).
  - `Displays.focusedBrightness()` routes: internal -> `Brightness`, external with DDC -> `DdcBrightness`, else nothing. `Displays.osdBrightness` (real 0..1 or -1) for OSD on DDC changes.
  - `scripts/brightness-step.sh <+N|-N>`: `qs ipc call displays brightnessStep <delta>` and, if `qs` fails, `brightnessctl -e4 -n2 set N%+|-` (keys keep working without the shell).
- [ ] **Step 1:** Implement. On this laptop: keys still change the panel with OSD; `qs ipc call displays brightness <panel identity> 40` moves the backlight; `DdcBrightness.supported("eDP-1")` false (laptop panel). Kill the shell, press the key path via the script -> brightnessctl fallback works.
- [ ] **Step 2:** `bash -n scripts/brightness-step.sh`; `hyprctl reload`; `hyprctl configerrors` empty.
- [ ] **Step 3:** Commit `feat(quickshell): control external display brightness over DDC`.

### Task 5: Island popup, confirm and primary-only events

**Files:**
- Create: `modules/bar/ProjectionView.qml`, `modules/bar/DisplayConfirmView.qml`, `modules/bar/IdentifyOverlay.qml`
- Modify: `modules/bar/Island.qml` (modes `projection`, `displayConfirm`; events only when the island's screen is `Displays.primaryPort`), `modules/bar/Bar.qml` (pass the screen name, `IdentifyOverlay` per screen), `hypr/.config/hypr/lua/config/binds.lua` (`B.bind("displays.popup", "Display mode", "Displays", "SUPER + P", exec("qs ipc call displays popup"))`)

**Interfaces:**
- Consumes: `Displays.popupRequested`, `choose`, `closePopup`, `pending`, `keep`, `revert`, `identifying`, `primaryPort`.
- Produces: `ProjectionView` — four tiles (Mirror, Extend, External only, Laptop only; icons from the icon font), current one marked, Left/Right + Enter, Esc -> `closePopup()`; `DisplayConfirmView` — "Keep these display settings?", seconds left, Revert / Keep (Enter = Keep, Esc = Revert); priority in `restingMode()`: auth > bluetooth > displayConfirm > projection > alert > pill. `IdentifyOverlay` — big port name and resolution centred on each screen while `identifying`.
- [ ] **Step 1:** Implement. Screenshots (`grim`, check the active workspace first) of both views in dark and light; keys work; `qs log` clean.
- [ ] **Step 2:** With a headless output: notification (`notify-send test`) shows only on the primary island; `primary <headless>` moves it; SUPER+P opens the popup on the primary.
- [ ] **Step 3:** Commit `feat(quickshell): add the projection popup and display confirm`.

### Task 6: Settings > Displays page

**Files:**
- Create: `modules/settings/DisplaysPage.qml`, `modules/settings/ArrangementCanvas.qml`, `modules/settings/OutputCard.qml`
- Modify: `modules/settings/SettingsWindow.qml` (section `displays` `ready: true`, keywords `["Display", "Monitor", "Screen", "Resolution", "Refresh rate", "Scale", "Rotation", "Projector", "Mirror", "Extend", "Primary display", "Arrangement", "Identify", "Brightness", "HDR", "VRR", "Display profiles", "Ask when a display is connected"]`)

**Interfaces:**
- Consumes: `Displays` (Task 3), `DdcBrightness`/`Brightness` (Task 4), `DisplayLogic.snap`, `parseModes`, `validScales`, `logicalSize`.
- Produces:
  - `ArrangementCanvas`: rects for enabled outputs scaled to fit, label port + `WxH`, primary marked; drag -> `snap` -> `Displays.apply` with new x/y on release (no confirm); mirrored outputs drawn stacked and not draggable; click selects; "Identify" button.
  - `OutputCard` (selected output): Enabled (`Toggle`, locked on the last enabled), Use as primary, Resolution (`Dropdown` of sizes), Refresh rate (`Dropdown` of rates), Scale (`Segmented` of `validScales`), Rotation (`Segmented` 0/90/180/270) + Flipped (`Toggle`, transform +4), Mirror (`Dropdown` "Off" + other enabled outputs), Brightness (`SliderRow`, hidden when unsupported; DDC read when the page opens), VRR (`Toggle`, only when `vrrCapable`), HDR (`Toggle`, only when `hardwareDetails.hdr`).
  - Profiles card: current set label (identities joined with " + "), list of saved profiles with Forget, `Toggle` "Ask when a new display is connected" (`popupOnUnknown`).
- [ ] **Step 1:** Implement. Screenshots dark/light, single output (canvas with one rect, no mirror dropdown entries), and with a headless output (two rects, drag snaps, mirror dropdown).
- [ ] **Step 2:** Change resolution on the headless output -> island confirm appears, Revert restores; Enabled toggle locked when only the panel is on; search "projector" finds the page; `qs log` clean.
- [ ] **Step 3:** Commit `feat(quickshell): add the displays settings page`.

### Task 7: Docs and hand-off

**Files:**
- Modify: `docs/rice-progress.md` (Done entry for phase 5 with verified / not verified, the TV test checklist for 2026-12-06, Gotchas: named headless outputs cannot be removed; `disabled = false` needed to re-enable), `design/references/settings/brief.md` (phase 5 marked done with the decisions)
- [ ] **Step 1:** Write the entries. TV checklist: detection and identity; popup on first plug; Mirror / Extend / External only / Laptop only; resolution + refresh + confirm; arrangement drag; DDC brightness (after joining `i2c` and re-login); re-plug recalls the profile; clamshell; HDR/VRR toggles visible only if supported.
- [ ] **Step 2:** Commit `docs: record the displays phase`.
