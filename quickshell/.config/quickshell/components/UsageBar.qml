import QtQuick
import qs.config
import qs.services

// Static usage bar (memory, disks). Turns red from `warnAt`.
Item {
    id: root

    property real fraction: 0 // 0..1
    property real warnAt: 0.9

    readonly property real _f: Math.max(0, Math.min(1, fraction))

    implicitHeight: 6
    implicitWidth: 120

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Colors.alpha(Colors.foreground, 0.08)
    }

    Rectangle {
        height: parent.height
        width: Math.max(height, parent.width * root._f)
        visible: root._f > 0
        radius: height / 2
        color: root._f >= root.warnAt ? Colors.red : Colors.primary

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
    }
}
