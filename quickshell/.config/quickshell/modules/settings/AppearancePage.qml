import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Appearance. Theme picker: a big preview of the selected theme,
// a dark/light switch and a grid of theme cards. Picking only previews;
// Apply switches the whole system through Theme (matugen re-render).
Column {
    id: root

    spacing: Appearance.spacing.xl

    // Fonts, icon and cursor themes installed while the shell runs show up
    // the next time the page opens.
    Component.onCompleted: Look.rescan()

    // Selection (preview). Follows the applied theme until the user picks.
    property string selName: Theme.name
    property string selVariant: Theme.variant
    readonly property var selInfo: Theme.info(selName, selVariant)
    readonly property string selMode: selInfo?.mode ?? Theme.mode
    readonly property bool dirty: selName !== Theme.name || selVariant !== Theme.variant

    // After an apply (or a change from IPC), the selection follows.
    Connections {
        target: Theme
        function onPathChanged() {
            root.selName = Theme.name;
            root.selVariant = Theme.variant;
        }
    }

    function pick(name, variant) {
        selName = name;
        selVariant = variant;
    }

    // Same theme, other mode: the pair, else the first variant in that mode.
    function pickMode(m) {
        if (m === selMode)
            return;
        const vs = Theme.variantsOf(selName);
        const t = vs.find(v => v.variant === selInfo?.pair && v.mode === m) ?? vs.find(v => v.mode === m);
        if (t)
            selVariant = t.variant;
    }

    SettingsCard {
        width: parent.width
        title: "Theme"

        // Big preview + name + Apply.
        Item {
            width: parent.width
            height: preview.height + Appearance.spacing.lg * 2

            ThemeMockup {
                id: preview
                x: Appearance.spacing.lg
                y: Appearance.spacing.lg
                width: parent.width * 0.58
                height: Appearance.settings.previewHeight
                detailed: true
                palette: root.selInfo?.palette ?? ({})
            }

            Column {
                anchors.left: preview.right
                anchors.leftMargin: Appearance.spacing.lg
                anchors.right: parent.right
                anchors.rightMargin: Appearance.spacing.lg
                anchors.verticalCenter: preview.verticalCenter
                spacing: Appearance.spacing.sm

                StyledText {
                    width: parent.width
                    text: root.selInfo?.label ?? root.selName
                    font.family: Appearance.font.display
                    font.pixelSize: Appearance.font.size.large + 2
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    width: parent.width
                    text: root.dirty ? "Preview. Current: " + Theme.label : "Current theme"
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                StyledText {
                    width: parent.width
                    text: Look.accentFromWallpaper ? "Accents follow the wallpaper." : "Accents come from the theme."
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }

                Row {
                    topPadding: Appearance.spacing.sm
                    spacing: Appearance.spacing.sm

                    PillButton {
                        text: "Apply"
                        icon: "\u{f012c}" // check
                        highlighted: true
                        enabled: root.dirty
                        onClicked: Theme.set(root.selName, root.selVariant)
                    }
                    PillButton {
                        text: "Revert"
                        visible: root.dirty
                        onClicked: root.pick(Theme.name, Theme.variant)
                    }
                }
            }
        }

        SettingRow {
            label: "Appearance"
            description: "Switches to the theme's dark or light variant"
            control: Segmented {
                options: [
                    {
                        value: "dark",
                        label: "Dark"
                    },
                    {
                        value: "light",
                        label: "Light"
                    }
                ]
                current: root.selMode
                onSelected: v => root.pickMode(v)
            }
        }
    }

    // Theme grid.
    Grid {
        id: grid
        width: parent.width
        columns: Appearance.settings.themeColumns
        columnSpacing: Appearance.spacing.lg
        rowSpacing: Appearance.spacing.lg

        readonly property real cell: (width - columnSpacing * (columns - 1)) / columns

        Repeater {
            model: Theme.available

            ThemeCard {
                required property var modelData
                width: grid.cell
                theme: modelData
                selectedVariant: modelData.name === root.selName ? root.selVariant : ""
                activeVariant: modelData.name === Theme.name ? Theme.variant : ""
                preferredMode: root.selMode
                onPicked: v => root.pick(modelData.name, v)
            }
        }
    }

    // ---- Look (draft, previewed live; Save / Revert in the window bar) ----

    SettingsCard {
        width: parent.width
        title: "Accent"

        SettingRow {
            label: "Accent from the wallpaper"
            description: Look.accentFromWallpaper ? "Accent colors are generated from the wallpaper" : "Accent colors come from the theme"
            control: Toggle {
                checked: Look.accentFromWallpaper
                onToggled: Look.set("accentFromWallpaper", !checked)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: "Transparency & effects"

        SettingRow {
            label: "Panel opacity"
            description: "Island, control center and settings window"
            valueText: Math.round(opacitySlider.shown * 100) + " %"
            below: StepSlider {
                id: opacitySlider
                width: parent.width
                from: 0.3
                to: 1
                stepSize: 0.05
                value: Look.opacity
                onMoved: v => Look.set("opacity", v)
                onCommitted: v => Look.set("opacity", v)
            }
        }
        SettingRow {
            label: "Blur"
            description: "Behind translucent windows and panels"
            valueText: blurSlider.shown === 0 ? "Off" : blurSlider.shown
            below: StepSlider {
                id: blurSlider
                width: parent.width
                from: 0
                to: 12
                value: Look.blur
                onMoved: v => Look.set("blur", v)
                onCommitted: v => Look.set("blur", v)
            }
        }
        SettingRow {
            label: "Window shadows"
            control: Toggle {
                checked: Look.shadows
                onToggled: Look.set("shadows", !checked)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: "Shape"

        SettingRow {
            label: "Corner radius"
            description: "Base radius of the shell; small and large radii follow it"
            valueText: radiusSlider.shown + " px"
            below: StepSlider {
                id: radiusSlider
                width: parent.width
                from: 0
                to: 20
                stepSize: 2
                value: Look.radius
                onMoved: v => Look.set("radius", v)
                onCommitted: v => Look.set("radius", v)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: "Type"

        SettingRow {
            label: "Font size"
            valueText: sizeSlider.shown + " px"
            below: StepSlider {
                id: sizeSlider
                width: parent.width
                from: 11
                to: 17
                value: Look.fontSize
                onMoved: v => Look.set("fontSize", v)
                onCommitted: v => Look.set("fontSize", v)
            }
        }
        SettingRow {
            label: "Body font"
            control: Dropdown {
                width: 220
                model: Look.fonts
                current: Look.fontText
                previewFont: true
                onSelected: v => Look.set("fontText", v)
            }
        }
        SettingRow {
            label: "Display font"
            description: "Titles and large text"
            control: Dropdown {
                width: 220
                model: Look.fonts
                current: Look.fontDisplay
                previewFont: true
                onSelected: v => Look.set("fontDisplay", v)
            }
        }
        SettingRow {
            label: "Text weight"
            control: Segmented {
                options: [
                    {
                        value: "regular",
                        label: "Regular"
                    },
                    {
                        value: "medium",
                        label: "Medium"
                    },
                    {
                        value: "semibold",
                        label: "Semibold"
                    }
                ]
                current: Look.fontWeight
                onSelected: v => Look.set("fontWeight", v)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: "Icons & cursor"

        SettingRow {
            label: "Icon theme"
            description: "Apps; dark and light variants follow the mode"
            control: Dropdown {
                width: 220
                model: Look.iconThemes
                current: Look.iconTheme
                onSelected: v => Look.set("iconTheme", v)
            }
        }
        Repeater {
            // Papirus folder color per mode (no password: user themes).
            model: [
                {
                    key: "folderColorDark",
                    label: "Folder color, dark mode"
                },
                {
                    key: "folderColorLight",
                    label: "Folder color, light mode"
                }
            ]

            SettingRow {
                id: folderRow
                required property var modelData
                readonly property string shown: Look[modelData.key]
                visible: Look.iconTheme === "Papirus"
                label: modelData.label
                valueText: shown
                below: Flow {
                    width: parent.width
                    spacing: Appearance.spacing.xs

                    Repeater {
                        model: Look.folderColors

                        Rectangle {
                            required property string modelData
                            readonly property bool isSel: modelData === folderRow.shown
                            width: 36
                            height: 36
                            radius: Appearance.rounding.small
                            color: isSel ? Colors.alpha(Colors.primary, 0.22) : (swatchArea.containsMouse ? Colors.alpha(Colors.foreground, 0.08) : "transparent")
                            border.width: isSel ? 2 : 0
                            border.color: Colors.primary

                            Image {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                sourceSize: Qt.size(52, 52)
                                source: Look.folderIcon(parent.modelData)
                                asynchronous: true
                            }
                            MouseArea {
                                id: swatchArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Look.set(folderRow.modelData.key, parent.modelData)
                            }
                        }
                    }
                }
            }
        }
        SettingRow {
            label: "Cursor theme"
            control: Dropdown {
                width: 220
                model: Look.cursorThemes
                current: Look.cursorTheme
                onSelected: v => Look.set("cursorTheme", v)
            }
        }
        SettingRow {
            label: "Cursor size"
            valueText: cursorSlider.shown + " px"
            below: StepSlider {
                id: cursorSlider
                width: parent.width
                from: 16
                to: 48
                stepSize: 4
                value: Look.cursorSize
                // Only on release: every size change reloads the cursor.
                onCommitted: v => Look.set("cursorSize", v)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: "Motion"

        SettingRow {
            label: "Animations"
            control: Toggle {
                checked: Look.animations
                onToggled: Look.set("animations", !checked)
            }
        }
        SettingRow {
            label: "Animation speed"
            enabled: Look.animations
            valueText: speedSlider.shown.toFixed(2).replace(/0$/, "") + "x"
            below: StepSlider {
                id: speedSlider
                width: parent.width
                from: 0.5
                to: 2
                stepSize: 0.25
                value: Look.animationSpeed
                onMoved: v => Look.set("animationSpeed", v)
                onCommitted: v => Look.set("animationSpeed", v)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: "Scale"

        SettingRow {
            label: "Interface scale"
            description: "Sizes and text of the shell (bar, panels, lockscreen)"
            valueText: Math.round(scaleSlider.shown * 100) + " %"
            below: StepSlider {
                id: scaleSlider
                width: parent.width
                from: 0.8
                to: 1.4
                stepSize: 0.05
                value: Look.scale
                // On release: resizing the whole shell while dragging is jumpy.
                onCommitted: v => Look.set("scale", v)
            }
        }
    }

    PillButton {
        anchors.right: parent.right
        text: "Reset to defaults"
        icon: "\u{f0450}" // restore
        onClicked: Look.resetDefaults()
    }
}
