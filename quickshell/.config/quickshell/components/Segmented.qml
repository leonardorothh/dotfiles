import QtQuick
import qs.config
import qs.services

// Segmented control: one choice out of a few, with a sliding highlight.
// options: [{ value, label }]; `current` is the selected value.
Rectangle {
    id: root

    property var options: []
    property string current: ""

    signal selected(string value)

    readonly property int index: options.findIndex(o => o.value === current)

    implicitWidth: row.implicitWidth + 4
    implicitHeight: 28
    radius: height / 2
    color: Colors.alpha(Colors.foreground, 0.08)

    Rectangle {
        readonly property Item target: rep.count > 0 && root.index >= 0 ? rep.itemAt(root.index) : null
        visible: target !== null
        x: 2 + (target?.x ?? 0)
        y: 2
        width: target?.width ?? 0
        height: parent.height - 4
        radius: height / 2
        color: Colors.primary

        Behavior on x {
            NumberAnimation {
                duration: Appearance.anim.normal
                easing.type: Appearance.anim.curve
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Appearance.anim.normal
                easing.type: Appearance.anim.curve
            }
        }
    }

    Row {
        id: row
        x: 2
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            id: rep
            model: root.options

            Item {
                required property var modelData
                required property int index
                width: text.implicitWidth + Appearance.spacing.md * 2
                height: root.height - 4

                StyledText {
                    id: text
                    anchors.centerIn: parent
                    text: modelData.label
                    color: index === root.index ? Colors.onAccent : Colors.foreground
                    font.pixelSize: Appearance.font.size.small + 1

                    Behavior on color {
                        ColorAnimation {
                            duration: Appearance.anim.normal
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(parent.modelData.value)
                }
            }
        }
    }
}
