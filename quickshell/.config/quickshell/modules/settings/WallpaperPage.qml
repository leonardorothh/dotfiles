import QtQuick
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings > Wallpaper. Gallery of the wallpaper folder, fit (resize mode,
// gravity, padding color, filter) and transition (awww type, duration, fps)
// settings, per-output wallpapers when more than one output exists.
// Everything applies at once (no save bar); values live in Settings.wallpaper.
Column {
    id: root

    spacing: Appearance.spacing.xl

    readonly property var transitions: ["none", "simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "any", "outer", "random"]
    readonly property var gravities: ["center", "top", "bottom", "left", "right", "top-left", "top-right", "bottom-left", "bottom-right"]
    readonly property var filters: ["Nearest", "Bilinear", "CatmullRom", "Mitchell", "Lanczos3"]
    readonly property var swatches: ["000000", "ffffff", "808080", Colors.background.toString().replace("#", "").slice(-6)]

    readonly property bool multi: Wallpaper.outputs.length > 1
    // Output the gallery applies to when wallpapers are not mirrored.
    property string selOutput: ""
    readonly property string target: Settings.wallpaper.mirror || !multi ? Wallpaper.colorSource : (selOutput || Wallpaper.colorSource)
    readonly property string shownImage: Wallpaper.outputs.find(o => o.name === target)?.image ?? Wallpaper.current

    readonly property var outputNames: Wallpaper.outputs.map(o => o.name)

    // Re-apply after a fit change so the result is visible at once.
    function setFit(key, value) {
        Settings.wallpaper[key] = value;
        Wallpaper.reapply();
    }

    // Looks for a file picker once: a missing one hides the button's action.
    property string picker: ""
    Process {
        id: probe
        command: ["sh", "-c", "command -v zenity || command -v kdialog"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.picker = text.trim().split("/").pop()
        }
    }

    Process {
        id: chooser
        stdout: StdioCollector {
            onStreamFinished: {
                const files = text.split("\n").map(l => l.trim()).filter(l => l !== "");
                if (files.length > 0)
                    Wallpaper.addImages(files);
            }
        }
    }

    function addImages() {
        if (root.picker === "zenity")
            chooser.command = ["zenity", "--file-selection", "--multiple", "--separator=\n", "--title=Add wallpapers", "--file-filter=Images | *.png *.jpg *.jpeg *.webp"];
        else if (root.picker === "kdialog")
            chooser.command = ["kdialog", "--getopenfilename", Config.wallpaper.directory, "image/png image/jpeg image/webp"];
        else
            return;
        chooser.running = true;
    }

    // --- Outputs (only with more than one) ---
    SettingsCard {
        visible: root.multi
        width: parent.width
        title: "Monitors"

        SettingRow {
            label: "Same wallpaper on all monitors"
            control: Toggle {
                checked: Settings.wallpaper.mirror
                onToggled: Settings.wallpaper.mirror = !checked
            }
        }
        SettingRow {
            visible: !Settings.wallpaper.mirror
            label: "Monitor"
            description: "The gallery below changes this monitor"
            control: Dropdown {
                width: 160
                model: root.outputNames
                current: root.target
                onSelected: v => root.selOutput = v
            }
        }
        SettingRow {
            label: "Colors from"
            description: "This monitor's wallpaper drives the theme accents"
            control: Dropdown {
                width: 160
                model: root.outputNames
                current: Wallpaper.colorSource
                onSelected: v => {
                    Settings.wallpaper.colorSource = v;
                    Wallpaper.rerender();
                }
            }
        }
    }

    // --- Preview + actions ---
    Column {
        width: parent.width
        spacing: Appearance.spacing.md

        Item {
            width: parent.width
            height: Appearance.settings.previewHeight

            Cover {
                anchors.fill: parent
                source: root.shownImage ? "file://" + root.shownImage : ""
                radius: Appearance.settings.cardRadius
                fallbackIcon: "\u{f02e9}" // image
            }
            Rectangle {
                anchors.fill: parent
                radius: Appearance.settings.cardRadius
                color: "transparent"
                border.width: 1
                border.color: Colors.alpha(Colors.border, 0.35)
            }
        }

        Row {
            spacing: Appearance.spacing.sm

            PillButton {
                icon: "\u{f0453}" // shuffle
                text: "Random"
                enabled: !Wallpaper.busy
                onClicked: Wallpaper.random()
            }
            PillButton {
                icon: "\u{f0415}" // plus
                text: "Add images"
                enabled: root.picker !== ""
                onClicked: root.addImages()
            }
            StyledText {
                visible: root.picker === ""
                anchors.verticalCenter: parent.verticalCenter
                text: "Install zenity, or drop files into " + Config.wallpaper.directory
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.small
            }
        }
    }

    // --- Fit ---
    SettingsCard {
        width: parent.width
        title: "Fit"

        SettingRow {
            label: "Image fit"
            description: "How the image fills the screen"
            control: Segmented {
                options: [
                    {
                        value: "crop",
                        label: "Fill"
                    },
                    {
                        value: "fit",
                        label: "Fit"
                    },
                    {
                        value: "stretch",
                        label: "Stretch"
                    },
                    {
                        value: "no",
                        label: "Center"
                    }
                ]
                current: Settings.wallpaper.resize
                onSelected: v => root.setFit("resize", v)
            }
        }
        SettingRow {
            visible: Settings.wallpaper.resize === "crop"
            label: "Crop anchor"
            description: "Which part of the image stays visible"
            control: Dropdown {
                width: 160
                model: root.gravities
                current: Settings.wallpaper.cropGravity
                onSelected: v => root.setFit("cropGravity", v)
            }
        }
        SettingRow {
            visible: Settings.wallpaper.resize === "fit" || Settings.wallpaper.resize === "no"
            label: "Background color"
            description: "Behind images that do not fill the screen"
            control: Row {
                spacing: Appearance.spacing.sm

                Repeater {
                    model: root.swatches

                    Rectangle {
                        required property string modelData
                        width: 22
                        height: 22
                        radius: 11
                        color: "#" + modelData
                        border.width: Settings.wallpaper.fillColor === modelData ? 2 : 1
                        border.color: Settings.wallpaper.fillColor === modelData ? Colors.primary : Colors.alpha(Colors.border, 0.6)

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setFit("fillColor", parent.modelData)
                        }
                    }
                }
            }
        }
        SettingRow {
            label: "Scaling filter"
            description: "Lanczos3 is the sharpest, Nearest the fastest"
            control: Dropdown {
                width: 160
                model: root.filters
                current: Settings.wallpaper.filter
                onSelected: v => root.setFit("filter", v)
            }
        }
    }

    // --- Transition ---
    SettingsCard {
        width: parent.width
        title: "Transition"

        SettingRow {
            label: "Type"
            control: Dropdown {
                width: 160
                model: root.transitions
                current: Settings.wallpaper.transitionType
                onSelected: v => Settings.wallpaper.transitionType = v
            }
        }
        SettingRow {
            label: "Duration"
            description: "Not used by none and simple"
            valueText: durationSlider.shown.toFixed(1) + " s"
            enabled: Settings.wallpaper.transitionType !== "none"
            below: StepSlider {
                id: durationSlider
                width: parent.width
                from: 0.2
                to: 5
                stepSize: 0.2
                value: Settings.wallpaper.transitionDuration
                onCommitted: v => Settings.wallpaper.transitionDuration = Math.round(v * 10) / 10
            }
        }
        SettingRow {
            label: "Frame rate"
            description: "No point going above the monitor's refresh rate"
            control: Segmented {
                options: [
                    {
                        value: "30",
                        label: "30"
                    },
                    {
                        value: "60",
                        label: "60"
                    },
                    {
                        value: "120",
                        label: "120"
                    }
                ]
                current: String(Settings.wallpaper.transitionFps)
                onSelected: v => Settings.wallpaper.transitionFps = parseInt(v)
            }
        }
        SettingRow {
            label: "Try it"
            description: "Replays the current wallpaper with this transition"
            control: PillButton {
                text: "Test"
                enabled: !Wallpaper.busy && Wallpaper.current !== ""
                onClicked: Wallpaper.preview(Wallpaper.current)
            }
        }
    }

    // --- Gallery ---
    SettingsCard {
        width: parent.width
        title: "Wallpapers"

        Item {
            width: parent.width
            height: gallery.height + Appearance.spacing.md * 2

            Flow {
                id: gallery
                x: Appearance.spacing.md
                y: Appearance.spacing.md
                width: parent.width - Appearance.spacing.md * 2
                spacing: Appearance.spacing.sm

                readonly property int columns: 4
                readonly property real cellW: (width - spacing * (columns - 1)) / columns

                Repeater {
                    model: Wallpaper.model

                    Item {
                        id: cell
                        required property string filePath
                        required property string fileName

                        readonly property bool isCurrent: cell.filePath === root.shownImage
                        readonly property bool isApplying: cell.filePath === Wallpaper.applying

                        width: gallery.cellW
                        height: Math.round(width * 9 / 16)
                        scale: area.pressed ? 0.96 : (area.containsMouse ? 1.02 : 1)
                        opacity: Wallpaper.busy && !isApplying ? 0.5 : 1

                        Behavior on scale {
                            NumberAnimation {
                                duration: Appearance.anim.fast
                                easing.type: Appearance.anim.curve
                            }
                        }
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Appearance.anim.normal
                            }
                        }

                        Cover {
                            // Thumbnail first, the original if it is missing.
                            property int failedRun: -1
                            readonly property bool useOriginal: failedRun === Wallpaper.thumbRun
                            anchors.fill: parent
                            source: useOriginal ? "file://" + cell.filePath : Wallpaper.thumbnail(cell.filePath)
                            onStatusChanged: if (status === Image.Error && !useOriginal)
                                failedRun = Wallpaper.thumbRun
                            radius: Appearance.rounding.normal
                            fallbackIcon: "\u{f02e9}" // image
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Appearance.rounding.normal
                            color: "transparent"
                            border.width: 2
                            border.color: Colors.primary
                            opacity: cell.isCurrent ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Appearance.anim.fast
                                }
                            }
                        }

                        Icon {
                            anchors.centerIn: parent
                            icon: "\u{f0772}" // loading
                            color: Colors.primary
                            font.pixelSize: 22
                            visible: cell.isApplying

                            RotationAnimator on rotation {
                                running: cell.isApplying
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                            }
                        }

                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !Wallpaper.busy
                            cursorShape: cell.isCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: Wallpaper.apply(cell.filePath, root.target)
                        }
                    }
                }
            }
        }
    }
}
