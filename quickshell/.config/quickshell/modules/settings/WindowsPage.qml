import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.services

// Settings > Windows. Hyprland's tiling layout, gaps, borders, corners,
// opacity, blur and shadow detail, focus and window animations. Every
// change is a draft in services/WindowSettings (Hyprland follows it live);
// the window's save bar keeps or reverts it. A row the user changed offers
// "Default", which goes back to ~/.config/rice/defaults/hyprland.json.
// Blur size and shadows on/off belong to Appearance; this page only tunes
// them.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property string layout: WindowSettings.value("general.layout") ?? "dwindle"

    // "Default" button for rows the user changed.
    component DefaultButton: PillButton {
        property string key: ""
        visible: WindowSettings.isSet(key)
        text: "Default"
        onClicked: WindowSettings.resetKey(key)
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
                enabled: trow.enabled
                checked: !!WindowSettings.value(trow.key)
                onToggled: WindowSettings.set(trow.key, !checked)
            }
        }
    }

    // `percent`: the value is a 0..1 fraction shown as "NN %".
    component SliderRow: SettingRow {
        id: srow
        property string key: ""
        property real from: 0
        property real to: 1
        property real step: 0.1
        property string unit: ""
        property int decimals: 0
        property bool percent: false
        readonly property real current: WindowSettings.value(key) ?? 0
        valueText: percent ? Math.round(slider.shown * 100) + " %" : Number(slider.shown).toFixed(decimals) + unit
        control: DefaultButton {
            key: srow.key
        }
        below: StepSlider {
            id: slider
            width: parent.width
            from: srow.from
            to: srow.to
            stepSize: srow.step
            value: srow.current
            onMoved: v => WindowSettings.set(srow.key, Math.round(v / srow.step) * srow.step)
            onCommitted: v => WindowSettings.set(srow.key, Math.round(v / srow.step) * srow.step)
        }
    }

    // options: [{value, label}] shown in a Dropdown.
    component ChoiceRow: SettingRow {
        id: crow
        property string key: ""
        property var options: []
        control: Row {
            spacing: Appearance.spacing.sm
            DefaultButton {
                anchors.verticalCenter: parent.verticalCenter
                key: crow.key
            }
            Dropdown {
                anchors.verticalCenter: parent.verticalCenter
                width: 170
                model: crow.options.map(o => o.label)
                current: crow.options.find(o => o.value === WindowSettings.value(crow.key))?.label ?? ""
                onSelected: v => WindowSettings.set(crow.key, crow.options.find(o => o.label === v).value)
            }
        }
    }

    // --- Layout ---
    SettingsCard {
        width: parent.width
        title: "Layout"

        SettingRow {
            label: "Tiling layout"
            description: root.layout === "dwindle" ? "Each new window splits the focused one" : root.layout === "master" ? "One main window, the others stacked beside it" : "Windows in a row of columns you scroll through"
            control: Row {
                spacing: Appearance.spacing.sm
                DefaultButton {
                    anchors.verticalCenter: parent.verticalCenter
                    key: "general.layout"
                }
                Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    options: [
                        {
                            value: "dwindle",
                            label: "Dwindle"
                        },
                        {
                            value: "master",
                            label: "Master"
                        },
                        {
                            value: "scrolling",
                            label: "Scrolling"
                        }
                    ]
                    current: root.layout
                    onSelected: v => WindowSettings.set("general.layout", v)
                }
            }
        }

        // Dwindle
        ChoiceRow {
            visible: root.layout === "dwindle"
            label: "New window goes"
            key: "dwindle.force_split"
            options: [
                {
                    value: 0,
                    label: "Where the mouse is"
                },
                {
                    value: 1,
                    label: "Left / top"
                },
                {
                    value: 2,
                    label: "Right / bottom"
                }
            ]
        }
        ToggleRow {
            visible: root.layout === "dwindle"
            label: "Smart split"
            description: "Split direction follows the cursor inside the window"
            key: "dwindle.smart_split"
        }
        ToggleRow {
            visible: root.layout === "dwindle"
            label: "Keep split direction"
            description: "Resizing or closing windows does not flip a split"
            key: "dwindle.preserve_split"
        }

        // Master
        ChoiceRow {
            visible: root.layout === "master"
            label: "New window becomes"
            key: "master.new_status"
            options: [
                {
                    value: "master",
                    label: "The main window"
                },
                {
                    value: "slave",
                    label: "Part of the stack"
                },
                {
                    value: "inherit",
                    label: "Same as the focused"
                }
            ]
        }
        ChoiceRow {
            visible: root.layout === "master"
            label: "Main window side"
            key: "master.orientation"
            options: [
                {
                    value: "left",
                    label: "Left"
                },
                {
                    value: "right",
                    label: "Right"
                },
                {
                    value: "top",
                    label: "Top"
                },
                {
                    value: "bottom",
                    label: "Bottom"
                },
                {
                    value: "center",
                    label: "Center"
                }
            ]
        }
        SliderRow {
            visible: root.layout === "master"
            label: "Main window size"
            key: "master.mfact"
            from: 0.3
            to: 0.8
            step: 0.05
            percent: true
        }

        // Scrolling
        SliderRow {
            visible: root.layout === "scrolling"
            label: "Column width"
            description: "Share of the screen a new column takes"
            key: "scrolling.column_width"
            from: 0.3
            to: 1
            step: 0.05
            percent: true
        }
        ToggleRow {
            visible: root.layout === "scrolling"
            label: "Single column fills the screen"
            key: "scrolling.fullscreen_on_one_column"
        }
    }

    // --- Gaps & borders ---
    SettingsCard {
        width: parent.width
        title: "Gaps & borders"

        SliderRow {
            label: "Gaps between windows"
            key: "general.gaps_in"
            from: 0
            to: 20
            step: 1
            unit: " px"
        }
        SliderRow {
            label: "Gaps at screen edges"
            key: "general.gaps_out"
            from: 0
            to: 40
            step: 2
            unit: " px"
        }
        SliderRow {
            label: "Border width"
            description: "Its color follows the accent"
            key: "general.border_size"
            from: 0
            to: 6
            step: 1
            unit: " px"
        }
        SliderRow {
            label: "Corner rounding"
            key: "decoration.rounding"
            from: 0
            to: 24
            step: 2
            unit: " px"
        }
        SliderRow {
            label: "Corner shape"
            description: "2 is a circle arc; higher values give smoother squircle corners"
            enabled: (WindowSettings.value("decoration.rounding") ?? 0) > 0
            key: "decoration.rounding_power"
            from: 1
            to: 10
            step: 0.5
            decimals: 1
        }
        ToggleRow {
            label: "Resize by dragging borders"
            key: "general.resize_on_border"
        }
    }

    // --- Opacity ---
    SettingsCard {
        width: parent.width
        title: "Opacity"

        SliderRow {
            label: "Focused window"
            key: "decoration.active_opacity"
            from: 0.5
            to: 1
            step: 0.05
            percent: true
        }
        SliderRow {
            label: "Other windows"
            key: "decoration.inactive_opacity"
            from: 0.5
            to: 1
            step: 0.05
            percent: true
        }
        ToggleRow {
            label: "Dim other windows"
            key: "decoration.dim_inactive"
        }
        SliderRow {
            label: "Dim strength"
            enabled: !!WindowSettings.value("decoration.dim_inactive")
            key: "decoration.dim_strength"
            from: 0.05
            to: 0.8
            step: 0.05
            percent: true
        }
    }

    // --- Blur & shadows (detail; on/off and size in Appearance) ---
    SettingsCard {
        width: parent.width
        title: "Blur & shadow detail"

        SettingRow {
            label: "Blur size and shadows"
            description: "Turned on and sized in Appearance"
            control: PillButton {
                text: "Appearance"
                onClicked: ShellState.navigateSettings("appearance")
            }
        }
        SliderRow {
            label: "Blur passes"
            description: "More passes look smoother and cost more GPU"
            enabled: Look.blur > 0
            key: "decoration.blur.passes"
            from: 1
            to: 6
            step: 1
        }
        SliderRow {
            label: "Blur vibrancy"
            description: "Color saturation of what shows through"
            enabled: Look.blur > 0
            key: "decoration.blur.vibrancy"
            from: 0
            to: 1
            step: 0.05
            decimals: 2
        }
        SliderRow {
            label: "Shadow size"
            enabled: Look.shadows
            key: "decoration.shadow.range"
            from: 0
            to: 40
            step: 2
            unit: " px"
        }
        SliderRow {
            label: "Shadow falloff"
            description: "Higher fades out faster"
            enabled: Look.shadows
            key: "decoration.shadow.render_power"
            from: 1
            to: 4
            step: 1
        }
    }

    // --- Focus ---
    SettingsCard {
        width: parent.width
        title: "Focus"

        ToggleRow {
            label: "Apps can take focus"
            description: "A window that asks for attention is focused at once"
            key: "misc.focus_on_activate"
        }
        ToggleRow {
            label: "Keep the pointer still"
            description: "Do not move the pointer to a window focused from the keyboard"
            key: "cursor.no_warps"
        }
        ChoiceRow {
            label: "New window over fullscreen"
            key: "misc.on_focus_under_fullscreen"
            options: [
                {
                    value: 0,
                    label: "Opens behind"
                },
                {
                    value: 1,
                    label: "Takes fullscreen"
                },
                {
                    value: 2,
                    label: "Ends fullscreen"
                }
            ]
        }
        SettingRow {
            label: "Focus follows the mouse"
            description: "In Keyboard & Mouse"
            control: PillButton {
                text: "Keyboard & Mouse"
                onClicked: ShellState.navigateSettings("input")
            }
        }
    }

    // --- Animations ---
    SettingsCard {
        width: parent.width
        title: "Animations"

        ToggleRow {
            label: "Window animations"
            description: "Opening, closing, moving and switching workspaces. Shell animations are in Appearance"
            key: "animations.enabled"
        }
        SliderRow {
            label: "Speed"
            enabled: !!WindowSettings.value("animations.enabled")
            key: "animations.speed"
            from: 0.5
            to: 3
            step: 0.25
            decimals: 2
            unit: "x"
        }
    }
}
