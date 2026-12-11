import QtQuick
import QtQuick.Effects
import qs.components
import qs.config
import qs.services

// What one monitor shows while locked (macOS-like):
//   blurred, dimmed wallpaper; the island at the top (user, password field,
//   volume / brightness, alerts); date + big clock top center; the playing
//   track under the clock; "press any key" hint at the bottom; power buttons
//   bottom right.
Item {
    id: root

    // The LockScreen scope: password, busy, error, submit(), ...
    required property var lock

    // Fade in when locking, out after a successful unlock. The fade waits
    // for the wallpaper: until it decodes (up to a second when it is not
    // cached, e.g. after a suspend) the surface is black, and the dark
    // island vanished into it, leaving only the name and the picture.
    opacity: shown && !lock.leaving ? 1 : 0
    property bool shown: false
    // The image starts as Null and only then turns Loading: wait for an end.
    readonly property bool backgroundReady: wallpaper.source == "" || wallpaper.status === Image.Ready || wallpaper.status === Image.Error
    onBackgroundReadyChanged: if (backgroundReady)
        shown = true
    Component.onCompleted: if (backgroundReady)
        shown = true

    // Never wait on a slow or stuck image for long.
    Timer {
        interval: Appearance.lock.backgroundWaitMs
        running: !root.shown
        onTriggered: root.shown = true
    }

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

        Behavior on anchors.topMargin {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.curve
            }
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Time.dateLong
            font.family: Appearance.font.display
            font.pixelSize: Appearance.lock.dateSize
            font.weight: Appearance.font.weight.semibold
            color: Colors.alpha(Colors.overImage, 0.9)
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Time.timeShort
            font.family: Appearance.font.display
            font.pixelSize: Appearance.lock.clockSize
            font.weight: Appearance.font.weight.bold
            color: Colors.alpha(Colors.overImage, 0.9)
        }
    }

    LockMedia {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: clock.bottom
        anchors.topMargin: Appearance.spacing.xl
    }

    // ---- Hint -------------------------------------------------------------

    StyledText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Appearance.lock.bottomMargin
        text: I18n.tr("Press any key to enter password")
        font.pixelSize: Appearance.font.size.small
        color: Colors.alpha(Colors.overImage, 0.75)
        opacity: root.lock.view.revealed ? 0 : 1
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.anim.normal
            }
        }
    }

    // ---- Island -----------------------------------------------------------

    LockIsland {
        id: island
        lock: root.lock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: BarSettings.notch ? 0 : Appearance.lock.islandTop
    }

    // Wrong password, lockout.
    StyledText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: island.bottom
        anchors.topMargin: Appearance.spacing.sm
        text: island.message
        font.pixelSize: Appearance.font.size.small
        color: Colors.overImage
    }

    // ---- Corners ----------------------------------------------------------

    LockPower {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: Appearance.lock.edgeMargin
    }
}
