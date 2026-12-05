# Settings phase 6b-2: Notifications page

## Intent
The Settings window lists Notifications as "soon". The user wants to control
how notifications are announced: switch popups off, silence them on a
schedule, decide per app, keep them out of games, choose what happens over
fullscreen windows, and edit the system alerts added in 6b-1.

## Goals
- A Notifications page: popups on/off, Do Not Disturb with a schedule, per-app
  rules and priority, games, fullscreen, notification animations, system alert
  controls.
- Every choice persists in the `notifications` domain of the settings store.

## Non-goals
- Persisting the notification history (explicitly dropped by the user).
- Sounds, per-site rules inside a browser, detecting every non-Steam game,
  suppressing windows an app draws itself.

## Anti-goals
- A popup that gets through while the user asked for silence, other than the
  exceptions listed under Behavior.
- Blocking or delaying system alerts (charger, battery, idle countdowns) with
  the notification switches: they have their own controls.
- Policy conditions scattered across the island and the page.

## Constraints
- `services/Notifs.qml` is the notification daemon; history is memory only.
- The bar layer is `WlrLayer.Top`, so today popups are not visible over a
  fullscreen window. A layer change does not work there; a separate window
  mapped on `Overlay` does (see `modules/bar/AlertOverlay.qml`).
- Do Not Disturb is session state today (`ShellState.dnd`).
- Colors from `Colors`, sizes and motion from `Appearance`; 1366x768.

## Approaches
- **A (picked): native in the shell.** Policy in a pure JS file with an
  offscreen test, consulted by `Notifs`; values in the settings store; a new
  page.
- B: replace the daemon with mako or swaync. They have modes and app rules,
  but the island popup, the grouped history and the alerts would be lost.
- C: conditions inline in the island and `Notifs`. Less code, no way to test
  the precedence.

## Page
```
Notifications
  General        Show notification popups        [on]
                 Notification animations         [on]
  Do Not Disturb Do Not Disturb                  [off]
                 Schedule                        [off]
                 From [22:00]  To [07:00]
                 Days  S M T W T F S
  Games &        Hide popups during games        [on]
  fullscreen     Other games (window class)      [______] [Add]
                   hint: With the game open, run
                   hyprctl clients -j | grep '"class"'
                 Show popups over fullscreen     [off]
  Apps           (icon) Discord   [Allow v]  Priority [ ]
                 (icon) Spotify   [History only v]  Priority [ ]
  System alerts  Charger plugged / unplugged     [on]
                 Low battery at                  [20 %]
                 Critical battery at             [5 %]
                 Warn before lock / screen off   [30 s]
```

## Behavior
Requested by the user: the feature list above, no history persistence, games
limited to Steam plus window classes added by hand (with the command hint),
and a fullscreen on/off switch.

Proposed and accepted with the approach:
- Popups off: nothing pops up, critical included. History still collects.
- Do Not Disturb, games and fullscreen hide the popup only; the notification
  stays in the history. Critical notifications and priority apps get through
  all three.
- App rules: **Allow** (default), **History only** (no popup, ever) and
  **Block** (dropped, not kept, even if critical). History only wins over
  priority and critical.
- Schedule: one start and end time plus weekdays; it may cross midnight, and
  the weekday is the one it starts on. Toggling DND by hand (page, control
  center, shortcut, IPC) holds until the next scheduled start or end. Without a
  schedule it stays as set. Both survive a shell restart.
- A game counts while its window is focused: class `steam_app_<number>`, or
  one of the added classes (exact match, case ignored).
- Fullscreen off (default) keeps today's behavior. On shows the popup in an
  overlay window on that screen. "Hide popups during games" wins over it.
- Charger, battery and countdown alerts ignore all of the above.

Builder's calls (change on review):
- Apps are listed once they have sent a notification (by `appName`); each row
  can be removed, which returns the app to the defaults.
- Notification animations off: the island changes to and from the popup with
  no motion. The global animation switch in Appearance still applies.
- A popup shown only because of priority looks like any other popup.
- Notifications flagged `x-rice-announced` keep going to history only; the
  `x-rice-show-summary` hint (popup shows its title) is unchanged.

## Parts
- `services/NotifPolicy.js` (`.pragma library`): `decide(notification facts,
  settings, state)` returning `popup | history | drop`; schedule evaluation
  and next boundary; game class match. Test `tests/qml/notif_policy_test.qml`.
- `Settings.qml`, `notifications` domain, new keys: `enabled`, `animations`,
  `hideInGames`, `gameClasses`, `showOverFullscreen`, `dnd`, `dndUntil`,
  `schedule` (`enabled`, `start`, `end`, `days`), `apps` (name to `mode`,
  `priority`).
- `ShellState.dnd` stops being its own state: the effective value comes from
  `Notifs` (manual value, override and schedule). `ShortcutEditor`, the
  control center and `notifs dnd` keep working.
- `Notifs.qml`: asks the policy, records new apps, wakes at the next schedule
  boundary with a timer (also re-evaluated on clock jumps after suspend).
- Popup over fullscreen: an overlay window like `AlertOverlay`.
- `modules/settings/NotificationsPage.qml`; `SettingsWindow.qml` marks the
  section ready and drops the "Notification history" keyword.
- IPC `notifs info` prints the effective state for testing.

## Verification
- Offscreen test of the policy: precedence, schedule across midnight, weekday
  rule, manual override, class match.
- `notify-send` runs for each app mode, DND, fullscreen on and off; page
  screenshots; `qs log` clean.
- User test: a real Steam game, and a manually added class.

## Left to the builder
Control layout and widths, time input widget, file layout inside the page.

## Follow-up: track change popup
Requested after the first build: the island's new-track popup is not a
notification, so none of the above reached it. "Popup when the track changes"
(General, `trackPopups`, default on) switches it off, and Do Not Disturb and
"Hide popups during games" hide it too.
