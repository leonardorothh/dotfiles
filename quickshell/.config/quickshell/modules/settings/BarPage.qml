import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/BarLogic.js" as Logic

// Settings > Bar & Dock. Style, content and workspace dots of the bar,
// previewed live through the BarSettings draft (kept only on Save).
Column {
    id: root

    spacing: Appearance.spacing.xl

    // A switch bound to one key of the draft.
    component SwitchRow: SettingRow {
        id: row
        property string key: ""

        control: Toggle {
            checked: BarSettings[row.key]
            onToggled: BarSettings.set(row.key, !checked)
        }
    }

    // A slider bound to one numeric key of the draft.
    component SliderSetting: SettingRow {
        id: row
        property string key: ""
        property real from: 0
        property real to: 1
        property real step: 1
        property var format: v => v + " px"

        valueText: format(slider.shown)
        below: StepSlider {
            id: slider
            width: parent.width
            from: row.from
            to: row.to
            stepSize: row.step
            value: BarSettings[row.key]
            onMoved: v => BarSettings.set(row.key, v)
            onCommitted: v => BarSettings.set(row.key, v)
        }
    }

    // A content item of the bar. The last one on cannot be turned off.
    component ContentRow: SettingRow {
        id: content
        property string key: ""
        property string hint: ""
        readonly property var on: Logic.enabledContent(BarSettings, Power.hasBattery)
        readonly property bool last: on.length === 1 && on[0] === key

        description: last ? "The bar needs at least one item" : hint
        control: Toggle {
            checked: content.on.includes(content.key)
            enabled: !content.last
            onToggled: BarSettings.set(content.key, !checked)
        }
    }

    SettingsCard {
        width: parent.width
        title: "Style"

        SwitchRow {
            label: "Notch mode"
            description: "Attach the bar to the top edge of the screen"
            key: "notch"
        }
        SliderSetting {
            label: "Top gap"
            description: "Space above the floating bar"
            enabled: !BarSettings.notch
            key: "topGap"
            from: 0
            to: 16
        }
        SliderSetting {
            label: "Height"
            key: "height"
            from: 24
            to: 44
        }
        SliderSetting {
            label: "Side padding"
            key: "padding"
            from: 8
            to: 32
        }
        SwitchRow {
            label: "Own opacity"
            description: BarSettings.notch ? "A notch is always opaque" : "Off follows the panel opacity in Appearance"
            enabled: !BarSettings.notch
            key: "customOpacity"
        }
        SliderSetting {
            label: "Bar opacity"
            enabled: !BarSettings.notch && BarSettings.customOpacity
            key: "opacity"
            from: 0.3
            to: 1
            step: 0.05
            format: v => Math.round(v * 100) + " %"
        }
    }

    SettingsCard {
        width: parent.width
        title: "Content"

        ContentRow {
            label: "Temperature"
            key: "showWeather"
        }
        ContentRow {
            label: "Date"
            key: "showDate"
        }
        ContentRow {
            label: "Time"
            key: "showTime"
        }
        SwitchRow {
            label: "24-hour clock"
            description: "Bar, control center and lock screen"
            key: "clock24h"
        }
        ContentRow {
            visible: Power.hasBattery
            // A hidden row takes no space.
            height: visible ? implicitHeight : 0
            label: "Battery"
            hint: "Charge level, red when low"
            key: "showBattery"
        }
    }

    SettingsCard {
        width: parent.width
        title: "Workspaces"

        ContentRow {
            label: "Dots in the bar"
            hint: "Click a dot to switch workspace"
            key: "pillWorkspaces"
        }
        SliderSetting {
            label: "Minimum dots"
            key: "workspaceMin"
            from: 1
            to: 10
            format: v => String(v)
        }
    }

    SettingsCard {
        width: parent.width
        title: "Dock"

        SettingRow {
            label: "Dock"
            description: "The dock comes in a later module"
            enabled: false
        }
    }

    PillButton {
        anchors.right: parent.right
        text: "Reset to defaults"
        icon: "\u{f0450}" // restore
        onClicked: BarSettings.resetDefaults()
    }
}
