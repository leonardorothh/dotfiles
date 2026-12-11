import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/DateTimeLogic.js" as Logic

// Settings > Date & Time: time zone, automatic time, the clock the shell
// shows and the regional formats other apps use. System changes go through
// services/DateTime.qml (polkit prompts in the island).
Column {
    id: root

    spacing: Appearance.spacing.xl

    Component.onCompleted: {
        DateTime.refresh();
        DateTime.refreshLists();
    }

    // "pt_BR.UTF-8" -> "pt_BR · português (Brasil)".
    function regionLabel(name) {
        const l = Qt.locale(name.replace(/\.UTF-8$/, ""));
        return name.replace(/\.UTF-8$/, "") + " · " + l.nativeLanguageName + " (" + l.nativeCountryName + ")";
    }
    readonly property string sameLabel: I18n.tr("Same as language")
    readonly property var regionNames: DateTime.supported
    readonly property var regionLabels: [sameLabel].concat(regionNames.map(regionLabel))
    readonly property string regionCurrent: DateTime.region === "" ? sameLabel : regionLabel(DateTime.region)

    // The region's own sample of a date, a number and an amount.
    readonly property var sampleLocale: DateTime.region === "" ? Qt.locale() : Qt.locale(DateTime.region.replace(/\.UTF-8$/, ""))
    readonly property string sample: Time.now.toLocaleDateString(sampleLocale, Locale.ShortFormat) + "   " + Number(1234567.89).toLocaleString(sampleLocale, "f", 2) + "   " + Number(1234.5).toLocaleCurrencyString(sampleLocale)

    function shortDateLabel(fmt) {
        return Time.now.toLocaleString(I18n.locale, fmt);
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Time zone")

        SettingRow {
            label: I18n.tr("Time zone")
            description: DateTime.offset !== "" ? DateTime.offset : ""
            control: Dropdown {
                width: 240
                popupHeight: 320
                searchable: true
                model: DateTime.zones.map(Logic.zoneLabel)
                current: Logic.zoneLabel(DateTime.zone)
                enabled: !DateTime.busy
                onSelected: value => DateTime.setZone(Logic.zoneName(value))
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Date and time")

        SettingRow {
            label: I18n.tr("Set time automatically")
            description: !DateTime.ntpAvailable ? I18n.tr("No time service on this system") : (DateTime.ntp ? (DateTime.synced ? I18n.tr("Synchronized") : I18n.tr("Not synchronized yet")) : I18n.tr("Off: set the time by hand"))
            enabled: DateTime.ntpAvailable && !DateTime.busy
            control: Toggle {
                checked: DateTime.ntp
                onToggled: DateTime.setNtp(!checked)
            }
        }
        SettingRow {
            visible: !DateTime.ntp
            // The fields start from the current time each time the row appears.
            onVisibleChanged: {
                if (visible) {
                    dateField.text = Qt.formatDate(Time.now, "yyyy-MM-dd");
                    timeField.text = Qt.formatTime(Time.now, "HH:mm");
                }
            }
            // A hidden row takes no space.
            height: visible ? implicitHeight : 0
            label: I18n.tr("Set by hand")
            description: I18n.tr("Date as 2026-12-06, time as 23:08 or 23:08:30")
            enabled: !DateTime.busy
            control: Row {
                spacing: Appearance.spacing.sm

                TextField {
                    id: dateField
                    width: 110
                    placeholder: "YYYY-MM-DD"
                    Component.onCompleted: text = Qt.formatDate(Time.now, "yyyy-MM-dd")
                }
                TextField {
                    id: timeField
                    width: 80
                    placeholder: "HH:MM"
                    Component.onCompleted: text = Qt.formatTime(Time.now, "HH:mm")
                }
                PillButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Set")
                    enabled: Logic.dateTimeText(dateField.text, timeField.text) !== ""
                    onClicked: {
                        dateField.unfocus();
                        timeField.unfocus();
                        DateTime.setTime(dateField.text, timeField.text);
                    }
                }
            }
        }
        SettingRow {
            visible: DateTime.lastError !== ""
            height: visible ? implicitHeight : 0
            icon: "\u{f0026}" // alert
            iconColor: Colors.red
            label: I18n.tr("Could not change it")
            description: DateTime.lastError
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Clock")

        SettingRow {
            label: I18n.tr("24-hour clock")
            description: I18n.tr("Bar, control center and lock screen")
            control: Toggle {
                checked: Settings.datetime.clock24h
                onToggled: Settings.datetime.clock24h = !checked
            }
        }
        SettingRow {
            label: I18n.tr("Date in the bar")
            description: I18n.tr("Shown when Date is on under Bar & Dock")
            control: Dropdown {
                width: 140
                searchable: false
                model: Logic.shortDates.map(root.shortDateLabel)
                current: root.shortDateLabel(Logic.validShortDate(Settings.datetime.shortDate))
                onSelected: value => Settings.datetime.shortDate = Logic.shortDates[model.indexOf(value)]
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("World clock")

        Repeater {
            model: WorldClock.entries

            SettingRow {
                required property var modelData
                icon: "\u{f0150}" // clock-outline
                label: modelData.city
                description: modelData.day > 0 ? I18n.tr("Tomorrow") : modelData.day < 0 ? I18n.tr("Yesterday") : I18n.tr("Today")
                control: Row {
                    spacing: Appearance.spacing.md
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.time
                        font.weight: Appearance.font.weight.semibold
                        font.features: ({
                                "tnum": 1
                            })
                    }
                    IconButton {
                        icon: "\u{f0156}" // close
                        onClicked: WorldClock.remove(modelData.zone)
                    }
                }
            }
        }
        SettingRow {
            label: I18n.tr("Add a city")
            description: I18n.tr("The first three also show in the dashboard")
            control: Dropdown {
                width: 240
                popupHeight: 320
                searchable: true
                model: DateTime.zones.map(Logic.zoneLabel)
                current: I18n.tr("Choose…")
                onSelected: value => WorldClock.add(Logic.zoneName(value))
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Regional formats")

        SettingRow {
            label: I18n.tr("Region")
            description: I18n.tr("Dates, numbers, currency and units in other apps")
            enabled: !DateTime.busy
            control: Dropdown {
                width: 280
                popupHeight: 320
                searchable: true
                model: root.regionLabels
                current: root.regionCurrent
                onSelected: value => DateTime.setRegion(value === root.sameLabel ? "" : root.regionNames[model.indexOf(value) - 1])
            }
        }
        SettingRow {
            label: I18n.tr("Example")
            description: root.sample
        }
        SettingRow {
            label: DateTime.busy ? I18n.tr("Generating the region…") : I18n.tr("Takes effect after the next login")
            description: DateTime.busy ? I18n.tr("Needs your password once for a new region") : I18n.tr("Apps opened later read the new formats")
        }
    }
}
