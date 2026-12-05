# Island: system monitor tab, game mode and caffeine

Batch 2 of `pendentes.md`. Size: small change.

## Intent

A quick overview of the machine inside the island, and two one-click modes: one
for playing with more FPS, one to keep the computer awake.

## Goals

- The control center's Wallpaper tab is replaced by a System tab, readable at a glance.
- General gets two toggles below Do Not Disturb and Night Light: Game Mode and Caffeine.

Non-goals: process list or killing processes, GPU usage, a new wallpaper
switcher (separate pending item), keybinds for the two modes.

Anti-goals: anything polling while the tab is closed; game mode overwriting the
user's saved settings; a mode left on without the user noticing after a reboot.

## Approaches

- **A. Three rings (chosen by the user).** CPU, RAM and disk as `ProgressRing`s,
  a network line with a sparkline, uptime. Short and read in a second; only the
  network shows history.
- B. Four cards with 60 s charts. Shows trends, but denser, and the charts start
  empty on every open because the monitor only runs while visible.
- Repeating the Settings > System rows. Little work, poor at a glance.

## Design

System tab (`modules/bar/SystemTab.qml`):

```
   ( 23% )     ( 61% )     ( 48% )
    CPU          RAM         Disk
   52 °C      4.9 / 8 GB  112 / 234 GB

 Network  down 1.2 MB/s  up 80 KB/s   [sparkline]
 Up 3h 12min
```

- Data from the existing `SystemInfo` service, requested with `monitor(true, owner)`
  only while the island is expanded on this tab, released otherwise.
- Disk is the root filesystem. Temperature lines (CPU, and GPU when a sensor
  exists) are hidden when there is no value.
- Header icon changes from palette to a chart glyph; tab name "System".
- `modules/bar/WallpaperTab.qml` is removed, along with anything only it used.
  The `Wallpaper` service, its IPC and Settings > Wallpaper stay.

General tab: the toggle grid becomes 2x3.

Game Mode (`services/GameMode.qml`):

- On: Hyprland animations, blur and shadows off through `hyprctl eval`; shell
  animations off. Gaps, borders and rounding are untouched.
- Nothing is written to the settings files. Off restores the saved values.
- Applied again after every Hyprland reload (a wallpaper change causes one).

Caffeine:

- On: the shell's idle timers (dim, lock, screen off, suspend) are paused.
- Locking on lid close or before a manual suspend (`hypridle`) still happens.

Both modes survive a shell config reload and are off after the session restarts.
IPC: `qs ipc call gamemode toggle|state`, `qs ipc call caffeine toggle|state`.

## Left to the builder

Sizes, spacing and ring colors from `Appearance` and `Colors`; toggle icons;
status texts.

## Verification

Screenshots of both tabs (dark and light), `SystemInfo.active` false after
closing, `hyprctl getoption` for game mode before and after a wallpaper change,
no idle lock with caffeine on and a short test timeout, clean `qs log`.
