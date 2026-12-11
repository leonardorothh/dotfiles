import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Displays. The arrangement of the screens on, the settings of
// the selected screen (OutputCard) and the saved profiles: one per set of
// connected screens, re-applied when that set comes back
// (services/Displays.qml). Risky changes ask Keep / Revert in the island.
Column {
    id: root

    spacing: Appearance.spacing.xl

    property string selected: ""
    readonly property var identities: Displays.outputs.map(o => Displays.ids[o.name])
    readonly property string current: identities.includes(selected) ? selected : Displays.primary

    function setLabel(key) {
        return key.split("|").map(id => Displays.ids && Object.values(Displays.ids).includes(id) ? Displays.label(id) : id).join(" + ");
    }

    // External levels are read when the page opens (DDC is slow).
    Component.onCompleted: {
        for (const port in DdcBrightness.buses)
            DdcBrightness.read(port);
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Arrangement")

        SettingRow {
            visible: root.identities.length > 1
            label: I18n.tr("Display")
            control: Segmented {
                options: Displays.outputs.map(o => ({
                            value: Displays.ids[o.name],
                            label: o.name
                        }))
                current: root.current
                onSelected: v => root.selected = v
            }
        }
        SettingRow {
            below: ArrangementCanvas {
                width: parent.width
                selected: root.current
                onPicked: id => root.selected = id
            }
        }
        SettingRow {
            label: I18n.tr("Identify displays")
            description: I18n.tr("Show each display's name on it")
            control: PillButton {
                text: I18n.tr("Identify")
                onClicked: Displays.identify()
            }
        }
        SettingRow {
            visible: Displays.hasExternal
            label: I18n.tr("Display mode")
            description: I18n.tr("Mirror, extend, external only or laptop only (Super+P)")
            control: PillButton {
                text: I18n.tr("Choose")
                onClicked: Displays.openPopup()
            }
        }
    }

    Loader {
        width: parent.width
        active: root.current !== ""
        sourceComponent: OutputCard {
            width: root.width
            identity: root.current
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Workspaces")

        SettingRow {
            label: I18n.tr("Workspaces per display")
            description: I18n.tr("Every display has its own workspaces 1 to 10")
            control: Toggle {
                checked: Workspaces.perMonitor
                onToggled: Workspaces.setPerMonitor(!checked)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Night Light")

        SettingRow {
            label: I18n.tr("Night light")
            description: NightLight.available ? I18n.tr("Warmer colors for the evening") : I18n.tr("Install hyprsunset to use it")
            control: Toggle {
                enabled: NightLight.available
                checked: NightLight.enabled
                onToggled: NightLight.toggle()
            }
        }
        SettingRow {
            label: I18n.tr("Color temperature")
            description: I18n.tr("Lower is warmer")
            valueText: kelvinSlider.shown + " K"
            below: StepSlider {
                id: kelvinSlider
                width: parent.width
                from: Config.nightLight.minKelvin
                to: Config.nightLight.maxKelvin
                stepSize: Config.nightLight.stepKelvin
                value: Settings.displays.nightLightKelvin
                onMoved: v => NightLight.preview(v)
                onCommitted: v => Settings.displays.nightLightKelvin = Math.round(v)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Profiles")

        SettingRow {
            label: I18n.tr("Ask when a new display is connected")
            description: I18n.tr("Opens the display mode popup for a setup never seen")
            control: Toggle {
                checked: Settings.displays.popupOnUnknown
                onToggled: Settings.displays.popupOnUnknown = !checked
            }
        }
        Repeater {
            model: Object.keys(Settings.displays.profiles ?? {}).sort((a, b) => (Settings.displays.profiles[b].lastUsed ?? 0) - (Settings.displays.profiles[a].lastUsed ?? 0))

            SettingRow {
                id: profileRow
                required property string modelData
                label: root.setLabel(modelData)
                description: modelData === Displays.key ? I18n.tr("Connected now") : I18n.tr("Last used %1").arg(new Date(Settings.displays.profiles[modelData]?.lastUsed ?? 0).toLocaleDateString(Qt.locale(), Locale.ShortFormat))
                control: PillButton {
                    text: I18n.tr("Forget")
                    onClicked: Displays.forget(profileRow.modelData)
                }
            }
        }
    }
}
