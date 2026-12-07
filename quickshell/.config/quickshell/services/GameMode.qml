pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Frames over looks: while on, Hyprland animations, blur and shadows and the
// shell's animations are off. Nothing is written to the settings store;
// turning it off applies the current settings again. Kept across config
// reloads, off in a new shell.
//
// Blur and shadows go through Look (it owns them), animations through the
// eval below; Appearance and WindowSettings also respect the flag. A marker
// file in $XDG_RUNTIME_DIR keeps the effects off across Hyprland reloads
// (hypr lua/lib/gamemode.lua).
//
// qs ipc call gamemode toggle | state (toggle shows an island message)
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
            const lua = 'require("lib.settings").preview("hyprland", { animations = { enabled = ' + animations + " } })";
            // The marker first, so a reload right now already sees it.
            evalProc.command = ["sh", "-c", 'if [ "$1" = true ]; then : > "$XDG_RUNTIME_DIR/rice-game-mode"; else rm -f "$XDG_RUNTIME_DIR/rice-game-mode"; fi; exec hyprctl eval "$2"', "sh", String(root.enabled), lua];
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
        // Called by the keybind, so it says what changed in the island.
        function toggle(): string {
            root.toggle();
            OsdMessage.show(root.enabled ? "\u{f0297}" : "\u{f0eb7}", root.enabled ? I18n.tr("Game mode on") : I18n.tr("Game mode off")); // gamepad-variant / -outline
            return state();
        }
        function state(): string {
            return root.enabled ? "on" : "off";
        }
    }
}
