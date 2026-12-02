# Settings Wallpaper Section Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Wallpaper page in the settings window with fit, transition, per-monitor wallpapers (mirror mode), palette source output, random and add images.

**Architecture:** `services/Wallpaper.qml` calls `awww img` itself with flags from `Settings.wallpaper`; matugen only renders colors (the `[config.wallpaper]` block is removed). A new `modules/settings/WallpaperPage.qml` edits the settings and applies on click.

**Tech Stack:** Quickshell QML (all paths below are under `quickshell/.config/quickshell/`), awww, matugen, Hyprland.

**Spec:** `docs/superpowers/specs/2026-12-01-settings-wallpaper-design.md`

## Global Constraints

- Code, comments, commits in English. Matugen only generates `accents`, always with `--import-json <theme file>`; templates keep no hex literals.
- Never hand-edit generated outputs. Never run plain `matugen image <wallpaper>` without `--import-json`.
- One UI font and tokens from `Appearance`; no hex literals in QML (use `Colors`).
- Only one monitor exists (eDP-1): 2+ monitor UI is verified by a faked outputs list, not for real.
- Quickshell reload restarts singletons: keep it in mind when testing; restart with `pkill -x qs; qs -d`.
- Verification = `qs log` clean, `awww query`, IPC calls, screenshots (no test framework exists in this repo).
- Commit only when the user asks.

## Review Focus

- Wallpaper path with spaces or quotes: must reach `awww` as one argument (use argv arrays, never `sh -c` string concatenation).
- `awww-daemon` not running: apply must warn in the log and not leave `applying` stuck.
- Applying while a render is running: last choice wins (existing `rerender` deferral must still work).
- Saved `colorSource` output that no longer exists (monitor unplugged): fall back to the first output.
- Image deleted from the folder while it is the current wallpaper: gallery must not crash, current stays shown.

---

### Task 1: Settings keys and matugen no longer sets the wallpaper

**Files:**
- Modify: `services/Settings.qml` (add `wallpaper` JsonObject + `readonly property alias wallpaper: adapter.wallpaper`)
- Modify: `~/dotfiles/matugen/.config/matugen/config.toml` (remove the `[config.wallpaper]` block)
- Modify: `services/Theme.qml:66-73` (`matugenCommand`)

**Interfaces:**
- Produces: `Settings.wallpaper` with `mirror: bool = true`, `colorSource: string = ""`, `resize: string = "crop"` (crop|fit|stretch|no), `cropGravity: string = "center"`, `fillColor: string = "000000"` (hex without `#`), `filter: string = "Lanczos3"`, `transitionType: string = "grow"`, `transitionDuration: real = 1`, `transitionFps: int = 60`, `perOutput: string = "{}"` (JSON text of `{output: path}`, used when `mirror` is false).
- Produces: `Theme.matugenCommand(wallpaper: string): list<string>` (the second `setWallpaper` argument is removed; callers: `services/Wallpaper.qml` only, check with grep).

- [ ] **Step 1: Add the `wallpaper` JsonObject to `Settings`** with the keys and defaults above, next to `appearance`. Run `qs log` after saving: expect no errors and `~/.config/rice/settings.json` gains a `wallpaper` key.
- [ ] **Step 2: Remove `[config.wallpaper]` from `matugen/config.toml`.** Run `matugen image ~/Pictures/Wallpapers/wireparts.png --source-color-index 0 --mode dark --import-json ~/.config/rice/themes/default/dark.json` once (substitute the active theme file from `qs ipc call theme current`) and expect exit 0 and no wallpaper change.
- [ ] **Step 3: Change `Theme.matugenCommand(wallpaper)`** to never call `awww`: the accent-off script drops the `setwall` argument and its `awww img` line; the `sed` that strips `[config.wallpaper]` stays harmless. Update the one call site in `Wallpaper._render`.
- [ ] **Step 4: Verify** `qs ipc call theme set catppuccin mocha` then back to the previous theme: shell recolors, log clean.

### Task 2: Wallpaper service applies with awww and per-output rules

**Files:**
- Modify: `services/Wallpaper.qml`

**Interfaces:**
- Consumes: `Settings.wallpaper.*`, `Theme.matugenCommand(wallpaper)`, `Quickshell.screens`.
- Produces:
  - `property var outputs` (list of `{name: string, width: int, height: int, image: string}`, refreshed from `awww query`; parse each line `<name>: <W>x<H>, scale: N, currently displaying: image: <path>`).
  - `readonly property string colorSource` (`Settings.wallpaper.colorSource` if present in `outputs`, else `outputs[0].name`, else `""`).
  - `function apply(path: string, output: string = "")` (`output` empty = all outputs when `Settings.wallpaper.mirror`, otherwise the given output; when mirror is on `output` is ignored). Keeps `current` = image of `colorSource`.
  - `function preview(path: string)` re-applies `path` with the current transition to all outputs without re-rendering matugen (the "Test" button).
  - `function addImages(paths: list<string>)` copies files into `Config.wallpaper.directory` (skip existing names) then `makeThumbnails()`.
  - IPC `wallpaper set <path>` still works (mirror: all outputs; otherwise `colorSource`). Add `wallpaper outputs` returning the outputs as JSON.

- [ ] **Step 1: Parse `awww query` into `outputs`** (replace the single-regex `query` Process). Verify with a throwaway `qs ipc call wallpaper outputs`: expect one entry `eDP-1` 1366x768 with the current path.
- [ ] **Step 2: Implement an `awwwCommand(path, outputs): list<string>` helper** returning an argv array: `["awww","img",path,"--resize",resize,"--fill-color",fillColor+"ff","--filter",filter,"--transition-type",type,"--transition-duration",String(duration),"--transition-fps",String(fps)]`, plus `"--crop-gravity",gravity` only when `resize === "crop"`, plus `"-o", outputs.join(",")` when not all. `none` type keeps flags valid (awww treats it as `simple` with step 255).
- [ ] **Step 3: `apply()`** runs the awww Process; on exit 0, if the targeted outputs include `colorSource`, run matugen (`Theme.matugenCommand(path)`) and set `current`; on non-zero exit log `console.warn("Wallpaper: awww exited with", code, stderr)` and clear `applying`. Keep the deferred-`rerender` behavior and `busy` guard. Persist `perOutput` when mirror is off.
- [ ] **Step 4: `preview()` and `addImages()`** as in Interfaces. `addImages` uses `Process` with argv `["cp","-n","--",...paths,dir]`.
- [ ] **Step 5: Restore at start** — if `awww query` reports no image on an output, apply `perOutput[name]` (or the mirror image) once.
- [ ] **Step 6: Verify** `qs ipc call wallpaper set ~/Pictures/Wallpapers/blue.jpg` then a path containing a space (copy one to `/tmp`-less scratchpad path with a space): both display and colors update, `awww query` agrees, `qs log` clean. Stop `awww-daemon` and call `set` again: warning in log, `qs ipc call wallpaper current` unchanged; restart the daemon (`awww-daemon &`).

### Task 3: WallpaperPage UI and section registration

**Files:**
- Create: `modules/settings/WallpaperPage.qml`
- Modify: `modules/settings/SettingsWindow.qml` (set `ready: true` for `wallpaper`; add `wallpaperPage` Component and map `wallpaper: wallpaperPage` in the Loader's `sourceComponent` object near line 275; extend `keywords` with "Fit", "Fill color", "Transition duration")
- Modify: `config/Appearance.qml` (tokens under `settings` for thumbnail grid cell size/columns and preview height, only what the page needs)

**Interfaces:**
- Consumes: `Wallpaper.outputs`, `colorSource`, `apply(path, output)`, `preview(path)`, `random()`, `addImages(paths)`, `Wallpaper.model` (FolderListModel), `Wallpaper.thumbnail(path)`; components `SettingsCard`, `SettingRow`, `Segmented`, `StepSlider`, `Dropdown`, `Toggle`, `PillButton`. Read `AppearancePage.qml` first for exact property names of these components and copy its usage patterns.
- Produces: the page. Layout order: (mirror toggle, monitor dropdown, color-source dropdown — all three only when `Wallpaper.outputs.length > 1`), preview of the selected output's current image, Fit card (resize Segmented crop/fit/stretch/no; gravity dropdown visible only for crop; fill color swatches visible only for fit/no; filter dropdown), Transition card (type dropdown with awww types `none simple fade left right top bottom wipe wave grow center any outer random`; duration StepSlider 0.2–5 s; fps Dropdown 30/60/120; "Test" PillButton calling `Wallpaper.preview(current)`), actions row (Random, Add images), thumbnail grid (click applies to the selected output via `Wallpaper.apply(path, selectedOutput)`).

- [ ] **Step 1: Create the page** with Fit and Transition cards bound two-way to `Settings.wallpaper.*` and register it in `SettingsWindow` as above. Open with `qs ipc call settings open wallpaper`; expect the page renders in dark and light, log clean.
- [ ] **Step 2: Add preview, gallery grid and actions.** Changing resize mode must re-apply the current image to all targeted outputs (call `Wallpaper.apply` with the current path, bypassing the `path === current` guard through a `reapply()` helper added to the service).
- [ ] **Step 3: Multi-output rows** shown only when `Wallpaper.outputs.length > 1`. Verify by temporarily overriding `outputs` with two fake entries in a scratch edit (revert it): rows appear, mirror toggle hides the monitor dropdown.
- [ ] **Step 4: "Add images"** picks files through `FileDialog` from `QtQuick.Dialogs` if it works under Quickshell, otherwise a `Process` using whichever of `zenity`/`kdialog` is installed (none are today: if neither exists, replace the button with a line telling the user to drop files into `~/Pictures/Wallpapers`, which the folder model already watches, and list that as a deviation in the final report).
- [ ] **Step 5: Verify with screenshots** (`grim`): page in dark and light, crop vs fit with a non-16:9 image (`awww query` shows no error), transition type `wipe` with "Test", search "papel de parede" opens the page, `hyprctl configerrors` and `qs log` clean.

### Task 4: Docs and wrap-up

**Files:**
- Modify: `docs/rice-progress.md` (new bullet "Settings phase 2c", update `## Next`, add gotchas such as the removed `[config.wallpaper]` block)
- Modify: `design/references/settings/brief.md` (note phase 2 split into 2a Sound, 2b Power, 2c Wallpaper and the per-monitor decisions)

- [ ] **Step 1: Write the progress entry** listing what was verified and what was not (2+ monitors, drag/click behaviors not injectable).
- [ ] **Step 2: Report to the user** and ask if they want a commit (`feat(quickshell): add wallpaper section to settings`).
