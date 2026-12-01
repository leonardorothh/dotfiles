import QtQuick
import qs.config
import qs.services

// Quick toggle: icon, title and status line. Filled with the accent when on.
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string status: ""
    property bool checked: false
    property bool available: true

    signal toggled

    implicitHeight: 52
    radius: Appearance.rounding.large
    color: checked ? Colors.primary : Colors.surfaceContainer
    opacity: available ? 1 : 0.5

    readonly property color _fg: checked ? Colors.onAccent : Colors.foreground

    Behavior on color {
        ColorAnimation {
            duration: Appearance.anim.normal
        }
    }

    // Hover / press overlay.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: root._fg
        opacity: area.pressed ? 0.14 : (area.containsMouse ? 0.07 : 0)

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.fast
            }
        }
    }

    Rectangle {
        id: badge
        anchors.left: parent.left
        anchors.leftMargin: Appearance.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 36
        radius: height / 2
        color: root.checked ? Colors.alpha(Colors.onAccent, 0.12) : Colors.alpha(Colors.foreground, 0.06)

        Icon {
            anchors.centerIn: parent
            icon: root.icon
            color: root._fg
        }
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: Appearance.spacing.sm
        anchors.right: parent.right
        anchors.rightMargin: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter

        StyledText {
            width: parent.width
            text: root.title
            color: root._fg
            font.weight: Appearance.font.weight.semibold
        }
        StyledText {
            width: parent.width
            text: root.status
            color: root.checked ? Colors.alpha(Colors.onAccent, 0.75) : Colors.foregroundMuted
            font.pixelSize: Appearance.font.size.small
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
