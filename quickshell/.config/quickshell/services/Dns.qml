pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "DnsLogic.js" as Logic

// Global DNS through systemd-resolved (Settings > Network > DNS). Reading the
// state needs no root; each change is one `pkexec` run of
// scripts/global-dns.sh, which tests it and reverts on failure.
//
// qs ipc call dns get
Singleton {
    id: root

    property bool ready: false
    // The system was switched to systemd-resolved by this screen.
    property bool setup: false
    property var servers: []
    readonly property var current: Logic.current({ setup: setup, servers: servers })
    property bool busy: false
    property string lastError: ""

    readonly property string _script: Quickshell.shellDir + "/scripts/global-dns.sh"

    // Set when a refresh arrives while a read is running.
    property bool _again: false

    function refresh() {
        if (reader.running)
            _again = true;
        else
            reader.running = true;
    }

    // mode: auto | cloudflare | google | quad9 | custom
    function apply(mode, serversText, name) {
        const args = Logic.scriptArgs(mode, serversText, name);
        if (args)
            _run(args);
    }

    function restore() {
        _run(["restore"]);
    }

    function _run(args) {
        if (busy)
            return;
        busy = true;
        lastError = "";
        action.command = ["pkexec", "sh", _script].concat(args);
        action.running = true;
    }

    Component.onCompleted: refresh()

    Process {
        id: reader
        command: ["sh", root._script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = Logic.parseStatus(text);
                root.setup = s.setup;
                root.servers = s.servers;
                root.ready = true;
            }
        }
        onRunningChanged: if (!running && root._again) {
            root._again = false;
            Qt.callLater(root.refresh);
        }
    }

    Process {
        id: action
        stderr: StdioCollector {
            id: err
        }
        onExited: code => {
            root.lastError = Logic.errorText(code, I18n.tr);
            if (code !== 0)
                console.warn("Dns: global-dns.sh exited with", code, "-", err.text.trim());
            root.busy = false;
            root.refresh();
            Network.refreshWired();
        }
    }

    IpcHandler {
        target: "dns"
        function get(): string {
            return JSON.stringify({
                setup: root.setup,
                servers: root.servers,
                mode: root.current.mode,
                error: root.lastError
            });
        }
    }
}
