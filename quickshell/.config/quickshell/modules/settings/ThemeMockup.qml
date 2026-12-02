import QtQuick
import qs.config
import qs.services

// Miniature desktop drawn with one theme file's palette (not Colors): a
// bar pill, a window with text lines and an accent button, and a strip of
// the ANSI colors. `detailed` adds a terminal with colored output, for the
// big preview.
Rectangle {
    id: root

    // { surfaces, text, accents, semantic_ansi } of a theme file.
    property var palette: ({})
    property bool detailed: false

    function c(group, key) {
        return palette?.[group]?.[key] ?? "transparent";
    }

    readonly property real u: height / 100 // layout unit, scales with size

    color: c("surfaces", "background")
    radius: Appearance.settings.cardRadius - 2
    clip: true
    border.width: 1
    border.color: Colors.alpha(Colors.border, 0.4)

    // Bar pill.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.u * 6
        width: parent.width * 0.32
        height: root.u * 9
        radius: height / 2
        color: root.c("surfaces", "surface")

        Row {
            anchors.centerIn: parent
            spacing: root.u * 2
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    width: root.u * 3
                    height: width
                    radius: width / 2
                    color: index === 0 ? root.c("accents", "primary") : root.c("text", "foreground_muted")
                }
            }
        }
    }

    // Window.
    Rectangle {
        id: window
        x: parent.width * 0.07
        y: root.u * 22
        width: parent.width * (root.detailed ? 0.46 : 0.86)
        height: root.u * (root.detailed ? 62 : 48)
        radius: root.u * 5
        color: root.c("surfaces", "surface")
        border.width: Math.max(1, root.u * 0.6)
        border.color: root.c("surfaces", "border_inactive")

        Column {
            x: root.u * 5
            y: root.u * 5
            spacing: root.u * 3.5
            Rectangle {
                width: window.width * 0.5
                height: root.u * 4.5
                radius: height / 2
                color: root.c("text", "foreground")
            }
            Rectangle {
                width: window.width * 0.7
                height: root.u * 3.5
                radius: height / 2
                color: root.c("text", "foreground_muted")
            }
            Rectangle {
                visible: root.detailed
                width: window.width * 0.6
                height: root.u * 3.5
                radius: height / 2
                color: root.c("text", "foreground_muted")
            }
            Rectangle {
                width: window.width * 0.62
                height: root.u * 8
                radius: root.u * 2.5
                color: root.c("surfaces", "surface_container")
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: root.u * 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.u * 11
                    height: root.u * 5
                    radius: height / 2
                    color: root.c("accents", "primary")
                }
            }
        }
    }

    // Terminal (big preview only).
    Rectangle {
        visible: root.detailed
        anchors.left: window.right
        anchors.leftMargin: parent.width * 0.04
        anchors.right: parent.right
        anchors.rightMargin: parent.width * 0.07
        y: window.y
        height: window.height
        radius: window.radius
        clip: true
        color: root.c("surfaces", "background")
        border.width: Math.max(1, root.u * 0.6)
        border.color: root.c("accents", "primary")

        Column {
            x: root.u * 5
            y: root.u * 4
            spacing: root.u * 1
            Repeater {
                // Each line: [color key, text] spans.
                model: [[["green", "~ "], ["blue", "❯ "], ["white", "ls"]], [["blue", "docs "], ["cyan", "music "], ["magenta", "rice"]], [["green", "~ "], ["blue", "❯ "], ["white", "git status"]], [["yellow", "M "], ["white", "shell.qml"]], [["red", "D "], ["white", "waybar/"]]]

                Row {
                    required property var modelData
                    Repeater {
                        model: parent.modelData
                        Text {
                            required property var modelData
                            text: modelData[1]
                            color: root.c("semantic_ansi", modelData[0])
                            font.family: Appearance.font.mono
                            font.pixelSize: Math.max(8, root.u * 6.5)
                        }
                    }
                }
            }
        }
    }

    // ANSI strip.
    Row {
        anchors.left: parent.left
        anchors.leftMargin: parent.width * 0.07
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.u * 6
        spacing: root.u * 2.5
        Repeater {
            model: ["red", "green", "yellow", "blue", "magenta", "cyan"]
            Rectangle {
                required property string modelData
                width: root.u * 7
                height: width
                radius: width / 2
                color: root.c("semantic_ansi", modelData)
            }
        }
    }
}
