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
    // Papirus folder color names for display; the stored value is the theme's own name.
    readonly property var folderColorNames: ({
        "adwaita": I18n.tr("adwaita"),
        "black": I18n.tr("black"),
        "blue": I18n.tr("blue"),
        "bluegrey": I18n.tr("bluegrey"),
        "breeze": I18n.tr("breeze"),
        "brown": I18n.tr("brown"),
        "carmine": I18n.tr("carmine"),
        "cyan": I18n.tr("cyan"),
        "darkcyan": I18n.tr("darkcyan"),
        "deeporange": I18n.tr("deeporange"),
        "green": I18n.tr("green"),
        "grey": I18n.tr("grey"),
        "indigo": I18n.tr("indigo"),
        "magenta": I18n.tr("magenta"),
        "nordic": I18n.tr("nordic"),
        "orange": I18n.tr("orange"),
        "palebrown": I18n.tr("palebrown"),
        "paleorange": I18n.tr("paleorange"),
        "pink": I18n.tr("pink"),
        "red": I18n.tr("red"),
        "teal": I18n.tr("teal"),
        "violet": I18n.tr("violet"),
        "white": I18n.tr("white"),
        "yaru": I18n.tr("yaru"),
        "yellow": I18n.tr("yellow")
    })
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
        title: I18n.tr("Theme")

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
                    text: root.dirty ? I18n.tr("Preview. Current: %1").arg(Theme.label) : I18n.tr("Current theme")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                StyledText {
                    width: parent.width
                    text: Look.accentFromWallpaper ? I18n.tr("Accents follow the wallpaper.") : I18n.tr("Accents come from the theme.")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }

                Row {
                    topPadding: Appearance.spacing.sm
                    spacing: Appearance.spacing.sm

                    PillButton {
                        text: I18n.tr("Apply")
                        icon: "\u{f012c}" // check
                        highlighted: true
                        enabled: root.dirty
                        onClicked: Theme.set(root.selName, root.selVariant)
                    }
                    PillButton {
                        text: I18n.tr("Revert")
                        visible: root.dirty
                        onClicked: root.pick(Theme.name, Theme.variant)
                    }
                }
            }
        }

        SettingRow {
            label: I18n.tr("Appearance")
            description: I18n.tr("Switches to the theme's dark or light variant")
            control: Segmented {
                options: [
                    {
                        value: "dark",
                        label: I18n.tr("Dark")
                    },
                    {
                        value: "light",
                        label: I18n.tr("Light")
                    }
                ]
                current: root.selMode
                onSelected: v => root.pickMode(v)
            }
        }
    }

    // From here down: Look, a draft previewed live (Save / Revert in the
    // window bar).
    SettingsCard {
        width: parent.width
        title: I18n.tr("Accent")

        SettingRow {
            label: I18n.tr("Accent from the wallpaper")
            description: Look.accentFromWallpaper ? I18n.tr("Accent colors are generated from the wallpaper") : I18n.tr("Accent colors come from the theme")
            control: Toggle {
                checked: Look.accentFromWallpaper
                onToggled: Look.set("accentFromWallpaper", !checked)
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

    SettingsCard {
        width: parent.width
        title: I18n.tr("Scale")

        SettingRow {
            label: I18n.tr("Interface scale")
            description: I18n.tr("Sizes and text of the shell (bar, panels, lockscreen)")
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

    SettingsCard {
        width: parent.width
        title: I18n.tr("Type")

        SettingRow {
            label: I18n.tr("Font size")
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
            label: I18n.tr("Body font")
            control: Dropdown {
                width: 220
                model: Look.fonts
                current: Look.fontText
                previewFont: true
                onSelected: v => Look.set("fontText", v)
            }
        }
        SettingRow {
            label: I18n.tr("Display font")
            description: I18n.tr("Titles and large text")
            control: Dropdown {
                width: 220
                model: Look.fonts
                current: Look.fontDisplay
                previewFont: true
                onSelected: v => Look.set("fontDisplay", v)
            }
        }
        SettingRow {
            label: I18n.tr("Text weight")
            control: Segmented {
                options: [
                    {
                        value: "regular",
                        label: I18n.tr("Regular")
                    },
                    {
                        value: "medium",
                        label: I18n.tr("Medium")
                    },
                    {
                        value: "semibold",
                        label: I18n.tr("Semibold")
                    }
                ]
                current: Look.fontWeight
                onSelected: v => Look.set("fontWeight", v)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Shape")

        SettingRow {
            label: I18n.tr("Corner radius")
            description: I18n.tr("Base radius of the shell; small and large radii follow it")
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
        title: I18n.tr("Transparency & effects")

        SettingRow {
            label: I18n.tr("Panel opacity")
            description: I18n.tr("Island, control center and settings window")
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
            label: I18n.tr("Blur")
            description: I18n.tr("Behind translucent windows and panels")
            valueText: blurSlider.shown === 0 ? I18n.tr("Off") : blurSlider.shown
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
            label: I18n.tr("Window shadows")
            control: Toggle {
                checked: Look.shadows
                onToggled: Look.set("shadows", !checked)
            }
        }
    }

    SettingsCard {
        width: parent.width
        title: I18n.tr("Icons & cursor")

        SettingRow {
            label: I18n.tr("Icon theme")
            description: I18n.tr("Apps; dark and light variants follow the mode")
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
                    label: I18n.tr("Folder color, dark mode")
                },
                {
                    key: "folderColorLight",
                    label: I18n.tr("Folder color, light mode")
                }
            ]

            SettingRow {
                id: folderRow
                required property var modelData
                readonly property string shown: Look[modelData.key]
                visible: Look.iconTheme === "Papirus"
                label: modelData.label
                valueText: root.folderColorNames[shown] ?? shown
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
                            KeyTarget {
                                id: swatchKeys
                                onActivated: Look.set(folderRow.modelData.key, parent.modelData)
                            }
                            MouseArea {
                                id: swatchArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    swatchKeys.byMouse();
                                    Look.set(folderRow.modelData.key, parent.modelData);
                                }
                            }
                        }
                    }
                }
            }
        }
        SettingRow {
            label: I18n.tr("Cursor theme")
            control: Dropdown {
                width: 220
                model: Look.cursorThemes
                current: Look.cursorTheme
                onSelected: v => Look.set("cursorTheme", v)
            }
        }
        SettingRow {
            label: I18n.tr("Cursor size")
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
        title: I18n.tr("Motion")

        SettingRow {
            label: I18n.tr("Animations")
            control: Toggle {
                checked: Look.animations
                onToggled: Look.set("animations", !checked)
            }
        }
        SettingRow {
            label: I18n.tr("Animation speed")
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

    PillButton {
        anchors.right: parent.right
        text: I18n.tr("Reset to defaults")
        icon: "\u{f0450}" // restore
        onClicked: Look.resetDefaults()
    }
}
