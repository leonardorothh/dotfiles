pragma Singleton

import QtQuick
import Quickshell

// Shell-wide toggles that belong to the shell itself (not to a system
// service). Kept across config reloads; reset when the shell restarts.
Singleton {
    id: root

    // Do Not Disturb. Read by the notification server (slice 3).
    property alias dnd: persist.dnd

    PersistentProperties {
        id: persist
        reloadableId: "shellState"
        property bool dnd: false
    }
}
