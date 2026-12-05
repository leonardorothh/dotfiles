pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Frames over looks: while on, Hyprland animations, blur and shadows and the
// shell's animations are off. Nothing is written to the settings store;
// turning it off applies the current settings again. Kept across config
// reloads, off in a new shell.
//
// Blur and shadows go through Look (it owns them), animations through the
// eval below; Appearance and WindowSettings also respect the flag.
//
// qs ipc call gamemode toggle | state
Singleton {
    id: root

    property alias enabled: persist.enabled

    function toggle() {
        enabled = !enabled;
    }

    function _apply() {
        applyTimer.restart();
    }

    onEnabledChanged: _apply()

    // Also when off: a shell restarted in the middle of game mode gives the
    // effects back.
    Component.onCompleted: if (Settings.loaded)
        _apply()
    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded)
                root._apply();
        }
    }

    // A Hyprland reload (every wallpaper change) restores the saved effects.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.enabled)
                root._apply();
        }
    }

    Timer {
        id: applyTimer
        interval: 200
        onTriggered: {
            if (!Settings.loaded)
                return;
            if (evalProc.running) {
                restart();
                return;
            }
            const animations = !root.enabled && (WindowSettings.value("animations.enabled") ?? true);
            Look.reapplyHyprland();
            evalProc.command = ["hyprctl", "eval", 'require("lib.settings").preview("hyprland", { animations = { enabled = ' + animations + " } })"];
            evalProc.running = true;
        }
    }

    Process {
        id: evalProc
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok")
                console.warn("GameMode: hyprctl eval:", text.trim())
        }
    }

    PersistentProperties {
        id: persist
        reloadableId: "gameMode"
        property bool enabled: false
    }

    IpcHandler {
        target: "gamemode"
        function toggle(): string {
            root.toggle();
            return state();
        }
        function state(): string {
            return root.enabled ? "on" : "off";
        }
    }
}
