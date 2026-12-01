# Rice progress

Read this first in a fresh session, then `.claude/skills/rice/SKILL.md` and `design/references/<module>/brief.md`.

## Done
- Skill `rice` written and tested (iteration 1); intake rule relaxed afterwards (not re-tested). Test cases in `.claude/skills/rice/evals/`.
- Quickshell 0.3.2 installed (repo `extra`). Base package in `quickshell/.config/quickshell/`, stowed to `~/.config/quickshell`:
  - `shell.qml` (entry, run with plain `qs`), `services/Colors.qml` (live palette), `config/Appearance.qml` (SF Pro fonts, sizes, radius, spacing, motion).
  - Verified on the real machine: log clean, accent colors update live when matugen runs.
- Matugen template `templates/colors.json` now includes `semantic_ansi`.
- Fonts: `apple-sf-fonts` installed (SF Pro Text/Display, SF Mono...). Terminal and VS Code stay on JetBrainsMono Nerd Font Mono.
- Bar intake finished: see `design/references/bar/brief.md` (decisions, build order, open questions).

- Bar slice 1 built (2026-12-01): `modules/bar/` (Bar, Island state machine pill/media/osd/expanded, views), services `Time`, `Weather` (Open-Meteo via curl), `Media` (MPRIS), `Audio` (PipeWire), `Brightness` (sysfs poll), components `StyledText`, `Icon`, `IconButton`, `PageDots`, `ProgressLine`, `config/Config.qml`. Verified: pill, volume OSD, expanded view (via `qs ipc call island expand`), log clean. Layer rule `rice-bar` (no_anim) added.
  - Not yet verified: media event and controls (no MPRIS player was running), brightness OSD (`brightnessctl` not installed, so the Fn keys do nothing).
  - Page dots in the expanded view switch between MPRIS players (shown only with 2+ players).

- Slice 1 tested by the user (media event, seekable progress). Brightness OSD verified after installing `brightnessctl`.
- Waybar removed from autostart, replaced by `qs` (user's choice, 2026-12-01).
- Bar slice 2 built (2026-12-01): the expanded island is now the control center (`modules/bar/ControlCenter.qml`): header with 5 tab icons (Focus, Wallpaper, Power dimmed until their slices), `OverviewTab` (former ExpandedView), `GeneralTab` (Wi-Fi, Bluetooth, DND, Night Light tiles; power profile; battery; volume/mic/brightness sliders), `WorkspaceDots` footer. New services `Network`, `BluetoothStatus`, `Power`, `NightLight` (owns a hyprsunset process), `ShellState` (DND, survives reloads only). IPC: `qs ipc call island open <tab>`.
  - Verified by screenshot: both tabs render, log clean. Not verified by click: toggles, profile switch, sliders, workspace click, night light.

## Next
- User tests slice 2 by clicking. Then slice 3: Overview tab with notifications (NotificationServer replacing mako/dunst, honoring `ShellState.dnd`) + compact calendar.

## Gotchas learned
- `matugen image <wallpaper>` without a terminal fails ("Multiple source colors found"). Always pass `--source-color-index 0` (index 0 reproduces the current colors: primary #ffb688). Current wallpaper: `~/Pictures/Wallpapers/retro-room.png`.
- Quickshell was built against Qt 6.12.0 but the system has Qt 6.12.1 (Arch rebuild pending). No crashes seen yet; if the shell closes unexpectedly, suspect this first.
- Screen is 1366x768 (eDP-1): panels must fit in 768 px height.
- When testing a quickshell config, `timeout ... | grep` loses the output; redirect to a log file instead. `qs -p <path>` runs a config without stowing.
- The running process is named `qs`, not `quickshell`: restart with `pkill -x qs; qs -d`. `pkill -x quickshell` matches nothing and leaves duplicate bars.
- Hyprland runs a Lua config: `Hyprland.dispatch` / `hyprctl dispatch` take Lua (`hl.dsp.focus({ workspace = 2 })`), not `workspace 2`. Check `Hyprland.usingLua`.
- `Repeater` is itself a child of its `Row`: use `repeater.itemAt(i)` (guarded by `repeater.count`) instead of `row.children[i]`.
- The base `colors.json` path is hardcoded in `services/Colors.qml` (`basePath`) because the file is temporary.

## Not committed yet
Everything above except `colors.json` (already pushed): `.claude/`, `design/`, `docs/`, `quickshell/`, matugen template, `.gitignore`. Commit per module when the user asks.
