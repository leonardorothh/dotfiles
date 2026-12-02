# Settings Bluetooth Section Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bluetooth settings page (adapter, paired devices, scan, pair, connect, remove, battery) with the shell's own BlueZ pairing agent, answered from the settings window or the island.

**Architecture:** `scripts/bt-agent.py` implements `org.bluez.Agent1` over Gio and speaks JSON lines with the `BluetoothAgent` service; `BluetoothStatus` gains device lists and actions over `Quickshell.Bluetooth`; `BluetoothPage` renders them; a shared `PairingView` renders `BluetoothAgent.request` either as a dialog in the settings window or as the island's `bluetooth` mode.

**Tech Stack:** Quickshell 0.3.2 QML (`Quickshell.Bluetooth`, `Quickshell.Io`, `Quickshell.Hyprland`), Python 3 + `python-gobject` (Gio D-Bus), BlueZ 5.88. Paths below are relative to `quickshell/.config/quickshell/` unless they start with `docs/`.

**Spec:** `docs/superpowers/specs/2026-12-02-settings-bluetooth-design.md`

## Global Constraints
- Code, comments, commits in English; no hex literals, colors from `Colors`, sizes from `Appearance`. No new dependency beyond `python-gobject`. No root.
- No test framework: verify with IPC (`qs ipc call ...`), `bluetoothctl`, `busctl`, `qs log`, screenshots (`grim`). Commit only when the user asks.
- Agent capability `KeyboardDisplay`, object path `/rice/bt_agent`. Timeouts: 30 s confirm/authorize, 60 s PIN/passkey entry. One request at a time; a second is rejected.
- `pairable` and `discoverable` (and `discovering`) on only while the Bluetooth page is visible and the adapter is on.
- Never `forget()` the user's headset `41:42:A1:90:6B:E9` during tests; disconnect/connect only.

## Review Focus
- bluetoothd restart (`systemctl restart bluetooth` by the user) or agent crash: agent re-registers / restarts, an open request is dropped, nothing hangs.
- Device disappears mid-pairing (BlueZ `Cancel`): the prompt closes and the page shows an error, not a stuck dialog.
- Settings window closed or page left while scanning: `bluetoothctl show` must report `Discovering: no`, `Discoverable: no`, `Pairable: no`.
- Pairing request while locked or while an auth prompt is open: rejected at once / queued behind auth respectively.
- Adapter off (or no adapter): page renders paired devices dimmed, no scan, no errors in the log.

---

### Task 1: Pairing agent script
**Files:** Create `scripts/bt-agent.py` (executable).
**Interfaces (produces):** stdout JSON lines `{"id": int, "type": "confirm"|"pin"|"passkey"|"displayPasskey"|"displayPin"|"authorize"|"authorizeService"|"cancel"|"release", "device": "/org/bluez/hci0/dev_XX_..", "passkey"?: int, "entered"?: int, "pin"?: str, "uuid"?: str}`; stdin JSON lines `{"id": int, "accept": bool, "value"?: str}`. `cancel`/`release` carry no `device` requirement and expect no answer; `displayPasskey`/`displayPin` return at once. stderr for diagnostics only.
- [ ] Implement with `Gio.bus_get_sync(SYSTEM)`, `register_object` from Agent1 introspection XML, `RegisterAgent(path, "KeyboardDisplay")` + `RequestDefaultAgent`, hold `Gio.DBusMethodInvocation` per id until answered (reject -> `org.bluez.Error.Rejected`, unknown id ignored), stdin read with `GLib.io_add_watch`, `Gio.bus_watch_name("org.bluez")` re-registers on appear. Exit cleanly on stdin EOF (unregister first).
- [ ] Security: reject (`org.bluez.Error.Rejected`, nothing on stdout) any call whose sender is not the current unique-name owner of `org.bluez`. Exception for tests only: env `RICE_BT_AGENT_TEST=1` accepts any sender. The shell never sets it.
- [ ] Verify registration: start it with stdin from a FIFO; stderr says registered as default agent; `journalctl -u bluetooth -n 5` has no agent error; `bluetoothctl default-agent` in another terminal fails or replaces ours (note which in the progress doc).
- [ ] Verify protocol: with `RICE_BT_AGENT_TEST=1`, `busctl --system call <unique name from stderr> /rice/bt_agent org.bluez.Agent1 RequestConfirmation ou /org/bluez/hci0/dev_41_42_A1_90_6B_E9 123456` -> a `confirm` line with passkey 123456; writing `{"id":1,"accept":false}` makes busctl print `org.bluez.Error.Rejected`; `accept:true` returns empty; `RequestPinCode` + `{"accept":true,"value":"0000"}` returns `s "0000"`. Without the env var the same call is rejected and prints nothing. If the system bus policy blocks the busctl call, note it and rely on Task 5's real pairing.

### Task 2: BluetoothAgent service
**Files:** Create `services/BluetoothAgent.qml`; modify `shell.qml` only if singletons need instantiation there (follow how `PowerButtons` is started).
**Interfaces (consumes):** Task 1 protocol. **Produces:** `BluetoothAgent.request: var` (null or `{id, type, device: BluetoothDevice|null, devicePath, passkey, pin, uuid, deadline}`), `accept(value: string)`, `reject()`, `running: bool`, `lastError: string`, `expectPairing(devicePath: string)` / `pairingDone(devicePath)` (called by `BluetoothStatus` around its own `pair()` so the agent knows the shell started it); IPC target `btagent`: `info(): string`, `accept(value: string)`, `reject()`.
- [ ] Implement: `Process` `["python3", Quickshell.shellDir + "/scripts/bt-agent.py"]` (env `RICE_BT_AGENT_TEST=1` only while testing, from a temporary property, removed before commit) with `stdinEnabled`, `SplitParser` on stdout; restart on exit with back-off 1 s, 5 s, 30 s (log a warning each time). Rules on each request, in order: `Session.locked` -> reject; another request open -> reject; `confirm|pin|passkey` with `Bluetooth.defaultAdapter.pairable === false` and path not in `expectPairing` set -> reject; `authorizeService`/`authorize` for a `trusted` device -> accept. Otherwise set `request` with deadline (30 s or 60 s for pin/passkey), Timer rejects at deadline. `cancel` from the agent clears `request` and sets `lastError` "Pairing canceled by <device>".
- [ ] Verify with Task 1's busctl call: `qs ipc call btagent info` shows the confirm request; `qs ipc call btagent reject` -> busctl gets Rejected; with `adapter.pairable` false and no `expectPairing` the request is rejected immediately; with `Session` locked (simulate by temporarily calling through the lock preview path, or skip and note unverified) rejected; `pkill -f bt-agent.py` -> restarts within ~1 s, `qs log` warns once.

### Task 3: BluetoothStatus extension
**Files:** Modify `services/BluetoothStatus.qml`.
**Interfaces (produces):** `paired: list<BluetoothDevice>` (connected first, then name), `others: list<BluetoothDevice>` (unpaired, named devices first, then by name, unnamed last), `discover(on: bool)` (sets `discovering`, `discoverable`, `pairable` together; no-op when the adapter is off), `setAdapterName(name: string)`, `connectDevice(d)`, `disconnectDevice(d)`, `pair(d)` (calls `BluetoothAgent.expectPairing`, then `d.pair()`; on `paired` becoming true sets `trusted = true` and calls `pairingDone`; on pairing ending without `paired` sets `lastError`), `forget(d)`, `rename(d, name)`, `setTrusted(d, on)`, `setBlocked(d, on)`, `lastError: string`, `lastErrorDevice: string` (address); helper `deviceStatus(d): string` -> "Connected", "Connecting...", "Disconnecting...", "Pairing...", "Blocked", "Not connected"; `deviceIcon(d): string` (Nerd Font glyph from BlueZ `icon`, builder's table). IPC target `bluetooth`: `info(): string` (adapter name/enabled/discovering/discoverable/pairable + devices address/name/paired/connected/trusted/blocked/battery), `scan(on: string)` ("on"/"off").
- [ ] Implement; existing `icon`, `status`, `toggle()` stay unchanged (control center tile).
- [ ] Verify: `qs ipc call bluetooth info` matches `bluetoothctl show` and `bluetoothctl info 41:42:A1:90:6B:E9` (incl. battery if reported); `scan on` -> `bluetoothctl show` says Discovering/Discoverable/Pairable yes, `scan off` -> all no; `disconnectDevice` then `connectDevice` on the headset through a temporary IPC function (removed after) -> `bluetoothctl info` follows.

### Task 4: PairingView, settings dialog and island mode
**Files:** Create `modules/settings/PairingView.qml`; modify `modules/settings/SettingsWindow.qml` (overlay dialog), `modules/bar/Island.qml` (mode `bluetooth`, lines 25 and 87 logic + a Loader like the `auth` one at ~285).
**Interfaces (consumes):** `BluetoothAgent.request/accept/reject`, `BluetoothStatus.deviceIcon`. **Produces:** `PairingView { shown: bool }` (focuses its field when shown and the type needs input; Enter accepts, Esc rejects).
- [ ] PairingView copy per type, exact: confirm "Confirm that %1 shows this code" + big passkey (6 digits, zero-padded) + Cancel / Pair; pin "Enter the PIN for %1" + field + Cancel / Pair; passkey "Enter the passkey for %1" + digits-only field (0..999999) + Cancel / Pair; displayPasskey/displayPin "Type %2 on %1, then press Enter" + Cancel; authorize/authorizeService "Allow %1 to use %2?" + Deny / Allow (service name from a small UUID table, else the UUID). A thin progress line counts down to the deadline (`ProgressLine`).
- [ ] Routing: `settingsHasFocus = ShellState.settingsOpen && Hyprland.activeToplevel?.title === "Rice Settings"`. Settings dialog visible when `BluetoothAgent.request && settingsHasFocus`; island mode `Auth.active ? "auth" : (BluetoothAgent.request && !settingsHasFocus ? "bluetooth" : <current logic>)`. Focus moving away from the settings window while a request is open moves the prompt to the island.
- [ ] Verify with the Task 1 busctl call (adapter pairable via `qs ipc call bluetooth scan on`): settings closed -> island shows the confirm prompt (screenshot), `btagent reject` closes it; settings focused -> dialog in the window (screenshot); an auth prompt open (`pkexec true`, end with `pkill -KILL`, never cancel - see faillock gotcha) keeps the bluetooth prompt waiting until auth closes; timeout rejects after 30 s; `qs log` clean.

### Task 5: BluetoothPage and registration
**Files:** Create `modules/settings/BluetoothPage.qml`; modify `modules/settings/SettingsWindow.qml` (`bluetooth` ready: true, keywords add "Rename device", "Trusted device", "Visible", "PIN", page in the loader map).
**Interfaces (consumes):** Task 3 API.
- [ ] Cards: Adapter (Toggle bound to `BluetoothStatus.enabled`/`toggle()`; computer name row with inline edit -> `setAdapterName`; note "Visible to other devices while this page is open"), My devices (row per `paired`: icon, name, `deviceStatus` + " · NN%" when `batteryAvailable`, Connect/Disconnect PillButton disabled when blocked, a menu button with Rename (inline field), Trusted (check), Blocked / Unblock, Remove -> inline "Remove %1? Remove / Cancel"), Other devices (header with a spinning indicator while `discovering`; rows with Pair; hidden when the adapter is off). `lastError` shown under the affected row in `Colors.red`. Paired list dimmed when the adapter is off.
- [ ] Discovery lifecycle: `BluetoothStatus.discover(true)` when the page becomes visible with the adapter on (and when the adapter turns on while visible); `discover(false)` on hide, on `Component.onDestruction` and when `ShellState.settingsOpen` goes false.
- [ ] Verify: screenshots dark and light with the headset listed (battery if reported); open page -> `bluetoothctl show` Discovering/Discoverable/Pairable yes; switch section and close window -> all no; adapter toggle off/on via the service reflects on the page; with the user: pair their phone from the page (confirm dialog), then from the phone side with the page open; keyboard pairing if they have one in pairing mode. `qs log` clean.

### Task 6: Docs
**Files:** Modify `docs/rice-progress.md`, `design/references/settings/brief.md` (phase 3 split into 3a Bluetooth / 3b Network).
- [ ] Progress entry with verified / not verified lists and any gotchas found; Next = Settings phase 3b: Network.
