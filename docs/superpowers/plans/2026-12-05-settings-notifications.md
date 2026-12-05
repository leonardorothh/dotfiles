# Settings Notifications Page (6b-2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Settings > Notifications page that controls popups, scheduled Do Not Disturb, per-app rules, games, fullscreen, notification animation and the system alerts.

**Architecture:** All decisions live in a pure library, `services/NotifPolicy.js`. `services/Notifs.qml` feeds it facts and owns the effective DND. Values persist in the `notifications` settings domain.

**Tech Stack:** Quickshell 0.3.2 (QML), `.pragma library` JavaScript, offscreen `qml6` tests.

**Spec:** `docs/superpowers/specs/2026-12-05-settings-notifications-design.md`

All paths below are relative to `quickshell/.config/quickshell/` unless they start with `tests/` or `docs/` (repo root).

## Global Constraints

- Code, comments, UI strings and commit messages in English.
- Colors from `Colors`, sizes and motion from `Appearance`; the screen is 1366x768.
- No notification history persistence, no sounds.
- Charger, battery and countdown alerts ignore every new switch.
- Notifications with the hint `x-rice-announced` go to history only; they skip all rules and are not listed as an app.
- The `x-rice-show-summary` behavior in `NotificationEventView.qml` stays.
- Commit steps run only if the user authorized commits for this plan. Never stage the user's other modified files (fish, vscode, matugen outputs).
- `pkill -x qs; qs -d` restarts the shell; `qs log` must stay free of new QML warnings.

## Review Focus

1. A notification arriving before `Settings.loaded`: it is shown with default rules and must not overwrite the saved `apps` map.
2. Schedule with start equal to end, or no weekday selected: the schedule never activates (Task 1).
3. A hand-edited or partial `apps` entry (missing `mode` or `priority`, unknown mode): treated as Allow without priority (Task 1).
4. A malformed time typed in the page (`25:00`, `9`, empty): rejected, the saved value stays (Task 1).
5. Expired manual override after suspend or a restart: the schedule takes over again (Task 1).

---

### Task 1: Policy library

**Files:**
- Create: `services/NotifPolicy.js`
- Test: `tests/qml/notif_policy_test.qml`

**Interfaces (Produces):**
- `parseTime(text) -> int` minutes since midnight, `-1` if not `H:MM`/`HH:MM` in range.
- `inSchedule(sched, date) -> bool`, `sched = {enabled, start, end, days}`; `days` are JS weekdays (0 = Sunday). Start inclusive, end exclusive. When `end < start` the window crosses midnight and the weekday is the start day's.
- `nextBoundary(sched, date) -> number` epoch ms of the next start or end of an active day, `0` if none.
- `effectiveDnd(manual, until, sched, date) -> bool`: schedule disabled: `manual`; enabled: `manual` while `date.getTime() < until`, else `inSchedule`.
- `isGame(appId, classes) -> bool`: `^steam_app_\d+$`, or case-insensitive exact match with an entry (entries trimmed, empty ignored).
- `appRule(apps, name) -> {mode, priority}`; `mode` is `"allow" | "history" | "block"`.
- `decide(n, s, st) -> {action, overFullscreen}`; `n = {app, critical, announced}`, `s = {enabled, apps, hideInGames, showOverFullscreen}`, `st = {dnd, gaming}`; `action` is `"popup" | "history" | "drop"`.

Precedence in `decide`: announced gives `history`; rule `block` gives `drop`; `!enabled` or rule `history` gives `history`; critical or priority gives `popup` with `overFullscreen: true`; `dnd`, or `gaming && hideInGames`, gives `history`; else `popup` with `overFullscreen: s.showOverFullscreen`. Fullscreen itself is per screen and is applied in Task 3.

- [ ] **Step 1: Write the failing test** with the `check` helper copied from `tests/qml/alert_logic_test.qml`, ending with `Qt.exit(failures ? 1 : 0)`. 2026-12-07 is a Monday (day 1).

```js
const at = (d, h, m) => new Date(2026, 11, d, h, m);
const night = { enabled: true, start: "22:00", end: "07:00", days: [1] };
check("time ok", [P.parseTime("07:05"), P.parseTime("7:05")], [425, 425]);
check("time bad", ["25:00", "9", "", "12:60"].map(P.parseTime), [-1, -1, -1, -1]);
check("night start", P.inSchedule(night, at(7, 22, 0)), true);
check("night after midnight", P.inSchedule(night, at(8, 6, 59)), true);
check("night end", P.inSchedule(night, at(8, 7, 0)), false);
check("other day", P.inSchedule(night, at(8, 22, 0)), false);
check("monday morning belongs to sunday", P.inSchedule(night, at(7, 6, 0)), false);
check("equal times", P.inSchedule({ enabled: true, start: "08:00", end: "08:00", days: [1] }, at(7, 8, 0)), false);
check("no days", P.inSchedule({ enabled: true, start: "08:00", end: "09:00", days: [] }, at(7, 8, 30)), false);
check("boundary inside", P.nextBoundary(night, at(7, 23, 0)), at(8, 7, 0).getTime());
check("boundary outside", P.nextBoundary(night, at(8, 12, 0)), at(14, 22, 0).getTime());
check("boundary none", P.nextBoundary({ enabled: true, start: "08:00", end: "09:00", days: [] }, at(7, 0, 0)), 0);
check("override holds", P.effectiveDnd(false, at(8, 7, 0).getTime(), night, at(7, 23, 0)), false);
check("override expired", P.effectiveDnd(false, at(8, 7, 0).getTime(), night, at(14, 23, 0)), true);
check("no schedule", P.effectiveDnd(true, 0, { enabled: false }, at(7, 12, 0)), true);
check("steam", P.isGame("steam_app_570", []), true);
check("steam client", P.isGame("steam", []), false);
check("manual class", P.isGame("Minecraft", [" minecraft "]), true);
check("no window", P.isGame(undefined, [""]), false);
check("bad rule", P.appRule({ A: { mode: "x" } }, "A"), { mode: "allow", priority: false });

const s = { enabled: true, apps: { B: { mode: "block" }, H: { mode: "history", priority: true }, P: { priority: true } }, hideInGames: true, showOverFullscreen: false };
const quiet = { dnd: false, gaming: false };
const d = (n, st, o) => P.decide(Object.assign({ app: "A", critical: false, announced: false }, n), Object.assign({}, s, o), st);
check("plain", d({}, quiet), { action: "popup", overFullscreen: false });
check("fullscreen on", d({}, quiet, { showOverFullscreen: true }), { action: "popup", overFullscreen: true });
check("dnd", d({}, { dnd: true, gaming: false }).action, "history");
check("game", d({}, { dnd: false, gaming: true }).action, "history");
check("game allowed", d({}, { dnd: false, gaming: true }, { hideInGames: false }).action, "popup");
check("critical pierces", d({ critical: true }, { dnd: true, gaming: true }), { action: "popup", overFullscreen: true });
check("priority pierces", d({ app: "P" }, { dnd: true, gaming: true }), { action: "popup", overFullscreen: true });
check("history beats priority and critical", d({ app: "H", critical: true }, quiet).action, "history");
check("block beats critical", d({ app: "B", critical: true }, quiet).action, "drop");
check("off beats critical", d({ critical: true }, quiet, { enabled: false }).action, "history");
check("announced skips rules", d({ app: "B", announced: true }, quiet).action, "history");
```

- [ ] **Step 2:** Run `QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/notif_policy_test.qml`. Expected: fails, `NotifPolicy.js` missing.
- [ ] **Step 3:** Implement `services/NotifPolicy.js`. Build boundaries with the local `Date(y, m, d, h, min)` constructor, scanning from the previous day to 8 days ahead.
- [ ] **Step 4:** Run the test again. Expected: every line `PASS`, exit 0.
- [ ] **Step 5:** Commit `feat(quickshell): add notification policy`.

### Task 2: Settings keys, daemon and DND

**Files:**
- Modify: `services/Settings.qml` (`notificationsFile` adapter), `services/Notifs.qml`, `services/ShellState.qml` (remove `dnd`), `modules/bar/GeneralTab.qml`, `modules/bar/NotificationList.qml`

**Interfaces:**
- Consumes: Task 1.
- Produces, in `Settings.notifications`: `enabled: true`, `animations: true`, `hideInGames: true`, `gameClasses: var []`, `showOverFullscreen: false`, `dnd: false`, `dndUntil: real 0`, `scheduleEnabled: false`, `scheduleStart: "22:00"`, `scheduleEnd: "07:00"`, `scheduleDays: var [0..6]`, `apps: var {}` (name to `{mode, priority, icon}`).
- Produces, in `Notifs`: `readonly property bool dnd`, `readonly property bool gaming`, `readonly property var schedule`, `setDnd(bool)`, `toggleDnd()`, `setSchedule(key, value)` with key `enabled|start|end|days`, `setApp(name, key, value)`, `removeApp(name)`, `signal popup(Notification notification, bool overFullscreen)`.

- [ ] **Step 1:** Add the adapter properties. Assign whole new objects and arrays to `var` keys so the file is written.
- [ ] **Step 2:** In `Notifs`: `dnd` binds to `effectiveDnd(..., Time.now)` (the minute clock covers boundaries and resume). `setDnd` stores `dnd` and `dndUntil = scheduleEnabled ? nextBoundary(schedule, new Date()) : 0`. `setSchedule` sets `dndUntil = 0`; changing `enabled` also sets `dnd = false`.
- [ ] **Step 3:** `gaming` is `isGame(ToplevelManager.activeToplevel?.appId, Settings.notifications.gameClasses)`.
- [ ] **Step 4:** `onNotification`: build the facts, call `decide`; `drop` leaves the notification untracked and records no arrival; otherwise track it and emit `popup` only for `popup`. Record an unseen app (`appName || "Unknown"`, with `appIcon`) as `{mode: "allow", priority: false}` only when `Settings.loaded` and not announced; a dropped app stays listed.
- [ ] **Step 5:** IPC `notifs`: keep `clear` and `dnd` (now `toggleDnd`); add `info(): string`, JSON with `enabled`, `dnd`, `dndUntil`, `scheduleEnabled`, `gaming`, `activeClass`, `apps`.
- [ ] **Step 6:** Replace every `ShellState.dnd` with `Notifs.dnd` / `Notifs.toggleDnd()`. `grep -rn "ShellState.dnd" .` returns nothing.
- [ ] **Step 7:** Restart the shell. `notify-send -a PlanTest hi` pops up and `qs ipc call notifs info` lists `PlanTest`. After `qs ipc call notifs dnd` it does not pop up, and DND is still on after another restart. Toggle it back and remove `PlanTest` from `~/.config/rice/settings/notifications.json`. `qs log` clean.
- [ ] **Step 8:** Commit `feat(quickshell): apply notification rules and persist do not disturb`.

### Task 3: Popup over fullscreen and notification animation

**Files:**
- Create: `modules/bar/NotificationOverlay.qml`
- Modify: `modules/bar/Island.qml`, `modules/bar/Bar.qml`

**Interfaces:**
- Consumes: `Notifs.popup(n, overFullscreen)`, `Settings.notifications.animations`.
- Produces on `Island`: `property var notification`, `readonly property bool notificationOverFullscreen` (true only while `mode === "notification"` and the last popup asked for it).

- [ ] **Step 1:** `NotificationOverlay.qml` follows `AlertOverlay.qml` (same `target`/`active` contract, namespace `rice-bar`, layer `Overlay`, visible only when that monitor's active workspace `hasFullscreen`) with a `NotificationEventView` inside. A click hides it until the next popup. Instantiate it in `Bar.qml` next to `AlertOverlay`.
- [ ] **Step 2:** In `Island.qml` route every `mode` assignment through `setMode(m)`, which first sets `instant = !Settings.notifications.animations && (m === "notification" || mode === "notification")`. The shape's width, height and radius behaviors and the view's opacity behavior are disabled while `instant`.
- [ ] **Step 3:** Verify with a fullscreen window: `notify-send hi` shows nothing with `showOverFullscreen` false and shows the pill with it true; `notify-send -u critical hi` shows in both. Screenshot each with `grim`. Repeat once without fullscreen with `animations` false. Restore the settings; `qs log` clean.
- [ ] **Step 4:** Commit `feat(quickshell): show notification popups over fullscreen on request`.

### Task 4: Notifications page

**Files:**
- Create: `modules/settings/NotificationsPage.qml`
- Modify: `modules/settings/SettingsWindow.qml`

**Interfaces:** Consumes Task 2 members and `Policy.parseTime`.

- [ ] **Step 1:** Build the page with `SettingsCard`/`SettingRow`, following `PowerPage.qml`. Cards and rows, in order:
  - "General": "Show notification popups", "Notification animations".
  - "Do Not Disturb": "Do Not Disturb", "Schedule"; below it, when on, "From" and "To" (`TextField`, applied on Enter or focus loss, `valid` from `parseTime`, saved only when valid) and "Days" (seven toggle chips S M T W T F S).
  - "Games and fullscreen": "Hide popups during games" (description "Steam games and the window classes below"); "Other games" with a field and "Add" button, one removable row per class, and the hint `With the game open, run: hyprctl clients -j | grep '"class"'`, selectable so it can be copied; "Show popups over fullscreen windows".
  - "Apps": one row per `apps` key, sorted: icon (`AppIcon`), name, `Dropdown` "Allow" / "History only" / "Block", priority `Toggle` labelled "Priority", remove `IconButton`. Empty state "Apps appear here after their first notification".
  - "System alerts": "Charger plugged or unplugged" (toggle), "Low battery at" (Off, 10, 15, 20, 25, 30 %), "Critical battery at" (Off, 3, 5, 8, 10 %), "Warn before lock and screen off" (Off, 15, 30, 60 s). Hide the battery rows when `!Power.hasBattery`.
- [ ] **Step 2:** In `SettingsWindow.qml`: section `ready: true`, remove the "Notification history" keyword, add "Notification popups", "Games", "Fullscreen notifications", "Low battery alert"; add the page component to the loader map as `notifications`.
- [ ] **Step 3:** Restart, open the section, screenshot top and bottom, and check that nothing clips at 1366x768 and `qs log` is clean. Check by editing the settings file that each control reflects an outside change.
- [ ] **Step 4:** Commit `feat(quickshell): add the notifications settings page`.

### Task 5: Verification and notes

**Files:** Modify: `docs/rice-progress.md`

- [ ] **Step 1:** Run every file in `tests/qml/`. All pass.
- [ ] **Step 2:** With `notify-send -a PlanTest`, check each app mode through the settings file and `qs ipc call notifs info`; check a schedule that contains the current minute, then restore the user's settings file.
- [ ] **Step 3:** Update `docs/rice-progress.md`: 6b-2 under Done, remove it from Next, list as user tests a real Steam game, a hand-added class and clicking through the page.
- [ ] **Step 4:** Commit `docs: record the notifications page (6b-2)`.
