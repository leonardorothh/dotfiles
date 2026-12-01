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

- Slice 2 tested by the user by clicking: all OK.
- Bar slice 3 built (2026-12-01): service `Notifs` (NotificationServer, owns `org.freedesktop.Notifications`; tracks every notification until dismissed; DND suppresses the popup except critical; IPC `qs ipc call notifs clear|dnd`). Island mode `notification` (`NotificationEventView`, click opens Overview). Overview tab is now 620 px wide (control center width follows the tab): top strip unchanged, below it `NotificationList` (grouped by app, clear all, dismiss group/card, action buttons, card click runs the `default` action) and `Calendar` (month grid, arrows, click title returns to today). Component `AppIcon` (theme icon or bell fallback). Qt icon theme set to Papirus-Dark in qt5ct/qt6ct (matches GTK) so `Quickshell.iconPath` resolves app icons.
  - Verified by screenshot: popup, grouped list, critical border, action buttons render, DND suppresses popup, theme icons, log clean. Not verified by click: action buttons, dismiss, clear all button, calendar arrows, list scroll.
  - Tested by the user by clicking (actions, dismiss, clear all, calendar arrows, scroll): all OK.

- Bar slice 4 built (2026-12-01): service `Wallpaper` (FolderListModel over `Config.wallpaper.directory`, current from `awww query`, apply through matugen, thumbnail cache in `~/.cache/rice/wallpapers` via `magick`, IPC `qs ipc call wallpaper random|set <path>|current`), `WallpaperTab` (4-column scrollable grid, accent border on current, spinner + dimming while applying, random button). `Cover` gained `fallbackIcon` and `status`.
  - Verified: grid renders, scroll to current, random and set apply (palette changed live and back), spinner/dimming, thumbnails load instantly after a cold restart, log clean. Not verified by click: thumbnail click, random button click, hover.

- Bar slice 5 built (2026-12-01): service `Focus` (countdowns + Pomodoro 25/5 x4, long break 15; absolute end time in PersistentProperties so reloads keep it; phase end sends a critical `notify-send` so it shows with DND on; IPC `qs ipc call focus start <min>|pomodoro|toggle|stop|skip`), `FocusTab` (ring + time, -/+ minutes, Start, Pause/Skip/Stop, preset chips), pill segment (ring + mm:ss) while a timer runs. `PowerTab`: Lock (disabled until the custom lock module), Suspend, Logout (`hl.dsp.exit()`), Restart, Shutdown; inline confirm with a 5 s countdown ring; uptime line. New components `ProgressRing`, `PillButton`. All five control center tabs are now enabled.
  - Verified by screenshot/IPC: both tabs render, pomodoro, skip to break (green), pause, pill segment, 1 min timer end notification, log clean. Not verified by click: tab buttons, chips, -/+, power confirm flow (nothing was run).

- Slice 5 tweaks (2026-12-01, user request): pill shows only the time (no weather, date or clock icon; focus timer segment stays). Media events: announced once per player and track (resume, pause, seek and browser buffering no longer re-announce); when everything pauses the shell keeps the last playing player instead of jumping to Spotify. Notification event: 400x80, more padding and line spacing.

- Notification event reworked (2026-12-01, user request): compact pill (230x36) with app icon + generic "Notification received", 2.5 s; content only in the control center. Critical ones show their summary in red (6 s). Media: resume announces again after a pause of at least `Config.island.resumeAnnounceMs` (3 s); shorter pauses (browser seek/buffering) do not. Verified with Spotify via playerctl.

- Esc closes the expanded island (`Bar.qml`: layer keyboard focus OnDemand only while expanded + `Keys.onEscapePressed`). Not verified here (no key injection tool): user test pending.

- Slice 5 and Esc tested by the user: all OK. The bar is done.

- Launcher built (2026-12-01), brief in `design/references/launcher/brief.md`. Island mode `launcher` (`modules/launcher/`: `Launcher` with search field + tab strip, `AppsPage`, `CalcPage`, `EmojiPage`, `ClipboardPage`, `LauncherList`, `LauncherRow`). Services `Apps` (DesktopEntries, fuzzy + usage counts in `~/.cache/rice/launcher-usage.json`), `Calc` (own recursive descent parser, no eval), `Emoji` (`unicode-emoji` emoji-test.txt, 1923 entries), `Clipboard` (cliphist list/decode/delete/wipe, image thumbnails in `~/.cache/rice/clipboard`). SUPER+R = `qs ipc call launcher toggle` (`vars.menu`, wofi no longer bound). IPC `qs ipc call launcher open <apps|calculator|emoji|clipboard>`.
  - Verified: all four tabs render (screenshots), clipboard thumbnails, calculator parser (17 cases in a qml6 offscreen test), log clean. Not verified: typing, keyboard navigation, Enter/Delete actions, launching an app, copying (no key injection tool here). User test pending.

  - Tested by the user: all OK. Tweaks after the test: Left/Right switch tabs (move in the grid on the Emoji tab); Calculator history has a Clear button, a per-row delete button and Delete on the selected row. Clipboard thumbnail decode re-runs when new entries arrive during a run. Not verified by click/keys: the tweaks.

- Lockscreen built (2026-12-01), brief in `design/references/lock/brief.md`. `modules/lock/` (`LockScreen` = WlSessionLock + PamContext `login`; `LockSurface`, `PasswordField`, `LockMedia`, `LockPower`). New services: `Settings` (user prefs JSON in `~/.config/rice/settings.json`, base for the future settings module; weather location moved there), `Session` (lock flag persistent across reloads, power actions, DPMS, IPC `qs ipc call lock lock|isLocked`, no unlock call), `Idle` (IdleMonitors from `Settings.idle`). Components `Avatar`, `Cover` (moved from bar). Power tab Lock tile enabled. Hyprland: SUPER+L, hypridle autostart (`hypr/.config/hypr/hypridle.conf`, only before sleep), `misc.allow_session_lock_restore`.
  - Tested by the user (real lock, PAM, idle...): all OK. Tweaks: status icons removed; power buttons bigger (44 px round) with SVG icons (`assets/icons/`, `components/SvgIcon.qml`).
  - Verified: log clean, settings file created with defaults, lock UI in a preview window (hint, media card, status, power buttons, wrong-password state), DPMS off/on dispatch. Not verified: real lock + PAM unlock, typing, idle timers, lock before suspend, power buttons click (needs the user).

- System tray built (2026-12-01): `modules/bar/TrayRow.qml` (horizontal row, right-aligned under the calendar in the Overview tab, 22 px icons; the row and its 32 px exist only while some app has a tray item; left = activate or menu for menu-only items, right = menu, middle = secondaryActivate, wheel = scroll; passive items not dimmed, Spotify always reports Passive), `TrayMenu.qml` (QML menu card above the row via `QsMenuOpener`, submenus drill down with a back header, check/radio states, disabled entries, `_` mnemonics stripped; outside click or Esc closes it). Open item in `ShellState.trayMenuItem`. IPC `qs ipc call tray menu <index>|close`. `island.maxHeight` 420 -> 440.
  - Verified: Spotify + a test AppIndicator render, both menus open via IPC (checkbox, separator, submenu chevron, disabled entry), log clean. Not verified by click: activate, submenu drill-down, entry trigger, Esc/outside close.

- Pill equalizer (2026-12-01, user request): `services/Visualizer.qml` runs `cava` (raw ASCII, config `assets/cava/pill.conf`, 5 bars, 30 fps, PipeWire) only while `Media.isPlaying`; `components/Equalizer.qml` draws 5 rounded bars (3 px wide, up to 14 px, primary color) left of the time in `PillView`. Hidden if cava is missing or exits. `cava` installed from `extra`.
  - Verified: bars move with Spotify playing, cava stops on pause, log clean. Approved by the user.

- Auth prompts (2026-12-01), brief in `design/references/auth/brief.md`. Service `Auth` (polkit agent via `PolkitAgent` + sudo askpass queue, one request shown at a time, pending sudo requests kept across config reloads in PersistentProperties), island mode `auth` (`modules/auth/AuthView.qml`) that takes over any state. `scripts/askpass.sh`: FIFO in `$XDG_RUNTIME_DIR/rice-askpass`, `qs ipc call askpass request -- ...`, answer line `+<password>` or `-`, 300 s timeout, terminal fallback. A wrong sudo password is detected by sudo asking again with the same pid within `Config.auth.retryWindowMs`. fish: `sudo` = `sudo -A` when `SUDO_ASKPASS` and Wayland are set. IPC `qs ipc call askpass cancel|state`. A faillock lockout is shown instead of looping (see `Faillock` below).
  - Verified: polkit agent registers (no other agent was running), `pkexec true` succeeded with the password typed by the user, sudo prompt shows the command, cancel ends sudo ("no password was provided"), queue of 2, prompt kept across a reload, log clean. Not verified: real sudo password, wrong password retry (sudo and polkit), Esc, Ctrl+C in the terminal while the prompt is open.
  - Tested by the user: real sudo password works after the faillock lockout expired; wrong password shows the error; Esc and Ctrl+C cancel.

- Blur (2026-12-01, user request): layer rule `rice-bar` now has `blur = true, ignore_alpha = 0.2` (only the island's pixels get blurred, not the whole 660x466 surface); island fill at `Appearance.island.backgroundOpacity` 0.72. Verified by screenshot (at 0.3 the text behind turns into a blur). The lockscreen is a session lock, not a layer: it keeps its own MultiEffect blur.
- Fix: `WorkspaceDots.focus()` clashed with `Item.focus`, so clicking a workspace dot did nothing; renamed `focusWorkspace()`.

- Lockscreen tweaks (2026-12-01, user request): `LockOsd` shows the volume/brightness pill (the island's `OsdView`) at the top while locked; the Hyprland media keys already had `locked = true`. `LockMedia` expands on click (440 px): 128 px cover that morphs from the small one, title, artist, album, player name, seek bar with elapsed / remaining time (live while dragging), bigger controls; click again folds it. `Media` gained `album`, `playerName`, `length`, `position`, `formatTime()`.
  - Verified in a preview window (copy of the config with the surface in a FloatingWindow, no real lock): volume pill, expanded card with Spotify, log clean. Not verified: on the real lock, brightness keys, seek drag, click to fold.

- Service `Faillock` (2026-12-01, user request): parses `faillock --user $USER` (no root needed) with deny / fail_interval / unlock_time from `/etc/security/faillock.conf`; `locked`, `message` ("Too many failed attempts. Try again in m:ss", ticking). The tally is shared by sudo, polkit and the lockscreen, so all three prompts show it: refreshed when a prompt opens and after each failure. Replaces the check that lived in `askpass.sh`.
  - Verified: parser against the real 04:39 lockout (ends 04:49:12, same as PAM), lock preview with a faked lockout shows the countdown, log clean. Not verified: a real lockout on the real lock / polkit prompt.

- YouTube thumbnail previews (2026-12-01, user request): Firefox reports them over MPRIS as normal tracks, with the listing page as `xesam:url` and no length (checked with dbus-monitor). `Media.isPreview(p)`: media on a youtube.com page other than /watch, /shorts, /live, /embed. A preview counts as paused: it does not announce, does not become the active player and does not drive the equalizer. Clicking into the video announces it. Ads: YouTube puts the advertiser's title/artist in the media session on the same /watch URL; `Media.isAd(p)` = a YouTube track whose title is in no window title (`ToplevelManager`; the tab title keeps the real video). Ads still play and are controllable but do not announce; the video after the ad does. Trade-off: a YouTube video in a background tab does not announce. Debug: `qs ipc call media info`. Tested by the user: previews and ads no longer announce.

## Next
- The settings module (behind the General tab's settings button).

## Gotchas learned
- `matugen image <wallpaper>` without a terminal fails ("Multiple source colors found"). Always pass `--source-color-index 0` (index 0 reproduces the current colors: primary #ffb688). Current wallpaper: `~/Pictures/Wallpapers/retro-room.png`.
- Quickshell was built against Qt 6.12.0 but the system has Qt 6.12.1 (Arch rebuild pending). No crashes seen yet; if the shell closes unexpectedly, suspect this first.
- Screen is 1366x768 (eDP-1): panels must fit in 768 px height.
- When testing a quickshell config, `timeout ... | grep` loses the output; redirect to a log file instead. `qs -p <path>` runs a config without stowing.
- The running process is named `qs`, not `quickshell`: restart with `pkill -x qs; qs -d`. `pkill -x quickshell` matches nothing and leaves duplicate bars.
- Hyprland runs a Lua config: `Hyprland.dispatch` / `hyprctl dispatch` take Lua (`hl.dsp.focus({ workspace = 2 })`), not `workspace 2`. Check `Hyprland.usingLua`.
- Hover on a card that has child buttons: use a passive `HoverHandler`, not `MouseArea.containsMouse` (child MouseAreas steal the hover).
- Notifications live only in memory: kept across config reloads (`keepOnReload`), lost when `qs` restarts.
- `Repeater` is itself a child of its `Row`: use `repeater.itemAt(i)` (guarded by `repeater.count`) instead of `row.children[i]`.
- Quickshell reloads the config on any file save under it, scripts included: singleton state is lost unless kept in `PersistentProperties`.
- pam_faillock (Arch default deny=3, unlock_time=600): a cancelled sudo askpass ("no password was provided") counts as a failure. Three test cancels locked the user out of sudo for 10 min. Test the sudo prompt by running `scripts/askpass.sh` directly (no PAM), and end a real test sudo with `pkill -KILL` (no failure recorded), never with cancel.
- `qs ipc call` parses arguments starting with `-` as options: pass `--` before them.
- The base `colors.json` path is hardcoded in `services/Colors.qml` (`basePath`) because the file is temporary.
- Do not name a QML id after an Item property (`focus`, `visible`, ...): use `focusTab`.
- Do not switch a layer to `WlrKeyboardFocus.Exclusive` together with `HyprlandFocusGrab`: the surface change clears the grab at once. Use `OnDemand`; the grab hands the panel the keyboard.
- `qml6` test runs log to journald when stderr is not a tty: set `QT_FORCE_STDERR_LOGGING=1`.
- Hyprland Lua DPMS: `hl.dsp.dpms({ action = "off" | "on" })` (verified with `dpmsStatus`).
- Do not write another property from `onXChanged` of a binding-backed property that other bindings read: the first lazy read fires the handler mid-evaluation (binding loop). Use `Connections` on the source instead.
- A 360 degree `PathAngleArc` with `Shape.CurveRenderer` renders with seams: draw full circles as a bordered `Rectangle`.
