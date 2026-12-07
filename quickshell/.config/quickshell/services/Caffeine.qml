pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Keeps the computer awake: while on, the shell's idle timers (services/
// Idle.qml) are paused. hypridle still locks on lid close and before a
// manual suspend. Kept across config reloads, off in a new shell.
//
// qs ipc call caffeine toggle | state (toggle shows an island message)
Singleton {
    id: root

    property alias enabled: persist.enabled

    function toggle() {
        enabled = !enabled;
    }

    PersistentProperties {
        id: persist
        reloadableId: "caffeine"
        property bool enabled: false
    }

    IpcHandler {
        target: "caffeine"
        // Called by the keybind, so it says what changed in the island.
        function toggle(): string {
            root.toggle();
            OsdMessage.show(root.enabled ? "\u{f0176}" : "\u{f0faa}", root.enabled ? I18n.tr("Caffeine on") : I18n.tr("Caffeine off")); // coffee / coffee-off
            return state();
        }
        function state(): string {
            return root.enabled ? "on" : "off";
        }
    }
}
