# Settings: Bluetooth section (phase 3a)

## Intent
The user wants to manage Bluetooth from the settings window: turn the adapter on and off, find devices, pair, connect, disconnect, remove them and see their battery. Phones and keyboards must pair too, not only headsets, so the shell needs its own pairing agent. Part of the settings center brief (`design/references/settings/brief.md`, phase 3).

## Goals
- Adapter card: power toggle, computer name (rename), visibility note ("visible while this page is open").
- My devices: every paired device with icon, name, status (Connected / Not connected / Connecting...), battery when BlueZ reports it, Connect / Disconnect button, and a menu with Rename, Trusted (auto-reconnect), Blocked, Remove (asks for confirmation).
- Other devices: unpaired devices found by the scan, with a Pair button; a "searching" indicator.
- Pairing works for every BlueZ method: Just Works, confirm passkey, enter PIN, enter passkey, display passkey/PIN, authorize service.
- Pairing requests that arrive while the settings window is closed (a phone initiating) are still answered.

## Non-goals
- Changing the control center Bluetooth tile.
- File transfer (OBEX).
- Audio profile choice (A2DP / HFP): belongs to the Sound page.
- Several adapters: only `Bluetooth.defaultAdapter`.

## Anti-goals
- A pairing that fails silently. Every failure (rejected, timed out, wrong PIN, device gone) shows a message.
- Leaving the adapter discovering or discoverable after the page closes.

## Constraints
- Quickshell 0.3.2 `Quickshell.Bluetooth` covers adapter and device state and actions (`enabled`, `discovering`, `discoverable`, `pairable`, `name` writable; device `connect()`, `disconnect()`, `pair()`, `cancelPair()`, `forget()`, writable `name`, `trusted`, `blocked`; `battery`, `batteryAvailable`, `state`, `pairing`, `icon`). It has no pairing agent and cannot export D-Bus objects.
- No agent runs on the system today (no blueman, no bluetoothctl agent). Without one only Just Works pairing succeeds.
- `python-gobject` is installed; no other new dependency allowed without asking the user.
- Screen 1366x768; the settings window is 900x600.

## Approaches
1. **`bluetoothctl` as the agent.** A `Process` runs `bluetoothctl` interactively with `agent KeyboardDisplay` / `default-agent`, parses its terminal prompts and answers on stdin. No new file, but it depends on human-readable output with ANSI codes that changes between bluez versions and fails silently when it does.
2. **Small Python D-Bus agent (chosen by the user).** `scripts/bt-agent.py` implements `org.bluez.Agent1` with `python-gobject` (Gio), registers itself as the default agent, and talks to the shell in JSON lines (requests on stdout, answers on stdin). Stable official API, every method covered, errors visible in the log.
3. QML or C++ plugin agent: rejected, Quickshell cannot export D-Bus objects and a C++ plugin is out of proportion.

## Design

### Agent (`scripts/bt-agent.py`)
- Registers object `/rice/bt_agent` with capability `KeyboardDisplay` through `org.bluez.AgentManager1.RegisterAgent` + `RequestDefaultAgent`. Re-registers when `org.bluez` reappears on the bus (bluetoothd restart).
- Each Agent1 method call becomes one stdout line: `{"id": <n>, "type": "confirm|pin|passkey|displayPasskey|displayPin|authorize|authorizeService|cancel|release", "device": "<object path>", "passkey": <int>?, "entered": <int>?, "pin": "<str>"?, "uuid": "<str>"?}`. The D-Bus reply is held (async) until the shell answers on stdin with `{"id": <n>, "accept": true|false, "value": "<pin or passkey>"?}`; reject -> `org.bluez.Error.Rejected`, cancel -> `org.bluez.Error.Canceled`.
- `displayPasskey` / `displayPin` need no answer (return at once); `cancel` tells the shell to drop the open request.
- Writes nothing else on stdout (diagnostics on stderr).

### Service `services/BluetoothAgent.qml`
- Owns the agent `Process` for the shell's lifetime; restarts it if it exits (with a back-off), warns in the log.
- `request` (the open request or null: id, type, device object resolved to a `BluetoothDevice` by dbus path, passkey/pin/uuid), `accept(value)`, `reject()`.
- `authorizeService` for a trusted device is accepted without asking.
- An unanswered request is rejected after its timeout (see Pairing prompt).
- IPC target `btagent`: `info` (current request as JSON), `accept <value>`, `reject` - for testing without clicks.

### Service `services/BluetoothStatus.qml` (extended)
- `paired` and `others` lists (sorted: connected first, then by name), `discover(on)` sets `adapter.discovering` and `adapter.discoverable`, `setName(name)`, per-device helpers: `connectDevice`, `disconnectDevice`, `pair` (sets `trusted` after a successful pairing), `forget`, `rename`, `setTrusted`, `setBlocked`.
- `lastError` (text + device) for failed connect/pair, cleared on the next action.
- IPC `bluetooth info` (adapter + devices as JSON), `bluetooth scan on|off`.

### Page `modules/settings/BluetoothPage.qml`
- Cards as in the sketch below; uses `SettingsCard`, `SettingRow`, `Toggle`, `PillButton`, `Dropdown`-style menu.
- Discovery, discoverable and pairable are on while the page is visible and the adapter is on; all three are switched off when the page hides or the window closes.
- When the adapter is off: My devices still lists paired devices (dimmed), Other devices is hidden.
- Remove asks for confirmation inline ("Remove <name>? Remove / Cancel").
- Section `bluetooth` registered `ready: true`, keywords extended (Rename, Trusted, Visible, PIN).

```
Bluetooth                                    [ on ]
Computer name        archlinux               [edit]
Visible to other devices while this page is open
MY DEVICES
 headset  thinkplus-GM2 pro  Connected · 80%  [Disconnect] [...]
OTHER DEVICES                                  searching...
 phone    Galaxy S23                          [Pair]
```

### Pairing prompt
- Content per type: "Confirm that <device> shows 123456" with Pair / Cancel; a PIN or passkey field with Pair / Cancel; "Type 482913 on <device>, then Enter" with Cancel only; "Allow <device> to use <service>?" with Allow / Deny. Device name and icon on top.
- Where (ruling): a dialog inside the settings window when "Rice Settings" is the focused window (Hyprland active window); otherwise the island in a new `bluetooth` mode, like the existing `auth` mode (`modules/auth/AuthView.qml`), so it takes the keyboard and closes when answered. `BluetoothAgent.request` is the single source of truth; each surface only renders it. (Builder's call on sharing one view component between both places.)
- Island priority (ruling): `auth` wins over `bluetooth`; while an auth prompt is open the pairing request waits and shows after it. `bluetooth` takes over any other mode (pill, OSD, media, notification, expanded, launcher), like `auth` does. `Island.qml` line 25 / 87 logic is extended: `Auth.active ? "auth" : BluetoothAgent.request ? "bluetooth" : "pill"`.
- One request at a time (BlueZ runs one pairing at a time anyway): a second request while one is open is rejected.
- Timeout (ruling): 30 s for confirm and authorize, 60 s for PIN/passkey entry, counted from when the request arrives.
- Locked session (ruling): requests that arrive while the lockscreen is active are rejected at once, nothing is shown on the lock.

### Security posture (ruling)
- `pairable` and `discoverable` are on only while the Bluetooth page is visible and the adapter is on; off otherwise (the adapter today reports `Pairable: no`).
- With `pairable` off, a pairing request (`confirm`, `pin`, `passkey`) that the shell did not start (no `pair()` in flight from the page) is rejected by the service. `authorizeService` from an already paired device is still asked (or auto-accepted when trusted).
- So the island prompt mainly covers: a pairing started from the page after the user switched focus away, and service authorization for paired, untrusted devices.

### Paths
- `scripts/bt-agent.py` lives in `quickshell/.config/quickshell/scripts/` and is launched as `["python3", Quickshell.shellDir + "/scripts/bt-agent.py"]`, the same convention as `apply-mode.sh`.

### Blocked devices
- A blocked paired device shows status "Blocked" and its Connect button is disabled; the menu offers Unblock.

## Left to the builder
Exact layout and spacing inside the cards, device icon mapping (BlueZ `icon` names to Nerd Font glyphs), sort details, the agent restart back-off, the service-UUID-to-name table for authorize prompts.

## Verification
- `bluetoothctl show` / `info <mac>` agree with `qs ipc call bluetooth info`.
- `busctl` or `bluetoothctl` confirms the agent is registered as default; killing `bt-agent.py` restarts it.
- With the page open, `bluetoothctl show` reports `Discovering: yes` and `Discoverable: yes`; after closing, both `no`.
- Disconnect and reconnect the user's headset (`thinkplus-GM2 pro`) through the service.
- Pair a phone with the user: confirm passkey through `qs ipc call btagent accept`, then through the dialog.
- Page and island prompt screenshots; `qs log` clean.
- Not verifiable here without the user: clicks, keyboard PIN pairing (needs a keyboard in pairing mode), a phone-initiated pairing with the window closed.
