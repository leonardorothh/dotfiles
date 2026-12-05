# System Alerts (phase 6b-1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The shell announces charger plug/unplug, low and critical battery, and counts down before the automatic lock and screen off.

**Architecture:** Pure decisions live in `services/AlertLogic.js`. `services/Alerts.qml` watches `Power` and two `IdleMonitor`s and exposes one current alert. The island gets an `alert` mode and `LockOsd` shows the same `AlertView`.

**Tech Stack:** Quickshell 0.3.2 (QML), UPower, `Quickshell.Wayland.IdleMonitor`, `notify-send`.

**Spec:** `docs/superpowers/specs/2026-12-05-settings-alerts-design.md`

## Global Constraints

- Paths below are relative to `quickshell/.config/quickshell/` unless they start with `tests/` or `docs/`.
- Battery thresholds 20 and 5; countdown lead 30 s; plug debounce about 1 s.
- Durations: charger 3 s, low 6 s, critical 10 s.
- Colors only from `Colors` (warning = `Colors.yellow`, critical = `Colors.red`); sizes and motion from `Appearance`; icons through `Icon`.
- No polling. The only repeating timer runs while a countdown is on screen.
- Code, comments and UI strings in English.
- Never trigger a real lock or screen off through the test IPC.
- Do not commit the matugen outputs or other files already modified in the working tree. Stage files by name.

## Review Focus

- Shell starts (or reloads) already below both thresholds: one critical alert, and no repeat on reload (Task 1 test, Task 2 persisted state).
- Battery device not ready (percent 0) at startup: no alert (Task 1 test).
- Timeouts of 0, equal lock and screen timeouts, or a timeout not longer than the lead: no bogus or immediate countdown (Task 1 test).
- Loose connector that toggles and returns within the debounce: no alert (Task 1 test, Task 2 timer).
- Password prompt open or opening while an alert is up: the prompt wins and stays usable (Task 3 check).

---

### Task 1: Alert decisions

**Files:**
- Create: `services/AlertLogic.js` (`.pragma library`)
- Test: `tests/qml/alert_logic_test.qml`

**Interfaces:**
- Produces:
  - `batteryStep(fired, percent, onBattery, low, critical) -> { fired, alert }`; `fired` is `"none" | "low" | "critical"`, `alert` is `"" | "low" | "critical"`; `percent` is 0..100, thresholds are inclusive, a threshold of 0 disables that level.
  - `warnTimeouts(lockMinutes, screenMinutes, leadSeconds) -> { lock, screen }`: idle seconds after which each countdown starts, 0 = no countdown.
  - `plugEvent(announcedOnBattery, onBattery) -> "" | "plug" | "unplug"`

- [ ] **Step 1: Write the failing test** (same harness as `tests/qml/system_parse_test.qml`: `check(name, got, want)`, exit code from `failures`; import as `L`)

```js
check("above low", L.batteryStep("none", 50, true, 20, 5), { fired: "none", alert: "" });
check("hits low", L.batteryStep("none", 20, true, 20, 5), { fired: "low", alert: "low" });
check("low once", L.batteryStep("low", 18, true, 20, 5), { fired: "low", alert: "" });
check("hits critical", L.batteryStep("low", 5, true, 20, 5), { fired: "critical", alert: "critical" });
check("start below both", L.batteryStep("none", 3, true, 20, 5), { fired: "critical", alert: "critical" });
check("critical once", L.batteryStep("critical", 2, true, 20, 5), { fired: "critical", alert: "" });
check("charger rearms", L.batteryStep("critical", 3, false, 20, 5), { fired: "none", alert: "" });
check("recovered rearms", L.batteryStep("low", 25, true, 20, 5), { fired: "none", alert: "" });
check("above critical rearms critical", L.batteryStep("critical", 10, true, 20, 5), { fired: "low", alert: "" });
check("not ready", L.batteryStep("none", 0, true, 20, 5), { fired: "none", alert: "" });
check("not ready keeps state", L.batteryStep("low", 0, true, 20, 5), { fired: "low", alert: "" });
check("low disabled", L.batteryStep("none", 15, true, 0, 5), { fired: "none", alert: "" });
check("critical disabled", L.batteryStep("none", 3, true, 20, 0), { fired: "low", alert: "low" });
check("warn both", L.warnTimeouts(5, 15, 30), { lock: 270, screen: 870 });
check("warn no lock", L.warnTimeouts(0, 15, 30), { lock: 0, screen: 870 });
check("warn equal", L.warnTimeouts(5, 5, 30), { lock: 270, screen: 0 });
check("warn off", L.warnTimeouts(5, 15, 0), { lock: 0, screen: 0 });
check("warn lead too long", L.warnTimeouts(1, 15, 60), { lock: 0, screen: 840 });
check("plug", L.plugEvent(true, false), "plug");
check("unplug", L.plugEvent(false, true), "unplug");
check("bounced", L.plugEvent(true, true), "");
```

- [ ] **Step 2: Run and see it fail**

Run: `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/alert_logic_test.qml`
Expected: load error, `AlertLogic.js` missing.

- [ ] **Step 3: Implement the three functions**
- [ ] **Step 4: Run again.** Expected: 21 PASS, no FAIL.
- [ ] **Step 5: Commit** `feat(quickshell): add alert decision logic` (both files)

### Task 2: Alerts service

**Files:**
- Create: `services/Alerts.qml` (singleton)
- Modify: `services/Settings.qml` (new `notifications` domain, included in `loaded`), `services/Notifs.qml` (`onNotification`), `shell.qml` (touch `Alerts.kind`)

**Interfaces:**
- Consumes: Task 1; `Power.{hasBattery, percentage, onBattery, charging, full, batteryStatus, batteryIcon}`, `Session.locked`, `Settings.idle`, `Config.island.settleMs`.
- Produces:
  - `Settings.notifications`: `chargerAlerts: true`, `batteryLow: 20`, `batteryCritical: 5`, `idleWarningSeconds: 30`.
  - `Alerts.kind: string`: `"" | "plug" | "unplug" | "low" | "critical" | "lock" | "screen"`. Precedence: critical event, then countdown, then other event.
  - `Alerts.icon: string`, `Alerts.text: string`, `Alerts.tone: string` (`"normal" | "warning" | "danger"`)
  - `Alerts.countingDown: bool`, `Alerts.progress: real` (1 down to 0), `Alerts.preempts: bool` (countdown or critical)
  - `signal raised()`: a new alert became current.
  - `dismiss(): void` (drops the current one), `test(name: string): void`
  - `Config.alerts`: `plugDebounceMs: 1000`, `chargerMs: 3000`, `lowMs: 6000`, `criticalMs: 10000` (add to `config/Config.qml`)
  - IPC target `alerts`: `info(): string` (JSON `{kind, text, fired, onBattery, percent, lockAt, screenAt}`), `test(name)`, `dismiss()`

Texts (`N` = rounded percent, `S` = remaining seconds, `·` as separator):

| kind | text | tone |
|---|---|---|
| plug | `Charging · N%` (`Plugged in` when not charging), plus ` · full in 48m` / ` · full` from `batteryStatus` | normal |
| unplug | `Unplugged · N%`, plus ` · 3h 10m left` | normal |
| low | `Low battery · N%` | warning |
| critical | `Battery critical · N%` | danger |
| lock | `Locking in Ss` | normal |
| screen | `Screen turns off in Ss` | normal |

The text binds live to `Power`. Statuses `Charging` and `On battery` add no suffix.

Behavior:
- Nothing is evaluated until `Settings.loaded` and `Config.island.settleMs` have passed. The battery check then runs once.
- `fired` and the announced `onBattery` live in `PersistentProperties` (`reloadableId: "alerts"`).
- Plug: `onBatteryChanged` restarts the debounce timer; on fire, `plugEvent` against the announced value. `chargerAlerts` off silences it. Plugging in also drops a showing low or critical alert.
- Battery: run `batteryStep` on percentage and onBattery changes, only with `hasBattery`. A real low or critical also runs `notify-send -a Battery -i battery-caution-symbolic -u <normal|critical> -h boolean:x-rice-announced:true "<Low battery|Battery critical>" "N% remaining"` as an argv list.
- `Notifs.onNotification`: when `n.hints["x-rice-announced"]` is true, track it and emit no `popup`.
- Countdowns: two `IdleMonitor`s with `respectInhibitors: true` and `timeout` from `warnTimeouts`; the lock one is disabled while `Session.locked`. Going idle sets a deadline `now + lead`; leaving idle, disabling the monitor, or reaching the deadline clears that countdown. A 250 ms timer runs only while one is set and also clears a deadline already past (resume from suspend).
- `test(name)` shows the alert with current battery values and the normal duration; test countdowns run 30 s and clear themselves. It posts no history entry and runs no action.

- [ ] **Step 1: Add the settings domain** following the `powerFile` pattern. Verify: `cat ~/.config/rice/settings/notifications.json` shows the four defaults.
- [ ] **Step 2: Write `Alerts.qml`, the `Config.alerts` block, the `Notifs` change and the `shell.qml` line.**
- [ ] **Step 3: Verify by IPC**

Run: `qs ipc call alerts test low; qs ipc call alerts info`
Expected: `kind` `low`, text `Low battery · N%` with N matching `upower -i /org/freedesktop/UPower/devices/battery_BAT1`; `lockAt` 270 and `screenAt` 870 with the current idle settings.
Run: `notify-send -a Battery -h boolean:x-rice-announced:true x y; qs ipc call alerts info; qs log | tail -20`
Expected: no popup, the entry is in the control center list, log clean. Dismiss it afterwards.

- [ ] **Step 4: Commit** `feat(quickshell): add Alerts service for battery, charger and idle warnings`

### Task 3: Show alerts in the island and on the lockscreen

**Files:**
- Create: `modules/bar/AlertView.qml`
- Modify: `modules/bar/Island.qml`, `modules/bar/Bar.qml` (layer), `modules/lock/LockOsd.qml`

**Interfaces:**
- Consumes: Task 2 `Alerts`.
- Produces: `AlertView` (no properties, reads `Alerts`): height `Appearance.island.eventHeight`, width at least `osdWidth` and at most `maxWidth`; icon, text, and a `ProgressLine` visible while `countingDown`. `Island.alertOpen: bool`.

Behavior:
- On `Alerts.raised`: ignored while `prompting`; ignored while `interactive` unless `Alerts.preempts`; otherwise stop `eventTimer`, clear the tray menu, set mode `alert`.
- `Alerts.kind` becoming `""` returns mode `alert` to `restingMode()`. When a prompt ends and an alert is still current, the island shows it.
- In mode `alert`, media and notification events are ignored; OSD is ignored only while counting down.
- Click on the shape in mode `alert` calls `Alerts.dismiss()` and does not expand.
- `Bar.qml`: `WlrLayershell.layer` is `WlrLayer.Overlay` while `island.alertOpen`, else `Top`.
- `LockOsd`: shown while an alert is current or the volume/brightness timer runs. A countdown or critical alert wins over the OSD; otherwise the newest wins. Size and radius follow the visible child.
- The README comment block at the top of `Island.qml` lists the new state.

- [ ] **Step 1: Implement the view and the three edits.**
- [ ] **Step 2: Verify each kind**

Run for each of `plug unplug low critical lock screen`: `qs ipc call alerts test <name>`, then `grim` a screenshot of the top of the screen (check the active workspace first).
Expected: text and tone as in the Task 2 table, countdown bar shrinking, island returns to the pill afterwards.

- [ ] **Step 3: Verify priorities**
  - `qs ipc call island expand; qs ipc call alerts test plug` -> control center stays. Same with `test critical` -> replaced by the alert.
  - Open a prompt by running `scripts/askpass.sh test` directly (no PAM, no faillock), then `alerts test critical` -> prompt stays; end it with `qs ipc call askpass cancel`.
  - With a fullscreen window, `alerts test low` -> visible in a screenshot.
  - Lock view: render `LockSurface` in a preview `FloatingWindow` from a temporary copy of the config (`qs -p`), as in the earlier lock tweaks; no real lock.
- [ ] **Step 4: Verify a real countdown.** Save `~/.config/rice/settings/idle.json`, set `lockMinutes` 0, `screenOffMinutes` 1, ask the user not to touch the machine for 70 s, screenshot at about 40 s idle, restore the file. If the user is active, leave it to Task 4.
- [ ] **Step 5: Check `qs log` is clean, then commit** `feat(quickshell): show system alerts in the island and on the lockscreen`

### Task 4: Record and hand to the user

**Files:**
- Modify: `docs/rice-progress.md` (new "Done" entry with verified / not verified, gotchas found)
- Modify: `modules/settings/SettingsWindow.qml` only if a keyword is now wrong (the Notifications section stays `ready: false`)

- [ ] **Step 1: Run** the offscreen test, `qs log`, `hyprctl configerrors`. Expected: all clean.
- [ ] **Step 2: Write the progress entry**, naming 6b-2 (Notifications page) as next.
- [ ] **Step 3: Ask the user to test:** plug and unplug; countdown before lock, then before screen off on the real lockscreen; moving the mouse cancels it; fullscreen window.
- [ ] **Step 4: Commit** `docs: record system alerts (6b-1)`
