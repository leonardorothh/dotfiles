pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Keeps the login screen looking like this session: copies the theme,
// accents, wallpaper, picture, language and keyboard to the greeter's folder
// (scripts/greeter-sync.sh). Does nothing when the greeter is not installed.
//
// qs ipc call greeter sync
Singleton {
    id: root

    // Everything the greeter shows; a change copies it again. The lock flag
    // is there to pick up a picture replaced under the same path.
    readonly property string key: [Wallpaper.current, Theme.path, Colors.primary, Colors.background, I18n.language, Settings.displayName, Settings.avatarPath, BarSettings.notch, Look.fontText, Look.fontSize, Look.radius, Look.scale, Settings.datetime.clock24h, JSON.stringify(Settings.input), Session.locked].join("|")

    onKeyChanged: sync()

    function sync() {
        delay.restart();
    }

    // Settings pass through mixed states while they load or are written.
    Timer {
        id: delay
        interval: 3000
        running: true
        onTriggered: {
            if (!Settings.loaded || Wallpaper.current === "" || copy.running) {
                delay.restart();
                return;
            }
            copy.command = ["sh", Quickshell.shellDir + "/scripts/greeter-sync.sh", Wallpaper.current];
            copy.running = true;
        }
    }

    Process {
        id: copy
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "")
                console.warn("GreeterSync:", text.trim())
        }
    }

    IpcHandler {
        target: "greeter"
        function sync(): void {
            root.sync();
        }
    }
}
