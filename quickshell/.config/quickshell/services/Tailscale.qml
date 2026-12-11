pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Whether Tailscale is up, for the bar's optional icon: read from the
// interface's address, only while that icon is wanted.
Singleton {
    id: root

    readonly property bool wanted: BarSettings.showTailscale ?? false
    property bool connected: false

    onWantedChanged: if (!wanted)
        connected = false

    Timer {
        interval: 10000
        running: root.wanted
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    Process {
        id: probe
        command: ["sh", "-c", "ip -4 -o addr show tailscale0 2>/dev/null | grep -q inet"]
        onExited: code => root.connected = root.wanted && code === 0
    }
}
