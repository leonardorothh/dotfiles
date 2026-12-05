import QtQuick
import qs.components
import qs.config
import qs.services
import qs.modules.bar

// The lock screen's island. The bar's own island is hidden under the lock
// surface, so this one takes its place:
//   rest      pill with a lock icon, the user's picture and name
//   password  card with the picture, the name and the password field
//   osd       volume / brightness (the media keys work while locked)
//   alert     charger, battery and idle warnings
IslandShape {
    id: root

    // The LockScreen scope; `lock.view` says what to show.
    required property var lock
    readonly property string current: lock.view.current

    // Height of the open card, so the clock can move out of its way.
    readonly property int cardHeight: card.implicitHeight + Appearance.lock.cardPad * 2

    readonly property int restHeight: Math.max(Appearance.island.pillHeight, Appearance.lock.pillAvatar + Appearance.spacing.sm)

    width: {
        switch (current) {
        case "password":
            return Appearance.lock.cardWidth;
        case "osd":
            return Math.max(Appearance.lock.pillWidth, osd.implicitWidth);
        case "alert":
            return Math.max(Appearance.lock.pillWidth, alert.implicitWidth);
        default:
            return Math.max(Appearance.lock.pillWidth, pill.implicitWidth + Appearance.island.pillPadding * 2);
        }
    }
    height: {
        switch (current) {
        case "password":
            return cardHeight;
        case "osd":
            return osd.implicitHeight;
        case "alert":
            return alert.implicitHeight;
        default:
            return restHeight;
        }
    }
    radius: current === "password" ? Appearance.rounding.large + 6 : height / 2
    danger: current === "password" && field.hasError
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
    Behavior on radius {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.curve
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

    // ---- Rest -------------------------------------------------------------

    Fade {
        name: "rest"
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: pill.implicitWidth
        implicitHeight: pill.implicitHeight
        visible: opacity > 0

        Row {
            id: pill
            spacing: Appearance.spacing.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                icon: "\u{f033e}" // lock
                color: Colors.alpha(Colors.foreground, 0.7)
            }
            Avatar {
                anchors.verticalCenter: parent.verticalCenter
                size: Appearance.lock.pillAvatar
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Appearance.lock.fieldWidth)
                elide: Text.ElideRight
                text: Settings.displayName
                font.weight: Appearance.font.weight.semibold
            }
        }
    }

    // ---- Password ---------------------------------------------------------

    // Never hidden or disabled: the field inside keeps the keyboard in every
    // state, so the first key typed already goes into the password.
    Fade {
        name: "password"
        y: Appearance.lock.cardPad
        implicitWidth: card.implicitWidth
        implicitHeight: card.implicitHeight

        Column {
            id: card
            spacing: Appearance.spacing.sm

            Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                size: Appearance.lock.cardAvatar
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, field.width)
                elide: Text.ElideRight
                text: Settings.displayName
                font.pixelSize: Appearance.lock.nameSize
                font.weight: Appearance.font.weight.semibold
            }
            PasswordField {
                id: field
                lock: root.lock
                width: Appearance.lock.cardWidth - Appearance.lock.cardPad * 2
                clickable: root.current === "password"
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
