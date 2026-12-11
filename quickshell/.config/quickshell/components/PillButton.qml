import QtQuick
import qs.components
import qs.config
import qs.services

// Rounded text button with an optional leading icon. `highlighted` fills it
// with the accent; otherwise it sits on the container surface.
Rectangle {
    id: root

    property string icon: ""
    property string text: ""
    property bool highlighted: false
    property bool enabled: true
    property bool tabStop: TabNav.inside(root)
    property color accent: Colors.primary

    signal clicked

    implicitWidth: row.implicitWidth + Appearance.spacing.md * 2
    implicitHeight: 32
    radius: height / 2
    color: highlighted ? accent : Colors.surfaceContainer
    opacity: enabled ? 1 : 0.4
    activeFocusOnTab: tabStop && enabled

    Keys.onPressed: event => {
        if (tabStop && enabled && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
            event.accepted = true;
            clicked();
        }
    }

    FocusRing {
        id: ring
        radius: height / 2
    }

    readonly property color _fg: highlighted ? Colors.onAccent : Colors.foreground

    Behavior on color {
        ColorAnimation {
            duration: Appearance.anim.normal
        }
    }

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

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Appearance.spacing.xs

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.icon !== ""
            icon: root.icon
            color: root._fg
            font.pixelSize: Appearance.font.size.normal + 1
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text !== ""
            text: root.text
            color: root._fg
            font.pixelSize: Appearance.font.size.small + 1
            font.weight: Appearance.font.weight.semibold
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.tabStop)
                ring.byMouse();
            root.clicked();
        }
    }
}
