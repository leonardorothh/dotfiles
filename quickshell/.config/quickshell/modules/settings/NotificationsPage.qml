import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/NotifPolicy.js" as Policy

// Settings > Notifications. Popups, Do Not Disturb with a schedule, games
// and fullscreen, per-app rules and the system alerts. Everything applies at
// once; values live in Settings.notifications, the rules in
// services/NotifPolicy.js.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property var store: Settings.notifications
    readonly property var appNames: Object.keys(store.apps ?? {}).sort((a, b) => a.localeCompare(b))
    readonly property var modes: [
        {
            value: "allow",
            label: I18n.tr("Allow")
        },
        {
            value: "history",
            label: I18n.tr("History only")
        },
        {
            value: "block",
            label: I18n.tr("Block")
        }
    ]

    function addGameClass(text) {
        const c = text.trim();
        const list = Array.from(store.gameClasses ?? []);
        if (!c || list.some(x => x.toLowerCase() === c.toLowerCase()))
            return false;
        store.gameClasses = list.concat([c]);
        return true;
    }
    function removeGameClass(c) {
        store.gameClasses = Array.from(store.gameClasses ?? []).filter(x => x !== c);
    }
    function toggleDay(day) {
        const days = Array.from(store.scheduleDays ?? []);
        Notifs.setSchedule("days", days.includes(day) ? days.filter(d => d !== day) : days.concat([day]).sort());
    }

    // A "HH:MM" field: applied on Enter or focus loss, only when valid.
    component TimeField: TextField {
        id: field
        property string key: ""
        property string saved: ""

        function commit() {
            const m = Policy.parseTime(text);
            if (m < 0)
                return false;
            const t = String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
            text = t;
            if (t !== saved)
                Notifs.setSchedule(key, t);
            return true;
        }

        implicitWidth: 90
        placeholder: "HH:MM"
        valid: Policy.parseTime(text) >= 0
        Component.onCompleted: text = saved
        onSavedChanged: text = saved
        onAccepted: commit()
        onInputFocusChanged: if (!inputFocus && !commit())
            text = saved
    }

    // A row with a dropdown of numbers for one setting (0 = off).
    component ChoiceRow: SettingRow {
        id: row
        property string settingsKey: ""
        property var choices: []
        property string unit: ""

        function labelFor(v) {
            return v === 0 ? I18n.tr("Off") : v + " " + unit;
        }

        control: Dropdown {
            width: 120
            model: row.choices.map(v => row.labelFor(v))
            current: row.labelFor(root.store[row.settingsKey])
            onSelected: l => root.store[row.settingsKey] = row.choices.find(v => row.labelFor(v) === l)
        }
    }

    component SwitchRow: SettingRow {
        id: row
        property string settingsKey: ""

        control: Toggle {
            checked: root.store[row.settingsKey]
            onToggled: root.store[row.settingsKey] = !checked
        }
    }

    // --- General ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("General")

        SwitchRow {
            label: I18n.tr("Show notification popups")
            description: I18n.tr("Off: notifications only go to the history")
            settingsKey: "enabled"
        }
        SwitchRow {
            label: I18n.tr("Popup when the track changes")
            description: I18n.tr("Hidden by Do Not Disturb and, if set below, during games")
            settingsKey: "trackPopups"
        }
        SwitchRow {
            label: I18n.tr("Notification animations")
            settingsKey: "animations"
        }
    }

    // --- Do Not Disturb ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Do Not Disturb")

        SettingRow {
            label: I18n.tr("Do Not Disturb")
            description: I18n.tr("Critical notifications and priority apps still pop up")
            control: Toggle {
                checked: Notifs.dnd
                onToggled: Notifs.toggleDnd()
            }
        }
        SettingRow {
            label: I18n.tr("Schedule")
            description: root.store.scheduleEnabled ? I18n.tr("A manual change holds until the next start or end") : I18n.tr("Turn Do Not Disturb on at set times")
            control: Toggle {
                checked: root.store.scheduleEnabled
                onToggled: Notifs.setSchedule("enabled", !checked)
            }
        }
        SettingRow {
            visible: root.store.scheduleEnabled
            label: I18n.tr("From")
            control: TimeField {
                key: "start"
                saved: root.store.scheduleStart
            }
        }
        SettingRow {
            visible: root.store.scheduleEnabled
            label: I18n.tr("To")
            description: Policy.parseTime(root.store.scheduleEnd) < Policy.parseTime(root.store.scheduleStart) ? I18n.tr("Ends on the next day") : ""
            control: TimeField {
                key: "end"
                saved: root.store.scheduleEnd
            }
        }
        SettingRow {
            visible: root.store.scheduleEnabled
            label: I18n.tr("Days")
            control: Row {
                spacing: Appearance.spacing.xs

                Repeater {
                    model: ["S", "M", "T", "W", "T", "F", "S"]

                    PillButton {
                        required property string modelData
                        required property int index
                        implicitWidth: 32
                        text: modelData
                        highlighted: Array.from(root.store.scheduleDays ?? []).includes(index)
                        onClicked: root.toggleDay(index)
                    }
                }
            }
        }
    }

    // --- Games and fullscreen ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Games and fullscreen")

        SwitchRow {
            label: I18n.tr("Hide popups during games")
            description: I18n.tr("Steam games and the window classes below")
            settingsKey: "hideInGames"
        }
        SettingRow {
            label: I18n.tr("Other games")
            description: I18n.tr("Add a game by its window class")
            control: Row {
                spacing: Appearance.spacing.sm

                TextField {
                    id: classField
                    implicitWidth: 200
                    placeholder: I18n.tr("Window class")
                    onAccepted: if (root.addGameClass(text))
                        text = ""
                }
                PillButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Add")
                    enabled: classField.text.trim() !== ""
                    onClicked: if (root.addGameClass(classField.text))
                        classField.text = ""
                }
            }
            below: Column {
                width: parent.width
                spacing: 2

                StyledText {
                    width: parent.width
                    text: I18n.tr("With the game open, run this and copy its class:")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                // A TextEdit so the command can be selected and copied.
                TextEdit {
                    width: parent.width
                    readOnly: true
                    selectByMouse: true
                    text: "hyprctl clients -j | grep '\"class\"'"
                    color: Colors.foreground
                    selectionColor: Colors.alpha(Colors.primary, 0.4)
                    selectedTextColor: Colors.foreground
                    font.family: Appearance.font.mono
                    font.pixelSize: Appearance.font.size.small
                }
            }
        }
        Repeater {
            model: Array.from(root.store.gameClasses ?? [])

            SettingRow {
                id: gameRow
                required property string modelData
                label: modelData
                control: IconButton {
                    icon: "\u{f0156}" // close
                    color: Colors.foregroundMuted
                    onClicked: root.removeGameClass(gameRow.modelData)
                }
            }
        }
        SwitchRow {
            label: I18n.tr("Show popups over fullscreen windows")
            description: I18n.tr("Critical notifications and priority apps always do")
            settingsKey: "showOverFullscreen"
        }
    }

    // --- Apps ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Apps")

        SettingRow {
            visible: root.appNames.length === 0
            label: I18n.tr("No apps yet")
            description: I18n.tr("Apps appear here after their first notification")
        }
        Repeater {
            model: root.appNames

            SettingRow {
                id: appRow
                required property string modelData
                readonly property var entry: root.store.apps?.[modelData]
                readonly property var rule: Policy.appRule(root.store.apps, modelData)

                label: modelData
                control: Row {
                    spacing: Appearance.spacing.sm

                    AppIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 22
                        source: appRow.entry?.icon ?? ""
                    }
                    Dropdown {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 140
                        model: root.modes.map(m => m.label)
                        current: root.modes.find(m => m.value === appRow.rule.mode).label
                        onSelected: l => Notifs.setApp(appRow.modelData, "mode", root.modes.find(m => m.label === l).value)
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Priority")
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                    }
                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: appRow.rule.priority
                        // Only apps that are allowed can break through.
                        enabled: appRow.rule.mode === "allow"
                        onToggled: Notifs.setApp(appRow.modelData, "priority", !checked)
                    }
                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "\u{f0156}" // close
                        color: Colors.foregroundMuted
                        onClicked: Notifs.removeApp(appRow.modelData)
                    }
                }
            }
        }
    }

    // --- System alerts ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("System alerts")

        SwitchRow {
            visible: Power.hasBattery
            label: I18n.tr("Charger plugged or unplugged")
            settingsKey: "chargerAlerts"
        }
        SwitchRow {
            label: I18n.tr("Crashes and out of memory")
            description: I18n.tr("Say when a program stops on its own")
            settingsKey: "crashAlerts"
        }
        ChoiceRow {
            visible: Power.hasBattery
            label: I18n.tr("Low battery at")
            settingsKey: "batteryLow"
            choices: [0, 10, 15, 20, 25, 30]
            unit: "%"
        }
        ChoiceRow {
            visible: Power.hasBattery
            label: I18n.tr("Critical battery at")
            settingsKey: "batteryCritical"
            choices: [0, 3, 5, 8, 10]
            unit: "%"
        }
        ChoiceRow {
            label: I18n.tr("Warn before lock and screen off")
            description: I18n.tr("System alerts ignore the settings above")
            settingsKey: "idleWarningSeconds"
            choices: [0, 15, 30, 60]
            unit: "s"
        }
    }
}
