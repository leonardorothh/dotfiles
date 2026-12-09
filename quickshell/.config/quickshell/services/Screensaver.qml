pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Whether the screensaver is up (modules/screensaver). The idle timer in
// Idle.qml starts and stops it; any key or pointer movement also ends it.
//
// qs ipc call screensaver start | stop | info
Singleton {
    id: root

    property bool wanted: false
    // The lockscreen covers everything: nothing to draw under it.
    readonly property bool active: wanted && !Session.locked

    function start() {
        if (!Session.locked)
            wanted = true;
    }
    function stop() {
        wanted = false;
    }

    // Unlocking must not bring it back.
    Connections {
        target: Session
        function onLockedChanged() {
            if (Session.locked)
                root.wanted = false;
        }
    }

    IpcHandler {
        target: "screensaver"
        function start(): void {
            root.start();
        }
        function stop(): void {
            root.stop();
        }
        function info(): string {
            return JSON.stringify({
                active: root.active
            });
        }
    }
}
