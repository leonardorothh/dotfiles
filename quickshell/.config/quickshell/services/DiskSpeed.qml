pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Disk speed test (Settings > System > Disk speed): runs
// scripts/disk-speedtest.sh on the home disk and follows its lines.
//
// qs ipc call disk speedtest start|status|cancel
Singleton {
    id: root

    // idle | prepare | read | write | done | error
    property string phase: "idle"
    readonly property bool running: phase === "prepare" || phase === "read" || phase === "write"

    property string model: ""
    property real readMBs: 0    // live while reading, then the average
    property real writeMBs: 0
    property string error: ""
    readonly property real rate: phase === "read" ? readMBs : phase === "write" ? writeMBs : 0

    property bool _cancelled: false

    function start() {
        if (running || proc.running)
            return;
        model = "";
        readMBs = 0;
        writeMBs = 0;
        error = "";
        _cancelled = false;
        phase = "prepare";
        proc.running = true;
    }

    // TERM: the script's trap stops its workers and the files are already
    // unlinked, so nothing stays behind.
    function cancel() {
        if (!proc.running)
            return;
        _cancelled = true;
        proc.signal(15);
        phase = "idle";
    }

    function _line(line) {
        if (_cancelled)
            return;
        const at = line.indexOf(" ");
        if (at < 0)
            return;
        const kind = line.slice(0, at), value = line.slice(at + 1);
        if (kind === "disk") {
            model = value;
        } else if (kind === "read" || kind === "write") {
            phase = kind;
            if (kind === "read")
                readMBs = Number(value) || 0;
            else
                writeMBs = Number(value) || 0;
        }
    }

    function status() {
        return {
            phase: phase,
            disk: model,
            readMBs: readMBs,
            writeMBs: writeMBs,
            error: error
        };
    }

    Process {
        id: proc
        command: ["bash", Quickshell.shellDir + "/scripts/disk-speedtest.sh"]
        stdout: SplitParser {
            onRead: line => root._line(line)
        }
        onExited: code => {
            if (root._cancelled) {
                root.phase = "idle";
                return;
            }
            if (code === 0) {
                root.phase = "done";
                return;
            }
            root.error = code === 4 ? I18n.tr("Not enough free space for the test") : code === 3 || code === 5 ? I18n.tr("This folder cannot be measured") : I18n.tr("The disk test failed");
            root.phase = "error";
        }
    }

    IpcHandler {
        target: "disk"
        function speedtest(action: string): string {
            if (action === "start")
                root.start();
            else if (action === "cancel")
                root.cancel();
            return JSON.stringify(root.status(), null, 1);
        }
    }
}
