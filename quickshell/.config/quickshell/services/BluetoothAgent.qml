pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io

// BlueZ pairing agent. Runs scripts/bt-agent.py (org.bluez.Agent1 over
// D-Bus) for the shell's lifetime and turns its requests into `request`,
// which the settings dialog or the island shows (modules/settings/
// PairingView.qml). One request at a time.
//
// Rules, in order, for each request:
//   session locked                            -> rejected
//   another request open                      -> rejected
//   pairing request the shell did not start
//     while the adapter is not pairable       -> rejected
//   service authorization by a trusted device -> accepted
//   otherwise shown; unanswered after 30 s (60 s for PIN/passkey) -> rejected
//
// qs ipc call btagent info | accept <value> | reject
Singleton {
    id: root

    // null or { id, type, devicePath, device, deviceName, passkey, entered, pin,
    // uuid, timeout (s), deadline (epoch ms) }.
    // type: confirm | pin | passkey | displayPasskey | displayPin |
    //       authorize | authorizeService
    property var request: null
    property string lastError: ""
    readonly property bool running: agent.running

    // Where the request shows: a dialog in the settings window while that
    // window has the focus, else the island (`bluetooth` mode).
    readonly property bool settingsFocused: ShellState.settingsOpen && (Hyprland.activeToplevel?.title ?? "") === "Atol Settings"
    readonly property bool showInSettings: request !== null && settingsFocused
    readonly property bool showInIsland: request !== null && !settingsFocused
    property string busName: ""

    // Device paths whose pairing the shell started (BluetoothStatus.pair).
    property var _expected: ({})
    property int _restarts: 0

    function expectPairing(devicePath) {
        const e = Object.assign({}, _expected);
        e[devicePath] = true;
        _expected = e;
    }

    function pairingDone(devicePath) {
        const e = Object.assign({}, _expected);
        delete e[devicePath];
        _expected = e;
    }

    function deviceFor(path) {
        return Bluetooth.devices.values.find(d => d.dbusPath === path) ?? null;
    }

    function accept(value) {
        if (!request)
            return;
        const needsValue = request.type === "pin" || request.type === "passkey";
        _send(request.id, true, needsValue ? String(value ?? "") : undefined);
        _clear();
    }

    function reject() {
        if (!request)
            return;
        // A display request has nothing to answer: cancel the pairing.
        if (request.id === null)
            request.device?.cancelPair();
        _send(request.id, false);
        _clear();
    }

    function _send(id, accept, value) {
        if (id === undefined || id === null || !agent.running)
            return;
        const msg = { id: id, accept: accept };
        if (value !== undefined)
            msg.value = value;
        agent.write(JSON.stringify(msg) + "\n");
    }

    function _clear() {
        request = null;
        timeout.stop();
    }

    function _handle(msg) {
        switch (msg.type) {
        case "cancel":
            if (request && request.id !== undefined) {
                lastError = I18n.tr("Pairing canceled by %1").arg(request.deviceName || I18n.tr("the device"));
                _clear();
            }
            return;
        case "release":
            console.warn("BluetoothAgent: released by BlueZ");
            _clear();
            return;
        }

        const device = deviceFor(msg.device);
        const name = device ? (device.name || device.deviceName) : "";
        // `authorize` is an incoming Just Works pairing.
        const pairing = msg.type === "confirm" || msg.type === "pin" || msg.type === "passkey" || msg.type === "authorize";
        const display = msg.type === "displayPasskey" || msg.type === "displayPin";
        const answerable = !display;

        if (Session.locked || (request && !(display && request.devicePath === msg.device))) {
            if (answerable)
                _send(msg.id, false);
            return;
        }
        const adapter = Bluetooth.defaultAdapter;
        if ((pairing || display) && !(adapter?.pairable ?? false) && !_expected[msg.device]) {
            if (display)
                device?.cancelPair();
            else
                _send(msg.id, false);
            return;
        }
        if (msg.type === "authorizeService" && device?.trusted) {
            _send(msg.id, true);
            return;
        }

        const seconds = (msg.type === "pin" || msg.type === "passkey") ? 60 : 30;
        request = {
            // Display requests need no answer: no id to answer to.
            id: answerable ? msg.id : null,
            type: msg.type,
            devicePath: msg.device,
            device: device,
            deviceName: name,
            passkey: msg.passkey ?? -1,
            entered: msg.entered ?? 0,
            pin: msg.pin ?? "",
            uuid: msg.uuid ?? "",
            timeout: seconds,
            deadline: Date.now() + seconds * 1000
        };
        lastError = "";
        timeout.interval = seconds * 1000;
        timeout.restart();
    }

    Timer {
        id: timeout
        onTriggered: {
            if (root.request) {
                root.lastError = I18n.tr("Pairing timed out");
                root.reject();
            }
        }
    }

    // A display request ends when the device finishes pairing or the
    // pairing fails: close it once the device stops pairing.
    Connections {
        target: root.request && root.request.id === null ? root.request.device : null
        function onPairingChanged() {
            if (root.request && root.request.device && !root.request.device.pairing)
                root._clear();
        }
    }

    Process {
        id: agent
        running: true
        stdinEnabled: true
        command: ["python3", Quickshell.shellDir + "/scripts/bt-agent.py"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root._handle(JSON.parse(line));
                } catch (e) {
                    console.warn("BluetoothAgent: bad line from agent:", line, e);
                }
            }
        }
        stderr: SplitParser {
            onRead: line => {
                const m = line.match(/unique=(\S+)/);
                if (m)
                    root.busName = m[1];
                else if (line.indexOf("registered as default agent") < 0)
                    console.warn("BluetoothAgent:", line);
                else {
                    root._restarts = 0;
                    pairableReset.restart();
                }
            }
        }
        onExited: code => {
            root.busName = "";
            root._clear();
            const delay = [1000, 5000, 30000][Math.min(root._restarts, 2)];
            console.warn("BluetoothAgent: agent exited with", code, "- restarting in", delay / 1000, "s");
            root._restarts++;
            restart.interval = delay;
            restart.restart();
        }
    }

    // The adapter is pairable and discoverable only while the Bluetooth page
    // is open. BlueZ turns it pairable when a default agent registers (and
    // the adapter object can come back later after a bluetoothd restart),
    // and a shell killed with the page open leaves it visible: enforce the
    // rule whenever either flag or the adapter changes.
    function _enforceHidden() {
        const a = Bluetooth.defaultAdapter;
        // A powered off adapter shows nothing and refuses the writes.
        if (!a || !a.enabled || BluetoothStatus.scanWanted)
            return;
        if (a.pairable)
            a.pairable = false;
        if (a.discoverable)
            a.discoverable = false;
    }

    Connections {
        target: Bluetooth.defaultAdapter
        function onPairableChanged() {
            Qt.callLater(root._enforceHidden);
        }
        function onDiscoverableChanged() {
            Qt.callLater(root._enforceHidden);
        }
        function onEnabledChanged() {
            Qt.callLater(root._enforceHidden);
        }
    }
    Connections {
        target: Bluetooth
        function onDefaultAdapterChanged() {
            Qt.callLater(root._enforceHidden);
        }
    }
    Component.onCompleted: Qt.callLater(_enforceHidden)

    // Backstop after a registration (BlueZ may flip pairable a bit later).
    Timer {
        id: pairableReset
        interval: 500
        onTriggered: root._enforceHidden()
    }

    Timer {
        id: restart
        onTriggered: agent.running = true
    }

    IpcHandler {
        target: "btagent"
        function info(): string {
            const r = root.request;
            return JSON.stringify({
                running: root.running,
                bus: root.busName,
                lastError: root.lastError,
                shownIn: root.showInSettings ? "settings" : (root.showInIsland ? "island" : ""),
                request: r ? {
                    id: r.id,
                    type: r.type,
                    device: r.devicePath,
                    deviceName: r.deviceName,
                    passkey: r.passkey,
                    pin: r.pin,
                    uuid: r.uuid,
                    timeout: r.timeout
                } : null
            });
        }
        function accept(value: string): void {
            root.accept(value);
        }
        function reject(): void {
            root.reject();
        }
    }
}
