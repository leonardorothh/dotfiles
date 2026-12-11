import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/BarLogic.js" as Logic

// Settings > Bar & Dock. Style, content and workspace dots of the bar, and
// the dock, previewed live through the BarSettings and DockSettings drafts
// (kept only on Save).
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

    // A slider bound to one numeric key of the dock draft.
    component DockSlider: SettingRow {
        id: row
        property string key: ""
        property real from: 0
        property real to: 1
        property real step: 1
        property var format: v => v + " px"

        enabled: DockSettings.enabled
        valueText: format(slider.shown)
        below: StepSlider {
            id: slider
            width: parent.width
            from: row.from
            to: row.to
            stepSize: row.step
            value: DockSettings[row.key]
            onMoved: v => DockSettings.set(row.key, v)
            onCommitted: v => DockSettings.set(row.key, v)
        }
    }

    // A content item of the bar. The last one on cannot be turned off.
    component ContentRow: SettingRow {
        id: content
        property string key: ""
        property string hint: ""
        readonly property var on: Logic.enabledContent(BarSettings, Power.hasBattery)
        readonly property bool last: on.length === 1 && on[0] === key

        description: last ? I18n.tr("The bar needs at least one item") : hint
        control: Toggle {
            checked: content.on.includes(content.key)
            enabled: !content.last
            onToggled: BarSettings.set(content.key, !checked)
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Style")

        SwitchRow {
            label: I18n.tr("Notch mode")
            description: I18n.tr("Attach the bar to the top edge of the screen")
            key: "notch"
        }
        SliderSetting {
            label: I18n.tr("Top gap")
            description: I18n.tr("Space above the floating bar")
            enabled: !BarSettings.notch
            key: "topGap"
            from: 0
            to: 16
        }
        SliderSetting {
            label: I18n.tr("Height")
            key: "height"
            from: 24
            to: 44
        }
        SliderSetting {
            label: I18n.tr("Side padding")
            key: "padding"
            from: 8
            to: 32
        }
        SwitchRow {
            label: I18n.tr("Own opacity")
            description: BarSettings.notch ? I18n.tr("Off keeps the notch opaque") : I18n.tr("Off follows the panel opacity in Appearance")
            key: "customOpacity"
        }
        SliderSetting {
            label: I18n.tr("Bar opacity")
            enabled: BarSettings.customOpacity
            key: "opacity"
            from: 0.3
            to: 1
            step: 0.05
            format: v => Math.round(v * 100) + " %"
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Content")

        ContentRow {
            label: I18n.tr("Temperature")
            hint: Weather.configured ? "" : I18n.tr("Choose a city under Weather")
            key: "showWeather"
        }
        ContentRow {
            label: I18n.tr("Date")
            key: "showDate"
        }
        ContentRow {
            label: I18n.tr("Time")
            key: "showTime"
        }
        ContentRow {
            visible: Power.hasBattery
            // A hidden row takes no space.
            height: visible ? implicitHeight : 0
            label: I18n.tr("Battery")
            hint: I18n.tr("Charge level, red when low")
            key: "showBattery"
        }
        ContentRow {
            label: I18n.tr("Tailscale")
            hint: I18n.tr("An icon while it is connected")
            key: "showTailscale"
        }
        SwitchRow {
            label: I18n.tr("Audio visualizer")
            description: I18n.tr("Equalizer in the bar while music plays")
            key: "visualizer"
        }
    }

    // Left-to-right order of the pill groups. Groups that are off keep their
    // place, dimmed, so turning one on puts it where the user left it. The
    // recording indicator, equalizer and focus timer always stay leftmost.
    SettingsCard {
        width: parent.width
        title: I18n.tr("Order")

        Repeater {
            model: Logic.cleanOrder(BarSettings.order)

            SettingRow {
                id: orderRow
                required property string modelData
                required property int index
                readonly property var info: ({
                        workspaces: { label: I18n.tr("Workspaces"), key: "pillWorkspaces" },
                        weather: { label: I18n.tr("Temperature"), key: "showWeather" },
                        date: { label: I18n.tr("Date"), key: "showDate" },
                        clock: { label: I18n.tr("Time"), key: "showTime" },
                        battery: { label: I18n.tr("Battery"), key: "showBattery" },
                        tailscale: { label: I18n.tr("Tailscale"), key: "showTailscale" }
                    })[modelData]

                label: info.label
                visible: modelData !== "battery" || Power.hasBattery
                // A hidden row takes no space.
                height: visible ? implicitHeight : 0
                opacity: BarSettings[info.key] ? 1 : 0.5
                control: Row {
                    spacing: Appearance.spacing.xs

                    IconButton {
                        icon: "\u{f0143}" // chevron-up
                        enabled: orderRow.index > 0
                        onClicked: BarSettings.set("order", Logic.moveItem(BarSettings.order, orderRow.index, -1))
                    }
                    IconButton {
                        icon: "\u{f0140}" // chevron-down
                        enabled: orderRow.index < BarSettings.order.length - 1
                        onClicked: BarSettings.set("order", Logic.moveItem(BarSettings.order, orderRow.index, 1))
                    }
                }
            }
        }
    }

    // Weather location, saved at once (it is not part of the bar draft).
    SettingsCard {
        width: parent.width
        title: I18n.tr("Weather")

        SettingRow {
            id: cityRow
            label: I18n.tr("City")
            description: Weather.configured ? Settings.weather.city + (Weather.ready ? " · " + Weather.temperatureText + " " + Weather.description : "") : I18n.tr("Not set, the temperature stays hidden")
            control: Row {
                spacing: Appearance.spacing.sm

                TextField {
                    id: cityField
                    width: 200
                    placeholder: I18n.tr("Search a city")
                    onAccepted: Weather.search(text)
                    onCanceled: {
                        text = "";
                        Weather.places = [];
                    }
                }
                PillButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.searching ? I18n.tr("Searching") : I18n.tr("Search")
                    enabled: !Weather.searching && cityField.text.trim().length >= 2
                    onClicked: Weather.search(cityField.text)
                }
                PillButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Weather.configured
                    text: I18n.tr("Clear")
                    onClicked: Weather.clearLocation()
                }
            }
            below: Column {
                width: parent.width
                spacing: 2

                StyledText {
                    visible: Weather.searchError !== ""
                    text: Weather.searchError
                    color: Colors.red
                    font.pixelSize: Appearance.font.size.small
                }

                Repeater {
                    model: Weather.places

                    Rectangle {
                        id: place
                        required property var modelData
                        width: parent.width
                        height: 30
                        radius: height / 2
                        color: hover.containsMouse ? Colors.alpha(Colors.foreground, 0.08) : "transparent"

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Appearance.spacing.md
                            width: parent.width - 2 * x
                            elide: Text.ElideRight
                            text: place.modelData.label
                        }
                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            // choose() empties `places`, which destroys this
                            // delegate: touch the field before it.
                            onClicked: {
                                const chosen = place.modelData;
                                cityField.text = "";
                                cityField.unfocus();
                                Weather.choose(chosen);
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Workspaces")

        ContentRow {
            label: I18n.tr("Dots in the bar")
            hint: I18n.tr("Click a dot to switch workspace")
            key: "pillWorkspaces"
        }
        SliderSetting {
            label: I18n.tr("Minimum dots")
            key: "workspaceMin"
            from: 1
            to: 10
            format: v => String(v)
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Dock")

        SettingRow {
            label: I18n.tr("Show dock")
            description: I18n.tr("Pinned and running apps; right click an icon to pin it")
            control: Toggle {
                checked: DockSettings.enabled
                onToggled: DockSettings.set("enabled", !checked)
            }
        }
        SettingRow {
            label: I18n.tr("Mode")
            description: DockSettings.mode === "fixed" ? I18n.tr("Always visible, windows make room") : I18n.tr("Hidden until the pointer touches the screen edge")
            enabled: DockSettings.enabled
            control: Segmented {
                options: [{
                        value: "fixed",
                        label: I18n.tr("Fixed")
                    }, {
                        value: "dynamic",
                        label: I18n.tr("Dynamic")
                    }]
                current: DockSettings.mode
                onSelected: v => DockSettings.set("mode", v)
            }
        }
        SettingRow {
            label: I18n.tr("Position")
            enabled: DockSettings.enabled
            control: Segmented {
                options: [{
                        value: "left",
                        label: I18n.tr("Left")
                    }, {
                        value: "bottom",
                        label: I18n.tr("Bottom")
                    }, {
                        value: "right",
                        label: I18n.tr("Right")
                    }]
                current: DockSettings.position
                onSelected: v => DockSettings.set("position", v)
            }
        }
        DockSlider {
            label: I18n.tr("Icon size")
            key: "iconSize"
            from: 28
            to: 56
        }
        DockSlider {
            label: I18n.tr("Distance from the edge")
            description: I18n.tr("Space between the dock and its screen edge")
            key: "edgeGap"
            from: 0
            to: 120
        }
        SettingRow {
            label: I18n.tr("Full width")
            description: DockSettings.position === "bottom" ? I18n.tr("The dock spans the whole screen width") : I18n.tr("The dock spans the whole screen height")
            enabled: DockSettings.enabled
            control: Toggle {
                checked: DockSettings.fullWidth
                onToggled: DockSettings.set("fullWidth", !checked)
            }
        }
        DockSlider {
            label: I18n.tr("Magnification")
            description: DockSettings.magnification > 1 && !Look.animations ? I18n.tr("Off while animations are off") : I18n.tr("Zoom of the icon under the pointer")
            key: "magnification"
            from: 1
            to: 2
            step: 0.1
            format: v => v.toFixed(1) + "x"
        }
        SettingRow {
            label: I18n.tr("Own opacity")
            description: I18n.tr("Off follows the panel opacity in Appearance")
            enabled: DockSettings.enabled
            control: Toggle {
                checked: DockSettings.customOpacity
                onToggled: DockSettings.set("customOpacity", !checked)
            }
        }
        DockSlider {
            label: I18n.tr("Dock opacity")
            enabled: DockSettings.enabled && DockSettings.customOpacity
            key: "opacity"
            from: 0.3
            to: 1
            step: 0.05
            format: v => Math.round(v * 100) + " %"
        }
        SettingRow {
            label: I18n.tr("All applications button")
            description: I18n.tr("Opens the launcher in the bar")
            enabled: DockSettings.enabled
            control: Toggle {
                checked: DockSettings.appsButton
                onToggled: DockSettings.set("appsButton", !checked)
            }
        }
    }

    PillButton {
        anchors.right: parent.right
        text: I18n.tr("Reset to defaults")
        icon: "\u{f0450}" // restore
        onClicked: {
            BarSettings.resetDefaults();
            DockSettings.resetDefaults();
        }
    }
}
