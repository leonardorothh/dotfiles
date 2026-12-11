pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "CrashLogic.js" as L

// Says when a program crashes or is closed for lack of memory, instead of it
// just vanishing. Follows the journal; the user needs to be able to read it
// (group wheel), else nothing is announced. Off with
// Settings > Notifications > Crashes.
Singleton {
    id: root

    readonly property bool enabled: Settings.loaded && Settings.notifications.crashAlerts
    property var _seen: ({})

    function _read(line) {
        const event = L.parse(line, _uid);
        if (!event || !L.accept(_seen, event, Date.now()))
            return;
        const title = event.type === "oom" ? I18n.tr("Out of memory") : I18n.tr("A program crashed");
        const body = event.type === "oom" ? (event.name ? I18n.tr("%1 was closed to free memory").arg(event.name) : I18n.tr("A program was closed to free memory")) : I18n.tr("%1 stopped working").arg(event.name);
        Quickshell.execDetached(["notify-send", "-a", "System", "-h", "boolean:x-atol-show-summary:true", title, body]);
    }

    property string _uid: ""
    Process {
        running: true
        command: ["id", "-u"]
        stdout: StdioCollector {
            onStreamFinished: root._uid = text.trim()
        }
    }

    Process {
        id: journal
        running: root.enabled && root._uid !== ""
        // setpriv: ends with the shell, even when it is killed. Several
        // matches on one field are alternatives.
        command: ["setpriv", "--pdeathsig", "TERM", "--", "journalctl", "--follow", "--lines=0", "--output=json", "--quiet", "MESSAGE_ID=" + L.coredumpId, "MESSAGE_ID=" + L.oomdKillId, "MESSAGE_ID=" + L.oomKillId]
        stdout: SplitParser {
            onRead: line => root._read(line)
        }
        onExited: code => {
            if (root.enabled)
                console.warn("CrashWatch: journalctl exited with", code);
        }
    }

    // qs ipc call crashwatch info | test <journal line>
    IpcHandler {
        target: "crashwatch"
        function info(): string {
            return JSON.stringify({
                enabled: root.enabled,
                watching: journal.running
            });
        }
    }
}
