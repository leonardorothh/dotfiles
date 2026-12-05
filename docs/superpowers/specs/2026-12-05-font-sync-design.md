# Font sync to GTK and Qt

## Intent

The font chosen in Settings > Appearance > Type should also apply to GTK and Qt
applications, so the whole desktop uses one UI font. Today the shell uses SF Pro
Text at 13 px while GTK uses `Sans 10` and Qt uses `Sans Serif 9`.

## Goals

- Body font (`Look.fontText`) and font size (`Look.fontSize`) apply to GTK and Qt.
- Apps follow the live preview and Revert, like the cursor does.
- Monospace slots use `JetBrainsMono Nerd Font Mono`.

## Non-goals

- Display font, text weight and shell scale stay shell-only. Apps use Regular.
- Terminal, VS Code, fontconfig aliases, antialiasing and hinting are untouched.
- No new settings or UI controls.

## Approaches

- **A. `scripts/apply-fonts.sh` called by `Look` (picked).** Same pattern as
  `apply-cursor.sh`; covers family and size with preview and Revert. Cost: the
  Qt5 and Qt6 font string formats differ.
- **B. fontconfig alias for `sans-serif`.** Little code, but ignores the chosen
  size and does not follow the sliders on its own.
- **C. matugen templates.** matugen would own whole files that other tools also
  edit, and every font change would run the theme pipeline.

## Design

`apply-fonts.sh <family> <size-px>`:

- Size in points: `px * 0.75`, rounded to the nearest integer (13 px gives 10 pt).
- `gtk-3.0` and `gtk-4.0` `settings.ini`: `gtk-font-name=<family> <pt>`.
- gsettings `org.gnome.desktop.interface`: `font-name` and
  `document-font-name` = `<family> <pt>`; `monospace-font-name` =
  `JetBrainsMono Nerd Font Mono <pt>`.
- `qt5ct.conf` and `qt6ct.conf`, section `[Fonts]`: `general` (UI family) and
  `fixed` (monospace family), each in that file's existing string format with
  Regular weight (50 in Qt5, 400 in Qt6).
- Rewrites only what differs, writes in place so stow symlinks survive, and skips
  missing files.

`Look`: a debounced timer and `Process`, triggered by changes to `fontText` or
`fontSize`. It also applies once after the settings store has loaded, because
saved values equal to the built-in defaults emit no change signal.

## Constraints

- The edited GTK and Qt files are versioned, so a font change shows up in git.
- Running apps may need a restart to pick up the new font.

## Verification

- A shell test in `tests/` runs the script against a temporary
  `XDG_CONFIG_HOME` with `gsettings` stubbed: values written, symlink kept,
  second run changes nothing.
- Live: `qs ipc call look set fontSize 15`, check the files and gsettings, then
  `look revert`; `qs log` stays clean; open one GTK and one Qt app.

## Left to the builder

Script internals and the debounce interval.
