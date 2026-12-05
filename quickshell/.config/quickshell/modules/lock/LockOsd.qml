import QtQuick
import qs.config
import qs.services
import qs.modules.bar

// Volume / brightness pill and system alerts while locked. The bar's island
// is hidden under the lock surface, so the lock shows the same views at the
// island's place. The media keys keep working while locked (Hyprland binds
// with locked = true).
Rectangle {
    id: root

    property string kind: "volume"
    // What arrived last: "osd" | "alert". A countdown or a critical alert
    // wins over the OSD in any case.
    property string latest: "alert"
    readonly property bool alertShown: Alerts.kind !== "" && (Alerts.preempts || latest === "alert" || !hideTimer.running)
    readonly property bool shown: alertShown || hideTimer.running
    // Kept during the fade-out, so the content does not switch under it.
    property bool showingAlert: false

    Binding {
        target: root
        property: "showingAlert"
        value: root.alertShown
        when: root.shown
        restoreMode: Binding.RestoreNone
    }

    function show(k) {
        kind = k;
        latest = "osd";
        hideTimer.restart();
    }

    width: showingAlert ? alert.implicitWidth : osd.implicitWidth
    height: showingAlert ? alert.implicitHeight : osd.implicitHeight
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
    }

    Connections {
        target: Alerts
        function onRaised() {
            root.latest = "alert";
        }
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
        visible: !root.showingAlert
        kind: root.kind
    }
    AlertView {
        id: alert
        visible: root.showingAlert
    }
}
