pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// Wi-Fi state through NetworkManager (Quickshell.Networking).
Singleton {
    id: root

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiAvailable: Networking.wifiHardwareEnabled

    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null

    readonly property var activeWifi: wifiDevice?.networks.values.find(n => n.connected) ?? null
    readonly property string ssid: activeWifi?.name ?? ""
    readonly property real signal: activeWifi?.signalStrength ?? 0 // 0..1
    readonly property bool wired: wiredDevice?.connected ?? false

    readonly property string icon: {
        if (!wifiEnabled)
            return "\u{f05aa}"; // wifi-off
        if (!activeWifi)
            return "\u{f092e}"; // wifi-strength-off
        if (signal > 0.75)
            return "\u{f0928}";
        if (signal > 0.5)
            return "\u{f0925}";
        if (signal > 0.25)
            return "\u{f0922}";
        return "\u{f091f}";
    }

    readonly property string status: !wifiEnabled ? "Off" : (ssid || (wired ? "Wired" : "Not connected"))

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }
}
