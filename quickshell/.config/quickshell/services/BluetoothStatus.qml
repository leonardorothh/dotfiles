pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Bluetooth adapter power and connected devices (BlueZ).
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false

    readonly property var connected: Bluetooth.devices.values.filter(d => d.connected)
    readonly property string deviceName: connected.length > 0 ? (connected[0].name || connected[0].deviceName) : ""

    readonly property string icon: !enabled ? "\u{f00b2}" : (connected.length > 0 ? "\u{f00b1}" : "\u{f00af}")
    readonly property string status: {
        if (!available)
            return "No adapter";
        if (!enabled)
            return "Off";
        if (connected.length > 1)
            return deviceName + " +" + (connected.length - 1);
        return deviceName || "On";
    }

    function toggle() {
        if (adapter)
            adapter.enabled = !adapter.enabled;
    }
}
