pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire
import "BluetoothLogic.js" as L

// Bluetooth adapter power, device lists and device actions (BlueZ). The
// control center tile uses `icon`, `status` and `toggle()`; the settings
// page (modules/settings/BluetoothPage.qml) uses the rest.
//
// qs ipc call bluetooth info | scan on|off
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false

    readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property string deviceName: connected.length > 0 ? (connected[0].name || connected[0].deviceName) : ""

    readonly property string icon: !enabled ? "\u{f00b2}" : (connected.length > 0 ? "\u{f00b1}" : "\u{f00af}")
    readonly property string status: {
        if (!available)
            return I18n.tr("No adapter");
        if (!enabled)
            return I18n.tr("Off");
        if (connected.length > 1)
            return deviceName + " +" + (connected.length - 1);
        return deviceName || I18n.tr("On");
    }

    // Paired devices: connected first, then by name.
    readonly property var paired: Bluetooth.devices.values.filter(d => d.paired).sort((a, b) => {
        if (a.connected !== b.connected)
            return a.connected ? -1 : 1;
        return displayName(a).localeCompare(displayName(b));
    })
    // Unpaired devices found by the scan, those with a real name, by name.
    readonly property var others: Bluetooth.devices.values.filter(d => !d.paired && (d.pairing || L.hasHumanName(d))).sort((a, b) => displayName(a).localeCompare(displayName(b)))

    // Last failed action, shown under the device row (address).
    property string lastError: ""
    property string lastErrorDevice: ""

    // Device whose pairing / connection the shell started and still watches.
    property var _pairing: null
    property var _connecting: null

    function displayName(d) {
        return d ? (d.name || d.deviceName || d.address) : "";
    }

    // 0..100, or -1 when BlueZ reports no battery.
    function batteryPercent(d) {
        return d && d.batteryAvailable ? Math.round(d.battery * 100) : -1;
    }

    function deviceStatus(d) {
        if (!d)
            return "";
        if (d.blocked)
            return I18n.tr("Blocked");
        if (d.pairing)
            return I18n.tr("Pairing...");
        switch (d.state) {
        case BluetoothDeviceState.Connected:
            return I18n.tr("Connected");
        case BluetoothDeviceState.Connecting:
            return I18n.tr("Connecting...");
        case BluetoothDeviceState.Disconnecting:
            return I18n.tr("Disconnecting...");
        }
        return I18n.tr("Not connected");
    }

    // Nerd Font glyph from the BlueZ icon name (freedesktop names).
    function deviceIcon(d) {
        const name = d?.icon ?? "";
        if (name.startsWith("audio-headset"))
            return "\u{f02ce}"; // headset
        if (name.startsWith("audio-headphones"))
            return "\u{f02cb}"; // headphones
        if (name.startsWith("audio-"))
            return "\u{f04c3}"; // speaker
        if (name.startsWith("phone"))
            return "\u{f011c}"; // cellphone
        if (name.startsWith("input-keyboard"))
            return "\u{f030c}"; // keyboard
        if (name.startsWith("input-mouse") || name.startsWith("input-tablet"))
            return "\u{f037d}"; // mouse
        if (name.startsWith("input-gaming"))
            return "\u{f0297}"; // gamepad
        if (name.startsWith("computer"))
            return "\u{f0322}"; // laptop
        return "\u{f00af}"; // bluetooth
    }

    // Through rfkill, so that off survives a reboot (scripts/bt-power.sh).
    // `enabled` follows once BlueZ reports it; a second click before that
    // would act on the old state, so it is ignored.
    function toggle() {
        if (!adapter || power.running)
            return;
        power.command = ["sh", Quickshell.shellDir + "/scripts/bt-power.sh", adapter.enabled ? "off" : "on"];
        power.running = true;
    }

    Process {
        id: power
        onExited: code => {
            if (code !== 0)
                console.warn("Bluetooth: bt-power.sh exited", code);
        }
    }

    // Scan, and be visible and pairable, together (settings page only).
    // BlueZ rejects a start or stop while the previous one is in flight
    // ("Operation already in progress"), so the wanted scan state is kept
    // and re-applied until the adapter reports it (a few tries at most).
    function discover(on) {
        if (!adapter)
            return;
        _wantScan = on && adapter.enabled;
        _scanTries = 0;
        if (_wantScan)
            _owesStop = true;
        if (on && !adapter.enabled)
            return;
        // Visible for as long as the page is open (BlueZ default: 180 s).
        if (on) {
            if (adapter.discoverableTimeout > 0)
                _savedDiscoverableTimeout = adapter.discoverableTimeout;
            adapter.discoverableTimeout = 0;
        } else if (adapter.discoverableTimeout === 0) {
            adapter.discoverableTimeout = _savedDiscoverableTimeout;
        }
        // A powered off adapter refuses both writes.
        if (adapter.enabled) {
            adapter.discoverable = on;
            adapter.pairable = on;
        }
        _syncScan();
    }

    property bool _wantScan: false
    property int _savedDiscoverableTimeout: 180
    // True while the settings page wants scan / visible / pairable.
    readonly property bool scanWanted: _wantScan
    property int _scanTries: 0

    // BlueZ may confirm a start after the page is gone, and ends a long
    // discovery by itself: follow what the adapter reports. `_owesStop`
    // keeps a scan another program started out of this.
    property bool _owesStop: false
    Connections {
        target: root.adapter
        function onDiscoveringChanged() {
            const on = root.adapter.discovering;
            if (on === root._wantScan) {
                if (!on)
                    root._owesStop = false;
            } else if (root._wantScan || root._owesStop) {
                root._scanTries = 0;
                scanRetry.restart();
            }
        }
    }

    function _syncScan() {
        if (!adapter || scanRetry.running)
            return;
        const want = _wantScan && adapter.enabled;
        if (adapter.discovering === want || _scanTries >= 5)
            return;
        _scanTries++;
        adapter.discovering = want;
        scanRetry.restart();
    }

    Timer {
        id: scanRetry
        interval: 700
        onTriggered: root._syncScan()
    }

    // A headset or speaker that connects becomes the default output.
    // WirePlumber only does that until an output has been chosen by hand.
    readonly property var _audioConnected: connected.filter(d => L.isAudio(d)).map(d => d.address)
    property var _audioBefore: []
    property string _audioWanted: ""
    property int _audioTries: 0
    // Devices already connected when the shell starts are not news.
    property bool _settled: false

    on_AudioConnectedChanged: {
        const fresh = L.arrived(_audioBefore, _audioConnected);
        _audioBefore = _audioConnected;
        if (!_settled || fresh.length === 0)
            return;
        _audioWanted = fresh[fresh.length - 1];
        _audioTries = 0;
        audioSwitch.restart();
    }

    Timer {
        interval: 5000
        running: true
        onTriggered: root._settled = true
    }

    // The sound node shows up a moment after BlueZ says connected.
    Timer {
        id: audioSwitch
        interval: 500
        onTriggered: {
            if (!root._audioConnected.includes(root._audioWanted))
                return;
            const sink = L.sinkFor(Pipewire.nodes.values, root._audioWanted);
            if (sink)
                Pipewire.preferredDefaultAudioSink = sink;
            else if (++root._audioTries < 10)
                restart();
        }
    }

    // The adapter's name is read-only in Quickshell: set the BlueZ alias.
    function setAdapterName(name) {
        const n = name.trim();
        if (!adapter || n === "")
            return;
        aliasProc.command = ["bluetoothctl", "system-alias", n];
        aliasProc.running = true;
    }

    Process {
        id: aliasProc
        onExited: code => {
            if (code !== 0)
                console.warn("BluetoothStatus: bluetoothctl system-alias exited with", code);
        }
    }

    function _clearError() {
        lastError = "";
        lastErrorDevice = "";
    }

    function _fail(d, text) {
        lastError = text;
        lastErrorDevice = d?.address ?? "";
    }

    function connectDevice(d) {
        // Already connected: BlueZ connects some devices by itself right
        // after pairing.
        if (!d || d.blocked || d.connected)
            return;
        _clearError();
        _connecting = d;
        d.connect();
    }

    function disconnectDevice(d) {
        if (!d)
            return;
        _clearError();
        d.disconnect();
    }

    function pair(d) {
        if (!d)
            return;
        _clearError();
        _pairing = d;
        BluetoothAgent.expectPairing(d.dbusPath);
        d.pair();
    }

    function cancelPair(d) {
        d?.cancelPair();
    }

    function forget(d) {
        if (!d)
            return;
        _clearError();
        d.forget();
    }

    function rename(d, name) {
        if (d && name.trim() !== "")
            d.name = name.trim();
    }

    function setTrusted(d, on) {
        if (d)
            d.trusted = on;
    }

    function setBlocked(d, on) {
        if (!d)
            return;
        if (on && d.connected)
            d.disconnect();
        d.blocked = on;
    }

    // Pairing ends when `pairing` drops: success if the device is paired.
    Connections {
        target: root._pairing
        function onPairingChanged() {
            const d = root._pairing;
            if (!d || d.pairing)
                return;
            BluetoothAgent.pairingDone(d.dbusPath);
            if (d.paired) {
                d.trusted = true;
                root.connectDevice(d);
            } else {
                root._fail(d, BluetoothAgent.lastError || I18n.tr("Pairing failed"));
            }
            root._pairing = null;
        }
    }

    // A connection attempt that falls back to Disconnected failed.
    Connections {
        target: root._connecting
        function onStateChanged() {
            const d = root._connecting;
            if (!d)
                return;
            if (d.state === BluetoothDeviceState.Connected) {
                root._connecting = null;
            } else if (d.state === BluetoothDeviceState.Disconnected) {
                root._fail(d, I18n.tr("Could not connect"));
                root._connecting = null;
            }
        }
    }

    IpcHandler {
        target: "bluetooth"
        function info(): string {
            const a = root.adapter;
            const dev = d => ({
                address: d.address,
                name: root.displayName(d),
                icon: d.icon,
                paired: d.paired,
                connected: d.connected,
                trusted: d.trusted,
                blocked: d.blocked,
                battery: root.batteryPercent(d),
                status: root.deviceStatus(d)
            });
            return JSON.stringify({
                adapter: a ? {
                    name: a.name,
                    enabled: a.enabled,
                    discovering: a.discovering,
                    discoverable: a.discoverable,
                    pairable: a.pairable
                } : null,
                devices: Bluetooth.devices.values.map(dev),
                paired: root.paired.map(dev),
                others: root.others.map(dev),
                lastError: root.lastError
            });
        }
        function setAdapterName(name: string): void {
            root.setAdapterName(name);
        }
        function scan(on: string): void {
            root.discover(on === "on");
        }
    }
}
