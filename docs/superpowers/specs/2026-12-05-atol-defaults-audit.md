# Atol defaults audit (batch 3, task 3.1)

Date: 2026-12-05. Status: decided.

Scope: every Hyprland Lua file, every defaults file and every value the shell still holds as a
literal (`config/Config.qml`, `config/Appearance.qml`). Verdicts:

- **keep**: product, stays where it is.
- **defaults**: product value, but a literal in code; move it to `defaults/*.json`.
- **drop**: describes the author or this machine; remove from the versioned files (a migration
  keeps the author's own value in `settings/` when it is a user setting).
- **task**: the column names the batch 3 task (or batch) that settles it.

## Hyprland Lua

| File | Item | Verdict | Task | Note |
|---|---|---|---|---|
| `hyprland.lua` | load order | keep | 6 | `user/*.lua` require goes here |
| `hypridle.conf` | lock before sleep | keep | | product behavior |
| `config/autostart.lua` | `awww-daemon`, `qs`, `hypridle`, two `cliphist` watchers | keep | | shell dependencies |
| `config/autostart.lua` | `nm-applet` | drop | | decided: the shell has its own network UI |
| `config/autostart.lua` | unused `local vars` | drop | 3.4 | dead code |
| `config/binds.lua` | bind set and ids | keep | 3.4 | final list decided there |
| `config/binds.lua` | `"SUPER + Print"` | defaults | 3.4 | literal `SUPER`, the rest uses `mod` |
| `config/binds.lua` | volume step `5%`, brightness step `5` | defaults | 3.3 | to `input.json` or a `media` key |
| `config/binds.lua` | `~/.config/quickshell/scripts/brightness-step.sh` | keep | | stow path, same on every machine |
| `config/env.lua` | Qt/GTK env | keep | | |
| `config/env.lua` | commented `ecosystem`/`hl.permission` block | drop | 3.3 | dead comment |
| `config/monitors.lua` | catch-all `preferred`, `auto`, scale 1 | keep | | no machine-specific monitor |
| `config/settings.lua` | apply order | keep | | |
| `config/vars.lua` | `mainMod = SUPER` | keep | 3.4 | |
| `config/vars.lua` | `terminal = kitty` | defaults | 5 | `defaults/apps.json` |
| `config/vars.lua` | `browser = firefox` | defaults | 5 | decided: Brave Origin (check the package name) |
| `config/vars.lua` | `fileManager = nemo` | defaults | 5 | decided: Nautilus |
| `config/vars.lua` | `menu`, `lock` | keep | | shell IPC |
| `lib/*.lua` | binds, displays, gamemode, input, json, settings | keep | | logic, no values |
| `rules/layers.lua` | `allow_new_top_layers_over_existing_fullscreen`, slurp, hyprpicker, `rice-bar`, `rice-dock`, `rice-capture` | keep | 3.5 | all product |
| `rules/windows.lua` | `suppress-maximize-events` | keep | 3.5 | decided: apps never maximize themselves out of the tiling |
| `rules/windows.lua` | `fix-xwayland-drags`, `move-hyprland-run` | keep | 3.5 | |
| `rules/windows.lua` | `rice-settings` size `900 600` | defaults | 3.5 | same number as `Appearance.settings`; one source |
| `rules/windows.lua` | title `Rice Settings` | rename | 3.5 | decided: `Atol Settings`; also `BluetoothAgent.qml`, `SettingsWindow.qml` |
| `rules/windows.lua` | `vscode-opacity` 0.96 | drop | 3.5 | personal app rule; goes to `user/*.lua` |
| `theme/animations.lua` | curves and leaf speeds/styles | defaults | 3.3 | to `defaults/hyprland.json` |
| `theme/animations.lua` | `min_speed`/`max_speed` | keep | | clamp, not taste |
| `theme/appearance.lua` | fallback colors `a4c8f8`/`d0b4f5`/`383838` | defaults | 3.2 | lilac; replace with Atol Dark |
| `theme/colors.lua` | generated | keep | | not in git |

## Defaults files

| File | Key | Verdict | Task | Note |
|---|---|---|---|---|
| `appearance.json` | `fontText`/`fontDisplay` = SF Pro | defaults | 3.8 | decided: Inter; SF Pro stays selectable when installed |
| `appearance.json` | `iconTheme` Papirus, `cursorTheme` Adwaita 24 | keep | 3.8 | decided there, after new themes are picked |
| `appearance.json` | `opacity`, `blur`, `shadows`, `radius`, `fontSize`, `fontWeight`, `animations*`, `scale`, `accentFromWallpaper`, `folderColor` | keep | 3.8 | review values there |
| `bar.json` | all | keep | 3.8 | `visualizer: true` needs `cava` in the package list |
| `capture.json` | `~/Pictures/Screenshots`, `~/Videos/Recordings` | defaults | 3.8 | decided: empty default = `$(xdg-user-dir PICTURES)/Screenshots` and `$(xdg-user-dir VIDEOS)/Recordings` |
| `displays.json` | all | keep | | empty profiles |
| `dock.json` | `pinned: []` | defaults | 3.8 | decided: terminal, file manager and browser from `apps.json` |
| `dock.json` | everything else | keep | | |
| `hyprland.json` | all present keys | keep | 3.3 | completed there |
| `hyprland.json` | `misc.force_default_wallpaper: -1`, `disable_hyprland_logo: false` | defaults | 3.3 | the shell draws the wallpaper; `0`/`true` avoid the anime girl flash on start |
| `idle.json` | all | keep | | |
| `input.json` | `layouts: [br]` | drop | | personal; empty list = follow `localectl` X11 layout, else `us` |
| `input.json` | `devices: [epic-mouse-v1 -0.5]` | drop | | the author's mouse |
| `input.json` | everything else | keep | | |
| `network.json` | `proxy`, `firewallExceptions` | keep | | |
| `network.json` | `speedHistory` | drop | | state, not a setting; belongs in `~/.local/state/rice/` |
| `notifications.json` | all | keep | | |
| `power.json` | all | keep | | |
| `profile.json` | empty name/avatar | keep | 3.6 | |
| `shortcuts.json` | empty | keep | | |
| `theme.json` | `default/dark` | defaults | 3.2 | becomes `atol/dark` |
| `wallpaper.json` | all | keep | 3.8 | default wallpaper path added there |
| `weather.json` | Chapecó, coordinates, `America/Sao_Paulo` | drop | 8 | migration keeps the author's city in `settings/` |

## Shell literals

| File | Item | Verdict | Task | Note |
|---|---|---|---|---|
| `Config.qml` | `weather`, `island`, `alerts`, `brightness`, `focus`, `power`, `launcher`, `auth` | keep | | behavior tuning, not taste |
| `Config.qml` | `nightLight.temperature` 4000 | defaults | 3.8 | decided: a setting (default 4000 K) with a control in the settings |
| `Config.qml` | `wallpaper.directory` `~/Pictures/Wallpapers` | defaults | 3.8 | to `wallpaper.json`; decided: `$(xdg-user-dir PICTURES)/Wallpapers` |
| `Config.qml` | `appTheme.gtk` adw-gtk3 | keep | | product dependency |
| `Config.qml` | `updates.terminal` kitty | defaults | 5 | read `apps.json` |
| `Config.qml` | `locale` `en_US` | keep | 8 | region decides |
| `Appearance.qml` | `font.rounded` SF Pro Rounded, `font.mono` and `font.icon` JetBrainsMono | defaults | 3.8 | with the Inter decision; `apply-fonts.sh` repeats `mono` |
| `Appearance.qml` | spacing, motion, island, dock, lock, auth sizes | keep | | design tokens |
| `Settings.qml` | `legacyPath` `settings.json` | keep | | until the old-file migration is retired |

## Outside this audit

Other stow packages (`kitty`, `fish`, `starship`, `fastfetch`, `btop`, `vscode`, `gtk`, `qt`) are
checked in the "conferir as configurações padrão" item, not here. No `/home/<user>` or author name
was found in the shell, Hyprland or defaults files.
