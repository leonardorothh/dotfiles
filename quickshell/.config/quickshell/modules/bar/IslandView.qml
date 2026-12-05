import QtQuick
import qs.config

// Wrapper for one island state: centered horizontally at its own size,
// fades and scales in when active, out when not.
Item {
    id: root

    property bool active: false
    // Switch without motion.
    property bool instant: false
    default property alias content: holder.data

    anchors.horizontalCenter: parent.horizontalCenter
    width: holder.childrenRect.width
    height: holder.childrenRect.height

    opacity: active ? 1 : 0
    scale: active ? 1 : 0.94
    visible: opacity > 0
    enabled: active

    Behavior on opacity {
        enabled: !root.instant
        NumberAnimation {
            // Fade in a bit slower than out, so the outgoing view clears first.
            duration: root.active ? Appearance.anim.normal : Appearance.anim.fast
            easing.type: Appearance.anim.curve
        }
    }
    Behavior on scale {
        enabled: !root.instant
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.curve
        }
    }

    Item {
        id: holder
        anchors.fill: parent
    }
}
