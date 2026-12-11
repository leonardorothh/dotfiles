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

    readonly property var minuteOptions: [0, 1, 2, 2.5, 3, 4, 5, 10, 15, 30, 60]
    readonly property var actions: [
        {
            value: "none",
            label: I18n.tr("Do nothing")
        },
        {
            value: "lock",
            label: I18n.tr("Lock")
        },
        {
            value: "screenoff",
            label: I18n.tr("Turn off screen")
        },
        {
            value: "suspend",
            label: I18n.tr("Suspend")
        },
        {
            value: "poweroff",
            label: I18n.tr("Power off")
        }
    ]

    function minutesLabel(m) {
        return m === 0 ? I18n.tr("Never") : (m === 1 ? I18n.tr("1 minute") : I18n.tr("%1 minutes").arg(Number.isInteger(m) ? m : Number(m).toLocaleString(I18n.locale, "f", 1)));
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
        title: I18n.tr("Battery")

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
            label: I18n.tr("Last 24 hours")
            description: I18n.tr("Green while charging")
            below: BatteryHistory {
                width: parent.width
            }
        }
        SettingRow {
            visible: Power.health >= 0
            label: I18n.tr("Health")
            description: I18n.tr("Capacity compared with a new battery")
            valueText: Math.round(Power.health) + " %"
        }
        SettingRow {
            visible: Power.cycles >= 0
            label: I18n.tr("Charge cycles")
            valueText: String(Power.cycles)
        }
    }

    // --- Profile ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Power profile")

        SettingRow {
            label: I18n.tr("Profile")
            description: I18n.tr("Saver lowers performance to last longer")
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
        title: I18n.tr("When idle")

        MinutesRow {
            label: I18n.tr("Screensaver")
            settingsKey: "screensaverMinutes"
        }
        MinutesRow {
            label: I18n.tr("Lock screen")
            settingsKey: "lockMinutes"
        }
        MinutesRow {
            label: I18n.tr("Turn off screen")
            settingsKey: "screenOffMinutes"
        }
        MinutesRow {
            label: I18n.tr("Suspend")
            description: I18n.tr("Idle timers pause while a video plays")
            settingsKey: "suspendMinutes"
        }
    }

    // --- Lid and power button ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Lid and power button")

        ActionRow {
            label: I18n.tr("Close the lid on battery")
            settingsKey: "lidBattery"
        }
        ActionRow {
            label: I18n.tr("Close the lid on AC")
            settingsKey: "lidAc"
        }
        ActionRow {
            label: I18n.tr("Press the power button")
            settingsKey: "powerButton"
        }
    }

    // --- Brightness ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Brightness")

        SettingRow {
            visible: Brightness.hasLightSensor
            label: I18n.tr("Automatic brightness")
            description: I18n.tr("Follows the ambient light")
            control: Toggle {
                checked: Settings.power.autoBrightness
                onToggled: Settings.power.autoBrightness = !checked
            }
        }
        SettingRow {
            visible: !Brightness.hasLightSensor
            label: I18n.tr("Dim before screen off")
            description: I18n.tr("This computer has no light sensor")
            control: Dropdown {
                width: 160
                model: root.minuteOptions.map(root.minutesLabel)
                current: root.minutesLabel(Settings.power.dimMinutes)
                onSelected: v => Settings.power.dimMinutes = root.minuteOptions.find(m => root.minutesLabel(m) === v)
            }
        }
        SettingRow {
            visible: !Brightness.hasLightSensor && Settings.power.dimMinutes > 0
            label: I18n.tr("Dimmed brightness")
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
