import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Power & battery. Battery state, power profile, idle timeouts,
// what the lid and the power button do (run by the shell, see
// services/PowerButtons.qml) and either automatic brightness (machines with
// an ambient light sensor) or dimming before the screen turns off.
// Everything applies at once; values live in Settings.idle / Settings.power.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property var minuteOptions: [0, 1, 2, 3, 4, 5, 10, 15, 30, 60]
    readonly property var actions: [
        {
            value: "none",
            label: "Do nothing"
        },
        {
            value: "lock",
            label: "Lock"
        },
        {
            value: "screenoff",
            label: "Turn off screen"
        },
        {
            value: "suspend",
            label: "Suspend"
        },
        {
            value: "poweroff",
            label: "Power off"
        }
    ]

    function minutesLabel(m) {
        return m === 0 ? "Never" : (m === 1 ? "1 minute" : m + " minutes");
    }
    function actionLabel(v) {
        return actions.find(a => a.value === v)?.label ?? v;
    }
    function actionValue(label) {
        return actions.find(a => a.label === label)?.value ?? "none";
    }

    // Timeout row: a dropdown of minute choices bound to one setting.
    component MinutesRow: SettingRow {
        id: row
        property string settingsKey: ""
        property var group: Settings.idle

        control: Dropdown {
            width: 160
            model: root.minuteOptions.map(root.minutesLabel)
            current: root.minutesLabel(row.group[row.settingsKey])
            onSelected: v => row.group[row.settingsKey] = root.minuteOptions.find(m => root.minutesLabel(m) === v)
        }
    }

    component ActionRow: SettingRow {
        id: row
        property string settingsKey: ""

        control: Dropdown {
            width: 160
            model: root.actions.map(a => a.label)
            current: root.actionLabel(Settings.power[row.settingsKey])
            onSelected: v => Settings.power[row.settingsKey] = root.actionValue(v)
        }
    }

    // --- Battery ---
    SettingsCard {
        visible: Power.hasBattery
        width: parent.width
        title: "Battery"

        SettingRow {
            label: Math.round(Power.percentage * 100) + " %"
            description: Power.batteryStatus
            below: ProgressLine {
                width: parent.width
                value: Power.percentage
                thickness: 6
            }
        }
        SettingRow {
            visible: Power.health >= 0
            label: "Health"
            description: "Capacity compared with a new battery"
            valueText: Math.round(Power.health) + " %"
        }
        SettingRow {
            visible: Power.cycles >= 0
            label: "Charge cycles"
            valueText: String(Power.cycles)
        }
    }

    // --- Profile ---
    SettingsCard {
        width: parent.width
        title: "Power profile"

        SettingRow {
            label: "Profile"
            description: "Saver lowers performance to last longer"
            control: Segmented {
                options: Power.profiles.map(p => ({
                            value: String(p.value),
                            label: p.label
                        }))
                current: String(Power.profile)
                onSelected: v => Power.setProfile(parseInt(v))
            }
        }
    }

    // --- Idle ---
    SettingsCard {
        width: parent.width
        title: "When idle"

        MinutesRow {
            label: "Lock screen"
            settingsKey: "lockMinutes"
        }
        MinutesRow {
            label: "Turn off screen"
            settingsKey: "screenOffMinutes"
        }
        MinutesRow {
            label: "Suspend"
            description: "Idle timers pause while a video plays"
            settingsKey: "suspendMinutes"
        }
    }

    // --- Lid and power button ---
    SettingsCard {
        width: parent.width
        title: "Lid and power button"

        ActionRow {
            label: "Close the lid on battery"
            settingsKey: "lidBattery"
        }
        ActionRow {
            label: "Close the lid on AC"
            settingsKey: "lidAc"
        }
        ActionRow {
            label: "Press the power button"
            settingsKey: "powerButton"
        }
    }

    // --- Brightness ---
    SettingsCard {
        width: parent.width
        title: "Brightness"

        SettingRow {
            visible: Brightness.hasLightSensor
            label: "Automatic brightness"
            description: "Follows the ambient light"
            control: Toggle {
                checked: Settings.power.autoBrightness
                onToggled: Settings.power.autoBrightness = !checked
            }
        }
        SettingRow {
            visible: !Brightness.hasLightSensor
            label: "Dim before screen off"
            description: "This computer has no light sensor"
            control: Dropdown {
                width: 160
                model: root.minuteOptions.map(root.minutesLabel)
                current: root.minutesLabel(Settings.power.dimMinutes)
                onSelected: v => Settings.power.dimMinutes = root.minuteOptions.find(m => root.minutesLabel(m) === v)
            }
        }
        SettingRow {
            visible: !Brightness.hasLightSensor && Settings.power.dimMinutes > 0
            label: "Dimmed brightness"
            valueText: dimSlider.shown + " %"
            below: StepSlider {
                id: dimSlider
                width: parent.width
                from: 5
                to: 60
                stepSize: 5
                value: Settings.power.dimPercent
                onCommitted: v => Settings.power.dimPercent = Math.round(v)
            }
        }
    }
}
