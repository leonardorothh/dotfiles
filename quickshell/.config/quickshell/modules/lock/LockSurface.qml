import QtQuick
import QtQuick.Effects
import qs.components
import qs.config
import qs.services

// What one monitor shows while locked (macOS-like):
//   blurred, dimmed wallpaper; date + big clock top center; the playing
//   track under the clock; avatar, name and "press any key" hint at the
//   bottom (the hint turns into the password field on the first key);
//   power buttons bottom right; volume / brightness pill at the top while
//   the media keys are used.
Item {
    id: root

    // The LockScreen scope: password, busy, error, submit(), ...
    required property var lock

    // Fade in when locking, out after a successful unlock.
    opacity: shown && !lock.unlocking ? 1 : 0
    property bool shown: false
    Component.onCompleted: shown = true

    Behavior on opacity {
        NumberAnimation {
            duration: Appearance.anim.slow
            easing.type: Appearance.anim.curve
        }
    }

    // ---- Background -------------------------------------------------------

    Image {
        id: wallpaper
        anchors.fill: parent
        source: Wallpaper.current ? "file://" + Wallpaper.current : ""
        sourceSize.width: root.width
        sourceSize.height: root.height
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: Appearance.lock.blur
        blurMax: Appearance.lock.blurMax
        // Edges stay sharp-colored instead of fading to transparent.
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Appearance.lock.dim)
    }

    // ---- Clock ------------------------------------------------------------

    Column {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Appearance.lock.clockTop
        spacing: -Appearance.spacing.sm

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Time.dateLong
            font.family: Appearance.font.display
            font.pixelSize: Appearance.lock.dateSize
            font.weight: Appearance.font.weight.semibold
            color: Colors.alpha(Colors.foreground, 0.85)
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Time.timeShort
            font.family: Appearance.font.display
            font.pixelSize: Appearance.lock.clockSize
            font.weight: Appearance.font.weight.bold
            color: Colors.alpha(Colors.foreground, 0.85)
        }
    }

    LockMedia {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: clock.bottom
        anchors.topMargin: Appearance.spacing.xl
    }

    // ---- User and password ------------------------------------------------

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Appearance.lock.bottomMargin
        spacing: Appearance.spacing.sm

        Avatar {
            anchors.horizontalCenter: parent.horizontalCenter
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Settings.displayName
            font.pixelSize: Appearance.lock.nameSize
            font.weight: Appearance.font.weight.semibold
        }

        PasswordField {
            anchors.horizontalCenter: parent.horizontalCenter
            lock: root.lock
        }
    }

    // ---- Volume / brightness ----------------------------------------------

    LockOsd {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: BarSettings.notch ? 0 : Appearance.lock.osdTop
    }

    // ---- Corners ----------------------------------------------------------

    LockPower {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: Appearance.lock.edgeMargin
    }
}
