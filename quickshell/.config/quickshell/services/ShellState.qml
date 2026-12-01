pragma Singleton

import QtQuick
import Quickshell

// Shell-wide toggles that belong to the shell itself (not to a system
// service). Kept across config reloads; reset when the shell restarts.
Singleton {
    id: root

    // Do Not Disturb. Read by the notification server (slice 3).
    property alias dnd: persist.dnd

    // System tray item whose menu is open in the Overview tab, or null.
    // Shared so Esc and closing the island can dismiss the menu.
    property var trayMenuItem: null

    PersistentProperties {
        id: persist
        reloadableId: "shellState"
        property bool dnd: false
    }
}
