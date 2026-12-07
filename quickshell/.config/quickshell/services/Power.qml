pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Battery (UPower display device) and power profile (power-profiles-daemon).
Singleton {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real percentage: battery?.percentage ?? 0 // 0..1
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.PendingCharge
    readonly property bool full: battery?.state === UPowerDeviceState.FullyCharged
    // Not named `onBattery`: next to `battery`, QML reads `onBattery:` as a
    // handler of that property and the value stays false.
    readonly property bool unplugged: UPower.onBattery

    // Battery health in percent of the design capacity (-1 unknown) and
    // charge cycles (-1 unknown, read from sysfs).
    // The display device is virtual: health and the sysfs name come from
    // the real battery.
    readonly property var realBattery: UPower.devices.values.find(d => d.isLaptopBattery && d.nativePath) ?? null
    readonly property real health: (realBattery?.healthSupported ?? false) ? realBattery.healthPercentage : -1
    readonly property int cycles: _cycles

    property int _cycles: -1
    FileView {
        path: root.realBattery?.nativePath ? "/sys/class/power_supply/" + root.realBattery.nativePath + "/cycle_count" : ""
        printErrors: false
        onLoaded: root._cycles = parseInt(text()) || 0
        onLoadFailed: root._cycles = -1
    }

    readonly property string batteryIcon: {
        if (charging)
            return "\u{f0084}"; // battery-charging
        const level = Math.round(percentage * 10);
        if (level >= 10 || full)
            return "\u{f0079}";
        if (level <= 0)
            return "\u{f008e}"; // outline
        return String.fromCodePoint(0xf007a + level - 1); // battery-10 .. battery-90
    }

    function _duration(seconds) {
        if (!seconds || seconds <= 0)
            return "";
        const h = Math.floor(seconds / 3600);
        const m = Math.round((seconds % 3600) / 60);
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }

    // Time to full / to empty as text, "" when unknown.
    readonly property string timeToFullText: _duration(battery?.timeToFull)
    readonly property string timeToEmptyText: _duration(battery?.timeToEmpty)

    readonly property string batteryStatus: {
        if (full)
            return I18n.tr("Full");
        if (charging) {
            const t = _duration(battery?.timeToFull);
            return t ? I18n.tr("Full in %1").arg(t) : I18n.tr("Charging");
        }
        const t = _duration(battery?.timeToEmpty);
        return t ? I18n.tr("%1 left").arg(t) : I18n.tr("On battery");
    }

    // Profiles in display order. `available` hides Performance on machines
    // without it.
    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: I18n.tr("Saver"),
            icon: "\u{f032a}" // leaf
        },
        {
            value: PowerProfile.Balanced,
            label: I18n.tr("Balanced"),
            icon: "\u{f05d1}" // scale-balance
        },
        {
            value: PowerProfile.Performance,
            label: I18n.tr("Performance"),
            icon: "\u{f04c5}" // speedometer
        }
    ].filter(p => p.value !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    readonly property int profile: PowerProfiles.profile

    function setProfile(p) {
        PowerProfiles.profile = p;
    }
}
