pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The SSH server, sshd.service (Settings > Network > SSH server). Independent
// of the firewall, whose SSH exception only opens the port. Reading the state
// needs no root; each change is one `pkexec systemctl` call.
//
// qs ipc call ssh get | enable <bool>
Singleton {
    id: root

    // True once the state was read for the first time.
    property bool ready: false
    property bool installed: false
    property bool active: false
    property bool atBoot: false
    property bool busy: false
    property string lastError: ""

    // Either one: turning off stops it now and at the next start.
    readonly property bool on: active || atBoot
    readonly property string status: !installed ? I18n.tr("Install the openssh package to use it") : (active ? (atBoot ? I18n.tr("Running, also after a restart") : I18n.tr("Running until the next restart")) : (atBoot ? I18n.tr("Stopped now, starts at the next restart") : I18n.tr("Off")))

    // Set while the re-read that ends a change is pending.
    property bool _finishing: false
    property bool _again: false

    function refresh() {
        if (reader.running)
            _again = true;
        else
            reader.running = true;
    }

    function setEnabled(value) {
        if (busy || !installed)
            return;
        busy = true;
        lastError = "";
        action.command = ["pkexec", "systemctl", value ? "enable" : "disable", "--now", "sshd.service"];
        action.running = true;
    }

    Component.onCompleted: refresh()

    Process {
        id: reader
        command: ["systemctl", "show", "sshd.service", "-p", "LoadState", "-p", "ActiveState", "-p", "UnitFileState"]
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        // Done once the process exited and stdout is read (either order).
        function step() {
            if (++steps === 2)
                Qt.callLater(root._read, state.text);
        }
        onExited: step()
        stdout: StdioCollector {
            id: state
            onStreamFinished: reader.step()
        }
    }

    function _read(text) {
        const value = key => text.match(new RegExp("^" + key + "=(.*)$", "m"))?.[1] ?? "";
        installed = value("LoadState") === "loaded";
        active = installed && value("ActiveState") === "active";
        atBoot = installed && value("UnitFileState") === "enabled";
        if (_again) {
            _again = false;
            reader.running = true;
            return;
        }
        ready = true;
        if (_finishing) {
            _finishing = false;
            busy = false;
        }
    }

    // Finishes once the process exited and stderr is read (either order).
    Process {
        id: action
        property int code: -1
        property int steps: 0
        onRunningChanged: if (running)
            steps = 0
        function step() {
            if (++steps < 2)
                return;
            if (code !== 0) {
                const lines = err.text.trim().split("\n");
                root.lastError = code === 126 ? I18n.tr("Cancelled") : (code === 127 ? I18n.tr("Not authorized") : (lines[lines.length - 1] || I18n.tr("systemctl failed")));
                console.warn("Ssh: systemctl exited with", code, "-", err.text.trim());
            }
            root._finishing = true;
            root.refresh();
        }
        stderr: StdioCollector {
            id: err
            onStreamFinished: action.step()
        }
        onExited: c => {
            code = c;
            step();
        }
    }

    IpcHandler {
        target: "ssh"
        function get(): string {
            return JSON.stringify({
                installed: root.installed,
                active: root.active,
                atBoot: root.atBoot,
                error: root.lastError
            });
        }
        function enable(on: bool): void {
            root.setEnabled(on);
        }
    }
}
