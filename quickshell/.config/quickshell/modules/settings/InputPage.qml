import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/KeyboardLogic.js" as Keyboard

// Settings > Keyboard & Mouse. Keyboard layouts and repeat, pointer and
// touchpad (shortcuts have their own page). Every change is a draft in
// services/Input
// (Hyprland follows it live); the window's save bar keeps or reverts it.
// A row the user changed offers "Default", which goes back to the value in
// the hand-written hypr lua/config/input.lua.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property var layouts: Input.value("layouts") ?? []
    readonly property var capsOptions: [
        {
            value: "normal",
            label: "Caps Lock"
        },
        {
            value: "ctrl",
            label: "Ctrl"
        },
        {
            value: "esc",
            label: "Esc"
        },
        {
            value: "off",
            label: I18n.tr("Nothing")
        }
    ]
    readonly property var switchOptions: [
        {
            value: "grp:alt_shift_toggle",
            label: "Alt + Shift"
        },
        {
            value: "grp:win_space_toggle",
            label: "Super + Space"
        },
        {
            value: "grp:ctrl_shift_toggle",
            label: "Ctrl + Shift"
        },
        {
            value: "grp:caps_toggle",
            label: "Caps Lock"
        },
        {
            value: "",
            label: I18n.tr("None")
        }
    ]

    function layoutLabel(l) {
        return Keyboard.label(l, Input.layoutsAvailable);
    }

    // "Default" button for rows the user changed.
    component DefaultButton: PillButton {
        property string key: ""
        visible: Input.isSet(key)
        text: I18n.tr("Default")
        onClicked: Input.resetKey(key)
    }

    component ToggleRow: SettingRow {
        id: trow
        property string key: ""
        control: Row {
            spacing: Appearance.spacing.sm
            DefaultButton {
                anchors.verticalCenter: parent.verticalCenter
                key: trow.key
            }
            Toggle {
                anchors.verticalCenter: parent.verticalCenter
                checked: !!Input.value(trow.key)
                onToggled: Input.set(trow.key, !checked)
            }
        }
    }

    component SliderRow: SettingRow {
        id: srow
        property string key: ""
        property real from: 0
        property real to: 1
        property real step: 0.1
        property string unit: ""
        property int decimals: 0
        valueText: Number(Input.value(key) ?? 0).toFixed(decimals) + unit
        control: DefaultButton {
            key: srow.key
        }
        below: StepSlider {
            width: parent.width
            from: srow.from
            to: srow.to
            stepSize: srow.step
            value: Input.value(srow.key) ?? 0
            onMoved: v => Input.set(srow.key, Math.round(v / srow.step) * srow.step)
            onCommitted: v => Input.set(srow.key, Math.round(v / srow.step) * srow.step)
        }
    }

    // --- Keyboard ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Keyboard")

        SettingRow {
            label: I18n.tr("Layouts")
            description: root.layouts.length > 1 ? I18n.tr("The highlighted one is in use; SUPER+M switches") : I18n.tr("Add another to switch between them")
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "layouts"
                }
                Dropdown {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 200
                    searchable: true
                    current: I18n.tr("Add layout")
                    model: Input.layoutsAvailable.map(l => l.description)
                    onSelected: v => {
                        const l = Input.layoutsAvailable.find(x => x.description === v);
                        if (l && !root.layouts.some(x => x.layout === l.layout && (x.variant ?? "") === l.variant))
                            Input.set("layouts", root.layouts.concat([
                                {
                                    layout: l.layout,
                                    variant: l.variant
                                }
                            ]));
                    }
                }
            }
            below: Flow {
                width: parent.width
                spacing: Appearance.spacing.xs

                Repeater {
                    model: root.layouts
                    Rectangle {
                        required property var modelData
                        required property int index
                        height: 30
                        width: chipRow.implicitWidth + Appearance.spacing.md * 2
                        radius: height / 2
                        color: Colors.surfaceContainer
                        border.width: index === 0 && root.layouts.length > 1 ? 1 : 0
                        border.color: Colors.primary

                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: Appearance.spacing.xs
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.layoutLabel(modelData)
                            }
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.layouts.length > 1
                                size: 20
                                icon: "\u{f0156}" // close
                                onClicked: Input.set("layouts", root.layouts.filter((_, i) => i !== index))
                            }
                        }
                    }
                }
            }
        }
        SettingRow {
            visible: root.layouts.length > 1
            label: I18n.tr("Switch layouts with")
            control: Dropdown {
                width: 160
                model: root.switchOptions.map(o => o.label)
                current: root.switchOptions.find(o => o.value === (Input.value("switchKeys") ?? ""))?.label ?? I18n.tr("None")
                onSelected: v => Input.set("switchKeys", root.switchOptions.find(o => o.label === v).value)
            }
        }
        SettingRow {
            label: I18n.tr("Caps Lock key acts as")
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "capsLock"
                }
                Dropdown {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 140
                    model: root.capsOptions.map(o => o.label)
                    current: root.capsOptions.find(o => o.value === (Input.value("capsLock") ?? "normal"))?.label ?? "Caps Lock"
                    onSelected: v => Input.set("capsLock", root.capsOptions.find(o => o.label === v).value)
                }
            }
        }
        SliderRow {
            label: I18n.tr("Repeat delay")
            description: I18n.tr("Time before a held key repeats")
            key: "repeatDelay"
            from: 150
            to: 1000
            step: 50
            unit: " ms"
        }
        SliderRow {
            label: I18n.tr("Repeat rate")
            key: "repeatRate"
            from: 10
            to: 60
            step: 5
            unit: " / s"
        }
        ToggleRow {
            label: I18n.tr("Num Lock on at start")
            key: "numlock"
        }
        SettingRow {
            label: I18n.tr("Try it")
            below: TextField {
                width: parent.width
                placeholder: I18n.tr("Hold a key here to feel the repeat")
            }
        }
    }

    // --- Pointer ---
    SettingsCard {
        width: parent.width
        title: I18n.tr("Mouse & pointer")

        SliderRow {
            label: I18n.tr("Pointer speed")
            key: "sensitivity"
            from: -1
            to: 1
            step: 0.1
            decimals: 1
        }
        SettingRow {
            label: I18n.tr("Acceleration")
            description: I18n.tr("Flat moves the pointer exactly as far as the mouse")
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "accelProfile"
                }
                Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        {
                            value: "adaptive",
                            label: I18n.tr("Adaptive")
                        },
                        {
                            value: "flat",
                            label: I18n.tr("Flat")
                        }
                    ]
                    current: Input.value("accelProfile") ?? "adaptive"
                    onSelected: v => Input.set("accelProfile", v)
                }
            }
        }
        SliderRow {
            label: I18n.tr("Scroll speed")
            key: "scrollFactor"
            from: 0.2
            to: 3
            step: 0.1
            decimals: 1
            unit: "×"
        }
        ToggleRow {
            label: I18n.tr("Natural scrolling")
            description: I18n.tr("Content follows the wheel, like on a phone")
            key: "naturalScroll"
        }
        ToggleRow {
            label: I18n.tr("Left-handed")
            description: I18n.tr("Swap the left and right buttons")
            key: "leftHanded"
        }
        ToggleRow {
            label: I18n.tr("Focus follows mouse")
            description: I18n.tr("Windows take the focus when the pointer enters them")
            key: "followMouse"
        }
    }

    // --- Touchpad ---
    SettingsCard {
        visible: Input.hasTouchpad
        width: parent.width
        title: I18n.tr("Touchpad")

        ToggleRow {
            label: I18n.tr("Natural scrolling")
            key: "touchpad.naturalScroll"
        }
        ToggleRow {
            label: I18n.tr("Tap to click")
            key: "touchpad.tapToClick"
        }
        ToggleRow {
            label: I18n.tr("Disable while typing")
            key: "touchpad.disableWhileTyping"
        }
        SettingRow {
            label: I18n.tr("Right click")
            description: root.clickDescription
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "touchpad.clickMethod"
                }
                Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        {
                            value: "areas",
                            label: I18n.tr("Corner")
                        },
                        {
                            value: "fingers",
                            label: I18n.tr("Two fingers")
                        }
                    ]
                    current: Input.value("touchpad.clickMethod") ?? "areas"
                    onSelected: v => Input.set("touchpad.clickMethod", v)
                }
            }
        }
        ToggleRow {
            label: I18n.tr("Swipe with three fingers to change workspace")
            description: I18n.tr("Applies on save (reloads Hyprland)")
            key: "touchpad.swipeWorkspaces"
        }
    }
    readonly property string clickDescription: (Input.value("touchpad.clickMethod") ?? "areas") === "fingers" ? I18n.tr("Click with two fingers for a right click") : I18n.tr("Click the bottom-right corner for a right click")
}
