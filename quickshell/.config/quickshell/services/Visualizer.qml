pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Audio spectrum from cava (raw output), for the pill equalizer.
// cava runs only while music plays and the visualizer is on (Settings > Bar
// & Dock), so it costs nothing otherwise.
// `available` stays false if cava is missing or exits, and the
// equalizer hides itself.
Singleton {
    id: root

    readonly property int bars: 5
    // One value per bar, 0..1.
    property var values: Array(bars).fill(0)
    property bool available: false

    readonly property bool wanted: Media.isPlaying && BarSettings.visualizer

    Process {
        id: cava
        running: root.wanted
        command: ["cava", "-p", Quickshell.shellPath("assets/cava/pill.conf")]

        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                const next = [];
                for (let i = 0; i < root.bars; i++)
                    next.push(Math.min(1, (parseInt(parts[i]) || 0) / 100));
                root.values = next;
                root.available = true;
            }
        }

        onRunningChanged: {
            if (!running) {
                root.available = false;
                root.values = Array(root.bars).fill(0);
            }
        }
    }
}
