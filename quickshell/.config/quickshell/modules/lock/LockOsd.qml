import QtQuick
import qs.config
import qs.services
import qs.modules.bar

// Volume / brightness pill while locked. The bar's island is hidden under
// the lock surface, so the lock shows the same OSD at the island's place.
// The media keys keep working while locked (Hyprland binds with locked = true).
Rectangle {
    id: root

    property string kind: "volume"
    property bool shown: false

    function show(k) {
        kind = k;
        shown = true;
        hideTimer.restart();
    }

    width: osd.implicitWidth
    height: osd.implicitHeight
    radius: height / 2
    color: Colors.alpha(Colors.background, Appearance.island.backgroundOpacity)
    border.width: 1
    border.color: Colors.alpha(Colors.border, 0.6)

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.anim.normal
            easing.type: Appearance.anim.curve
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.morphCurve
            easing.overshoot: Appearance.anim.morphOvershoot
        }
    }

    Timer {
        id: hideTimer
        interval: Config.island.osdTimeout
        onTriggered: root.shown = false
    }

    Connections {
        target: Audio
        function onChanged() {
            root.show("volume");
        }
    }
    Connections {
        target: Brightness
        function onChanged() {
            root.show("brightness");
        }
    }

    OsdView {
        id: osd
        kind: root.kind
    }
}
