# Settings phase 6b-1: system alerts (charger, battery, idle warnings)

## Intent
The shell stays silent when the charger is plugged in, when the battery runs
low and just before the screen goes away from inactivity. The user wants to be
told about all three. This is the first half of phase 6b; the Notifications
settings page is 6b-2.

## Goals
- Charger connected and disconnected: short event with percentage and time.
- Battery low (20 %) and critical (5 %) while discharging.
- Countdown 30 s before the automatic lock and 30 s before the screen goes off.
- Everything is also visible on the lockscreen.

## Non-goals
- The Notifications settings page, DND schedule, history persistence, per-app
  rules, game mode (all 6b-2).
- Warning before automatic suspend.
- Sounds.
- Any action at the critical level (UPower's `CriticalPowerAction` stays).

## Anti-goals
- Alerts that read as a generic "Notification received".
- History filled with plug and countdown events.
- Polling: UPower signals and `IdleMonitor` only (plus the countdown timer
  while a countdown is on screen).

## Constraints
- Defaults on this machine: lock at 5 min, screen off at 15 min, so the
  screen-off countdown normally happens on the lockscreen.
- The bar layer is `WlrLayer.Top`; fullscreen windows cover it.
- The lock surface hides the island; the lockscreen draws its own pill
  (`LockOsd`).
- Colors from `Colors`, sizes and motion from `Appearance`; 1366x768.

## Approaches
- **A (picked by the user): a system event in the island.** A new service
  watches UPower and idle time; the island gets an `alert` state with icon and
  text; the lockscreen reuses the view. Cost: one more island state.
- B: everything through `notify-send`. Less code, but plug events fill the
  history, a live countdown fits badly and the lockscreen still needs its own
  handling.
- An external UPower daemon was rejected: the shell already reads UPower.

## What it looks like
```
( 󰂄  Charging · 62% · full in 48m )
( 󰚥  Unplugged · 62% · 3h 10m left )
( 󰂃  Low battery · 18% )                     warning color
( 󰂃  Battery critical · 5% )                 red
( 󰌾  Locking in 30s   ▓▓▓▓░░ )
( 󰍹  Screen turns off in 30s   ▓▓▓░░░ )
```

## Behavior
Approved by the user:
- Charger: alert on connect and on disconnect.
- Battery: 20 % and 5 %, shown even with Do Not Disturb.
- Countdowns: 30 s before locking and 30 s before the screen goes off.
- Low and critical battery also go into the notification history; charger and
  countdowns do not.

Builder's calls (change on review):
- Charger and countdown alerts ignore Do Not Disturb, like the volume OSD.
- Each battery level fires once per discharge; it re-arms when the charger is
  connected or the level climbs back above the threshold. Starting the shell
  already below a level fires it once (the lowest crossed level only).
- Plug events are ignored during startup (settle time) and debounced about 1 s
  so a loose connector does not flood the island.
- Durations: charger 3 s, low 6 s, critical 10 s. A countdown lasts until
  input arrives or the action happens.
- Any input dismisses a countdown (the idle monitor stops being idle).
- No lock countdown when already locked or lock timeout is 0; no screen
  countdown when its timeout is 0. With equal timeouts only the lock countdown
  shows. Idle inhibitors suppress countdowns as they suppress the actions. A
  timeout change in settings applies at once.
- Priority in the island: auth and Bluetooth prompts above everything (a
  battery alert then only reaches the history). A countdown or critical
  battery alert closes the control center or launcher; charger and low alerts
  do not interrupt them. While a countdown runs, other temporary events do not
  replace it.
- The bar layer moves to `Overlay` while an alert is on screen, so fullscreen
  windows do not hide it.
- Clicking an alert dismisses it.

## Parts
- `services/Alerts.qml` (singleton, started from `shell.qml`): owns the current
  alert `{kind, icon, text, urgency, duration, deadline}`, the battery level
  logic, plug detection (`Power.onBattery`) and the two warning `IdleMonitor`s
  (timeout = action minutes * 60 - lead seconds). Text for charger alerts binds
  live, because UPower reports time to full a few seconds late.
- Level logic in a pure `.pragma library` JS file with an offscreen test, like
  `SystemParse.js`.
- `modules/bar/AlertView.qml`: icon, text, `ProgressLine` for countdowns.
- `Island.qml`: new `alert` mode with the priority rules above.
- `modules/lock/LockOsd.qml`: also shows the current alert at the same place.
- History entry: `notify-send -a Battery` (urgency normal at 20 %, critical at
  5 %) with a hint marking it as already announced; `Notifs` tracks it but
  emits no popup for it, so nothing shows twice.
- Settings: new `notifications` domain in `Settings.qml` with `chargerAlerts`,
  `batteryLow` (20), `batteryCritical` (5), `idleWarningSeconds` (30, 0 = off).
  No UI until 6b-2.
- IPC `alerts info | test <plug|unplug|low|critical|lock|screen> | dismiss`;
  tests only show the alert, they never lock or turn the screen off.

## Verification
- Offscreen test of the level logic.
- Every `alerts test` kind by screenshot, `qs log` clean.
- Real idle countdown with short timeouts, then restore the user's values.
- User test: plug and unplug the charger, countdown on the real lockscreen,
  fullscreen window.

## Left to the builder
Glyph choice, exact widths, warning color (theme semantic yellow), file layout
inside the service.
