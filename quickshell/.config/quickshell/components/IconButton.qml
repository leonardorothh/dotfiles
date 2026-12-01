import QtQuick
import qs.config
import qs.services

// Round icon button with hover and press feedback.
Item {
    id: root

    property alias icon: glyph.icon
    property alias iconSize: glyph.font.pixelSize
    property color color: Colors.foreground
    property bool enabled: true
    property int size: 28

    signal clicked

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Colors.foreground
        opacity: area.pressed ? 0.16 : (area.containsMouse ? 0.08 : 0)

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }
    }

    Icon {
        id: glyph
        anchors.centerIn: parent
        color: root.color
        scale: area.pressed ? 0.88 : 1

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.anim.fast
                easing.type: Appearance.anim.curve
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
