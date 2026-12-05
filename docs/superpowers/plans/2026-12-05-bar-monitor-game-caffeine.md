# Island System Tab, Game Mode and Caffeine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the island's Wallpaper tab with a system overview and add Game Mode and Caffeine toggles to the General tab.

**Architecture:** The new tab reuses the `SystemInfo` service with an owner request tied to visibility. Caffeine is a flag the shell's idle timers read. Game Mode is a flag that `Appearance`, `Look`, `WindowSettings` and its own `hyprctl eval` respect; it never writes settings.

**Tech Stack:** Quickshell 0.3.2 (QML), Hyprland Lua config (`lib.settings.preview`), qml6 offscreen tests.

**Spec:** `docs/superpowers/specs/2026-12-05-bar-monitor-game-caffeine-design.md`

## Global Constraints

- Paths below are relative to `quickshell/.config/quickshell/` unless they start with `tests/` or `docs/`.
- No hex colors or literal font families in QML: `Colors`, `Appearance`, `StyledText`, `Icon`.
- UI strings, code and comments in English. Names: tab `System`, tiles `Game Mode` and `Caffeine`.
- Nothing polls while the System tab is not visible.
- Game Mode writes nothing to `~/.config/rice/settings/`.
- Both modes survive a shell config reload (`PersistentProperties`) and start off in a new shell process.
- Screen is 1366x768; the control center stays within `Appearance.island.maxHeight`.
- Commit only if the user has asked for commits; otherwise skip every commit step.

## Review Focus

- Wallpaper change (Hyprland reload) with Game Mode on: blur, shadows and animations stay off.
- `qs` restarted while Game Mode is on: the new shell starts with the mode off and the effects back.
- Changing a Windows or Appearance setting with Game Mode on: it does not bring effects back; turning the mode off applies the newest values.
- Island closed (Esc, click outside, covered by OSD) on the System tab: `SystemInfo.active` becomes false.
- Machine without a temperature sensor, or before the first sample: no "NaN", "null" or empty "°C".

---

### Task 1: System tab replaces Wallpaper

**Files:**
- Create: `modules/bar/SystemTab.qml`
- Modify: `services/SystemParse.js`, `tests/qml/system_parse_test.qml`, `modules/bar/ControlCenter.qml`, `modules/bar/Island.qml` (ControlCenter instance), `config/Appearance.qml` (drop `wallpaperColumns`, `wallpaperGridHeight`; add ring size token)
- Delete: `modules/bar/WallpaperTab.qml`

**Interfaces:**
- Consumes: `SystemInfo.monitor(on, owner)`, `.cpuUsage`, `.memUsed`, `.memTotal`, `.disks`, `.temps`, `.rxRate`, `.txRate`, `.rxHistory`, `.txHistory`, `.uptime`; `ProgressRing`, `Sparkline`.
- Produces: `P.rootDisk(disks) -> row | null`; `ControlCenter.shown: bool` (set by `Island` to `root.mode === "expanded"`); `SystemTab.active: bool`.

- [ ] **Step 1: Add failing tests** to `tests/qml/system_parse_test.qml`, using its existing check helper:

```js
check("root disk", P.rootDisk([{ target: "/boot" }, { target: "/", size: 2 }]), { target: "/", size: 2 });
check("root disk missing", P.rootDisk([{ target: "/boot" }]), null);
check("root disk empty", P.rootDisk([]), null);
```

- [ ] **Step 2: Run** `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/system_parse_test.qml`. Expected: failure on the new checks.
- [ ] **Step 3: Implement `rootDisk(disks)`** in `services/SystemParse.js`, run again. Expected: all PASS.
- [ ] **Step 4: Write `SystemTab.qml`.** Width `Appearance.island.expandedWidth`. Three columns (CPU, RAM, Disk): `ProgressRing` with the percentage inside, label, detail line (CPU temperature; `used / total` with `formatBytes(n, true)` for RAM and `false` for disk). GPU temperature appended to the CPU detail as `GPU 48 °C` when not null. Below: `Network` line with `formatRate` down/up and a `Sparkline` (two series, `minMax: 10000`), then `Up <formatUptime>`. Null values leave the text empty or "—". `onActiveChanged`, `Component.onCompleted` and `onDestruction` call `SystemInfo.monitor(..., root)`.
- [ ] **Step 5: Wire it** in `ControlCenter.qml`: tab 3 becomes `{ name: "System", icon: "\u{f012a}" }` (chart), `SystemTab { active: root.shown && root.current === 3 }`. Delete `WallpaperTab.qml` and the two tokens; `grep -rn "WallpaperTab\|wallpaperGrid\|wallpaperColumns"` returns nothing.
- [ ] **Step 6: Verify live.** `pkill -x qs; qs -d`; open the island on the tab (`qs ipc show` for the island target's tab command, else click is a user test); screenshot with `grim` in dark and light; `qs ipc call system info` shows `"active":true` open and `false` after closing; `qs log` clean.
- [ ] **Step 7: Commit** `feat(quickshell): replace the island wallpaper tab with a system overview`

### Task 2: Caffeine

**Files:**
- Create: `services/Caffeine.qml`
- Modify: `services/Idle.qml`, `modules/bar/GeneralTab.qml`

**Interfaces:**
- Produces: singleton `Caffeine { property bool enabled; function toggle() }`, IPC target `caffeine`: `toggle(): string`, `state(): string` returning `on` / `off`.

- [ ] **Step 1: Write the service.** `enabled` aliases a `PersistentProperties` (`reloadableId: "caffeine"`).
- [ ] **Step 2: Gate the four `IdleTimer`s:** `active: !Caffeine.enabled` (`dimMonitor`: `!Caffeine.enabled && !Brightness.hasLightSensor`). `hypridle.conf` is not touched.
- [ ] **Step 3: Add the tile** after Night Light: title `Caffeine`, status `Staying awake` / `Off`, icon coffee `\u{f0176}`.
- [ ] **Step 4: Verify.** `qs ipc call caffeine toggle` prints `on`; `touch` a shell file and `state` still `on`; after `pkill -x qs; qs -d` it is `off`. Idle check: with `idle.screenOffMinutes` temporarily 1 and nobody touching input for 70 s, screens stay on with caffeine and go off without; restore the value. If the user is active, leave it as a user test.
- [ ] **Step 5: Commit** `feat(quickshell): add caffeine mode`

### Task 3: Game Mode

**Files:**
- Create: `services/GameMode.qml`
- Modify: `services/Look.qml`, `services/WindowSettings.qml`, `config/Appearance.qml`, `modules/bar/GeneralTab.qml`, `docs/rice-progress.md`, `pendentes.md` (mark the two items)

**Interfaces:**
- Consumes: `Look.reapplyHyprland()`, `WindowSettings.value("animations.enabled")`.
- Produces: singleton `GameMode { property bool enabled; function toggle() }`, IPC target `gamemode`: `toggle(): string`, `state(): string` returning `on` / `off`.

- [ ] **Step 1: Write the service.** Persisted like Caffeine (`reloadableId: "gameMode"`). `_apply()`: `Look.reapplyHyprland()` plus `hyprctl eval 'require("lib.settings").preview("hyprland", { animations = { enabled = X } })'`, X = `false` when on, else the `WindowSettings` value (true if undefined); log any reply other than `ok`. Runs on every `enabled` change, once after `Settings.loaded` at start (also when off), and, debounced 200 ms, on Hyprland `configreloaded` while on.
- [ ] **Step 2: Respect the flag.** `Look`: the eval sends `blur = 0, shadows = false` while on, and `_hyprState` includes the flag. `WindowSettings._flush`: while on, remove `animations.enabled` from the diff before sending. `Appearance._animFactor`: 0 while on.
- [ ] **Step 3: Add the tile** after Caffeine's neighbor so the grid reads DND, Night Light / Game Mode, Caffeine: title `Game Mode`, status `Effects off` / `Off`, icon gamepad `\u{f0297}`.
- [ ] **Step 4: Verify** with `hyprctl getoption animations:enabled`, `decoration:blur:enabled`, `decoration:shadow:enabled`: all off after `qs ipc call gamemode toggle`; still off after `qs ipc call wallpaper random` (then restore the previous wallpaper) and after `qs ipc call look set shadows true`, followed by `look revert`; back to the saved values after toggling off; restart `qs` while on, effects return. `git status` and `~/.config/rice/settings/` unchanged by the mode. Screenshot of General; `qs log` and `hyprctl configerrors` clean.
- [ ] **Step 5: Document** both modes and the System tab in `docs/rice-progress.md`, including what was not verified.
- [ ] **Step 6: Commit** `feat(quickshell): add game mode`
