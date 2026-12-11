import QtQuick
import qs.components
import qs.config
import qs.services
import qs.modules.bar

// The lock screen's island. The bar's own island is hidden under the lock
// surface, so this one takes its place:
//   rest      pill with a padlock, the user's picture and name
//   password  the same pill, with the password field in place of the name
//   osd       volume / brightness (the media keys work while locked)
//   alert     charger, battery and idle warnings
IslandShape {
    id: root

    // The LockScreen scope; `lock.view` says what to show.
    required property var lock
    readonly property string current: lock.view.current

    readonly property bool identity: current === "rest" || current === "password"
    // What to say under the island ("" outside the password state).
    readonly property string message: current === "password" ? pill.message : ""

    width: {
        switch (current) {
        case "osd":
            return Math.max(Appearance.lock.pillWidth, osd.implicitWidth);
        case "alert":
            return Math.max(Appearance.lock.pillWidth, alert.implicitWidth);
        default:
            return pill.implicitWidth;
        }
    }
    height: {
        switch (current) {
        case "osd":
            return osd.implicitHeight;
        case "alert":
            return alert.implicitHeight;
        default:
            return pill.implicitHeight;
        }
    }
    radius: height / 2
    danger: current === "password" && pill.hasError
    hovered: current === "rest" && restHover.hovered

    Behavior on width {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.morphCurve
            easing.overshoot: Appearance.anim.morphOvershoot
        }
    }
    Behavior on height {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.morphCurve
            easing.overshoot: Appearance.anim.morphOvershoot
        }
    }
    // Wrong password: the whole island shakes.
    property real shakeX: 0
    transform: Translate {
        x: root.shakeX
    }

    Connections {
        target: root.lock
        function onFailSerialChanged() {
            shake.restart();
        }
    }

    SequentialAnimation {
        id: shake
        readonly property int d: Appearance.lock.shakeDistance
        readonly property int t: 50
        NumberAnimation { target: root; property: "shakeX"; to: -shake.d; duration: shake.t }
        NumberAnimation { target: root; property: "shakeX"; to: shake.d; duration: shake.t }
        NumberAnimation { target: root; property: "shakeX"; to: -shake.d * 0.6; duration: shake.t }
        NumberAnimation { target: root; property: "shakeX"; to: shake.d * 0.6; duration: shake.t }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: shake.t }
    }

    // One view of the island; fades in when it is the current one.
    component Fade: Item {
        property string name
        opacity: root.current === name ? 1 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        width: implicitWidth
        height: implicitHeight

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.normal
                easing.type: Appearance.anim.curve
            }
        }
    }

    // ---- Name / password --------------------------------------------------

    // Faded, never hidden: the password field inside keeps the keyboard.
    IdentityPill {
        id: pill
        lock: root.lock
        typing: root.current === "password"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: implicitWidth
        height: implicitHeight
        opacity: root.identity ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.normal
                easing.type: Appearance.anim.curve
            }
        }
    }

    // ---- Volume / brightness, alerts --------------------------------------

    Fade {
        name: "osd"
        implicitWidth: Math.max(Appearance.lock.pillWidth, osd.implicitWidth)
        implicitHeight: osd.implicitHeight
        visible: opacity > 0

        OsdView {
            id: osd
            width: parent.width
            height: implicitHeight
            kind: root.lock.view.osdKind
        }
    }

    Fade {
        name: "alert"
        implicitWidth: Math.max(Appearance.lock.pillWidth, alert.implicitWidth)
        implicitHeight: alert.implicitHeight
        visible: opacity > 0

        AlertView {
            id: alert
            width: parent.width
            height: implicitHeight
        }
    }

    // ---- Click to type ----------------------------------------------------

    HoverHandler {
        id: restHover
    }

    MouseArea {
        anchors.fill: parent
        visible: root.current !== "password"
        cursorShape: Qt.PointingHandCursor
        onClicked: root.lock.view.reveal()
    }
}
