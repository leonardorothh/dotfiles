pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "UpdatesLogic.js" as U

// Whether updates are pending (repositories, AUR, Flatpak), checked on
// demand, and the terminal that installs them.
//
//   qs ipc call updates check | info
Singleton {
    id: root

    readonly property bool checking: system.running || aur.running || flatpak.running
    // "" before the first check, then "pending", "none" or "failed".
    property string state: ""
    property string detail: ""

    property var _results: ({})

    // Never two at once: checkupdates locks its own package database.
    function check() {
        if (checking)
            return;
        _results = {};
        system.running = true;
        aur.running = true;
        flatpak.running = true;
    }

    // Detached: a shell restart or reload must not kill a running update. The
    // script asks for a new check when the terminal closes.
    function update() {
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
    }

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
            root.check();
        }
        function info(): string {
            return JSON.stringify({
                state: root.state,
                detail: root.detail,
                checking: root.checking
            });
        }
    }
}
