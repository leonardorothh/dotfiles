pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Warm screen filter through hyprsunset. The shell owns the hyprsunset
// process: enabling starts it, disabling stops it (hyprsunset restores the
// normal gamma when it exits). The temperature is a user setting
// (Settings.displays.nightLightKelvin); a change while on goes to the
// running hyprsunset through its IPC (`hyprctl hyprsunset temperature`).
Singleton {
    id: root

    property bool enabled: false
    property bool available: false
    readonly property int kelvin: Settings.displays.nightLightKelvin

    function toggle() {
        if (available)
            enabled = !enabled;
    }

    // Show a temperature without saving it (slider drag in Settings).
    function preview(k) {
        if (sunset.running) {
            ipc.command = ["hyprctl", "hyprsunset", "temperature", String(Math.round(k))];
            ipc.running = true;
        }
    }

    onKelvinChanged: preview(kelvin)

    Process {
        id: ipc
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok")
                console.warn("NightLight: hyprctl hyprsunset:", text.trim())
        }
    }

    // Is hyprsunset installed?
    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset"]
        onExited: exitCode => root.available = exitCode === 0
    }

    Process {
        id: sunset
        running: root.enabled && root.available
        // setpriv: ends with the shell, even when it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "--", "hyprsunset", "-t", String(root.kelvin)]
        onExited: exitCode => {
            // Exited on its own (crash, another instance): reflect it.
            if (root.enabled && exitCode !== 0) {
                console.warn("NightLight: hyprsunset exited with", exitCode);
                root.enabled = false;
                OsdMessage.show("\u{f1a4d}", I18n.tr("Night light failed")); // lightbulb-night-outline
            }
        }
    }

    // qs ipc call nightlight toggle | state. toggle is the keybind, so it
    // says what changed in the island.
    IpcHandler {
        target: "nightlight"
        function toggle(): string {
            if (!root.available) {
                OsdMessage.show("\u{f1a4d}", I18n.tr("Install hyprsunset"));
                return "unavailable";
            }
            root.toggle();
            OsdMessage.show(root.enabled ? "\u{f1a4c}" : "\u{f1a4d}", root.enabled ? I18n.tr("Night light on") : I18n.tr("Night light off")); // lightbulb-night / -outline
            return state();
        }
        function state(): string {
            return root.available ? (root.enabled ? "on" : "off") : "unavailable";
        }
    }
}
