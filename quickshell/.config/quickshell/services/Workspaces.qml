pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "WorkspaceLogic.js" as L

// Per-monitor workspaces (Settings > Displays): which block of ten each screen
// owns, from the state file Hyprland's lua/lib/workspaces.lua writes.
Singleton {
    id: root

    readonly property bool perMonitor: Settings.displays.perMonitorWorkspaces ?? false
    property var blocks: ({})

    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/atol/monitors/workspaces"

    // Block of a screen, or -1 for global workspaces.
    function blockFor(screenName) {
        return perMonitor ? (blocks[screenName] ?? 0) : -1;
    }

    // The binds change with it, so Hyprland reloads once the file is written.
    function setPerMonitor(on) {
        Settings.displays.perMonitorWorkspaces = on;
        reloadHypr.restart();
    }

    Timer {
        id: reloadHypr
        interval: 600
        onTriggered: Quickshell.execDetached(["hyprctl", "reload"])
    }

    FileView {
        id: state
        path: root.statePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.blocks = L.parseBlocks(text())
        onLoadFailed: root.blocks = ({})
    }
}
