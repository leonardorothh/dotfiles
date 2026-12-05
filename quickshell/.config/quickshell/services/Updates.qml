pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "UpdatesLogic.js" as U

// Whether updates are pending (repositories, AUR, Flatpak), checked on
// demand, and the script that installs them.
//
//   qs ipc call updates check | info | probe
Singleton {
    id: root

    readonly property bool checking: system.running || aur.running || flatpak.running
    // "" before the first check, then "pending", "none" or "failed".
    property string state: ""
    property string detail: ""
    // A run of system-update.sh holds its lock.
    property bool updating: false

    readonly property string _lock: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rice-system-update.lock"

    property var _results: ({})
    // A check asked while one was running: its results may predate an update.
    property bool _again: false

    // Never two at once: checkupdates locks its own package database.
    function check() {
        if (checking)
            return;
        _results = {};
        system.running = true;
        aur.running = true;
        flatpak.running = true;
    }

    // Like check(), but never dropped: runs after the current one.
    function recheck() {
        if (checking)
            _again = true;
        else
            check();
    }

    // Detached: a shell restart or reload must not kill a running update. The
    // script asks for a new check when it is done.
    function update() {
        if (updating)
            return;
        updating = true;
        Quickshell.execDetached(["env", "RICE_TERMINAL=" + Config.updates.terminal, Quickshell.shellDir + "/scripts/system-update.sh"]);
    }

    function _report(source, code, stdout, stderr) {
        const results = Object.assign({}, _results);
        results[source] = U.result(source, code, stdout, stderr);
        _results = results;
        if (Object.keys(results).length < 3)
            return;
        const s = U.summary(results);
        state = s.state;
        detail = s.detail;
        if (_again) {
            _again = false;
            // Later: the last process may still count as running here.
            Qt.callLater(recheck);
        }
    }

    // The lock tells whether a run is going on, also one started before a
    // shell restart.
    Process {
        id: lockProbe
        command: ["flock", "-n", root._lock, "true"]
        onExited: code => root.updating = code !== 0
    }
    Timer {
        interval: 2000
        repeat: true
        running: root.updating
        onTriggered: lockProbe.running = true
    }
    Component.onCompleted: lockProbe.running = true

    // One source. Exit 127 when the tool is missing, 124 on timeout.
    component Check: Process {
        id: proc
        required property string source
        required property var args
        command: ["sh", "-c", "command -v \"$1\" >/dev/null || exit 127; exec timeout " + Config.updates.timeoutS + " \"$@\"", "rice-updates", ...args]
        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
        onExited: code => root._report(proc.source, code, out.text, err.text)
    }

    Check {
        id: system
        source: "system"
        args: ["checkupdates"]
    }
    Check {
        id: aur
        source: "aur"
        args: ["yay", "-Qua"]
    }
    Check {
        id: flatpak
        source: "flatpak"
        args: ["flatpak", "remote-ls", "--updates"]
    }

    IpcHandler {
        target: "updates"

        function check(): void {
            root.recheck();
        }
        // A run started outside update() (a terminal) announces itself.
        function probe(): void {
            lockProbe.running = true;
        }
        function info(): string {
            return JSON.stringify({
                state: root.state,
                detail: root.detail,
                checking: root.checking,
                updating: root.updating
            });
        }
    }
}
