import QtQuick
import qs.components
import qs.config
import qs.services

// On/off switch (macOS style): accent track with a round knob.
Item {
    id: root

    property bool checked: false
    property bool enabled: true
    property bool tabStop: TabNav.inside(root)

    signal toggled

    implicitWidth: 40
    implicitHeight: 22
    opacity: enabled ? 1 : 0.4
    activeFocusOnTab: tabStop && enabled

    Keys.onPressed: event => {
        if (tabStop && enabled && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
            toggled();
            event.accepted = true;
        }
    }

    FocusRing {
        id: ring
        radius: height / 2
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Colors.primary : Colors.alpha(Colors.foreground, 0.18)

        Behavior on color {
            ColorAnimation {
                duration: Appearance.anim.normal
            }
        }

        Rectangle {
            readonly property int inset: 2
            width: parent.height - inset * 2
            height: width
            radius: width / 2
            y: inset
            x: root.checked ? parent.width - width - inset : inset
            color: root.checked ? Colors.onAccent : Colors.foreground

            Behavior on x {
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.tabStop)
                ring.byMouse();
            root.toggled();
        }
    }
}
