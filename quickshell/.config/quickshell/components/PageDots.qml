import QtQuick
import qs.config
import qs.services

// Row of page dots; the current one is elongated and uses the accent.
Row {
    id: root

    property int count: 0
    property int current: 0
    property int dotSize: 6

    signal picked(int index)

    spacing: Appearance.spacing.xs

    Repeater {
        model: root.count

        Rectangle {
            required property int index
            readonly property bool active: index === root.current

            width: active ? root.dotSize * 3 : root.dotSize
            height: root.dotSize
            radius: height / 2
            color: active ? Colors.primary : Colors.alpha(Colors.foreground, dotArea.containsMouse ? 0.5 : 0.25)

            Behavior on width {
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: Appearance.anim.normal
                }
            }

            MouseArea {
                id: dotArea
                anchors.fill: parent
                anchors.margins: -3
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(parent.index)
            }
        }
    }
}
