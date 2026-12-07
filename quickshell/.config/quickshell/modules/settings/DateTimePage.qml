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
    readonly property string sameLabel: "Same as language"
    readonly property var regionNames: DateTime.supported
    readonly property var regionLabels: [sameLabel].concat(regionNames.map(regionLabel))
    readonly property string regionCurrent: DateTime.region === "" ? sameLabel : regionLabel(DateTime.region)

    // The region's own sample of a date, a number and an amount.
    readonly property var sampleLocale: DateTime.region === "" ? Qt.locale() : Qt.locale(DateTime.region.replace(/\.UTF-8$/, ""))
    readonly property string sample: Time.now.toLocaleDateString(sampleLocale, Locale.ShortFormat) + "   " + Number(1234567.89).toLocaleString(sampleLocale, "f", 2) + "   " + Number(1234.5).toLocaleCurrencyString(sampleLocale)

    function shortDateLabel(fmt) {
        return Time.now.toLocaleString(Config.locale, fmt);
    }

    SettingsCard {
        width: parent.width
        title: "Time zone"

        SettingRow {
            label: "Time zone"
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
        title: "Date and time"

        SettingRow {
            label: "Set time automatically"
            description: !DateTime.ntpAvailable ? "No time service on this system" : (DateTime.ntp ? (DateTime.synced ? "Synchronized" : "Not synchronized yet") : "Off: set the time by hand")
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
            label: "Set by hand"
            description: "Date as 2026-12-06, time as 23:08 or 23:08:30"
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
                    text: "Set"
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
            label: "Could not change it"
            description: DateTime.lastError
        }
    }

    SettingsCard {
        width: parent.width
        title: "Clock"

        SettingRow {
            label: "24-hour clock"
            description: "Bar, control center and lock screen"
            control: Toggle {
                checked: Settings.datetime.clock24h
                onToggled: Settings.datetime.clock24h = !checked
            }
        }
        SettingRow {
            label: "Date in the bar"
            description: "Shown when Date is on under Bar & Dock"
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
        title: "Regional formats"

        SettingRow {
            label: "Region"
            description: "Dates, numbers, currency and units in other apps"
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
            label: "Example"
            description: root.sample
        }
        SettingRow {
            label: DateTime.busy ? "Generating the region…" : "Takes effect after the next login"
            description: DateTime.busy ? "Needs your password once for a new region" : "Apps opened later read the new formats"
        }
    }
}
