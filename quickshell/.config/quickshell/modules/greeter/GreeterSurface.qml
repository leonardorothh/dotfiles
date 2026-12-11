import QtQuick
import QtQuick.Effects
import qs.components
import qs.config
import qs.services
import qs.modules.lock
import "GreeterLogic.js" as Logic

// What one monitor shows at boot. The lock screen's layout: blurred
// wallpaper, the island at the top with the password, date and clock under
// it, power buttons bottom right. Added here: user list, session and
// keyboard layout.
Item {
    id: root

    // The Greeter scope: auth, users, user, sessions, session, ...
    required property var greeter
    readonly property var auth: greeter.auth

    opacity: shown && !auth.leaving ? 1 : 0
    property bool shown: false
    readonly property bool backgroundReady: wallpaper.status === Image.Ready || wallpaper.status === Image.Error
    onBackgroundReadyChanged: if (backgroundReady)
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

    // Keys the password field leaves alone.
    Keys.onUpPressed: greeter.stepUser(-1)
    Keys.onDownPressed: greeter.stepUser(1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F2) {
            greeter.stepSession(1);
            event.accepted = true;
        }
    }

    // ---- Background -------------------------------------------------------

    Image {
        id: wallpaper
        anchors.fill: parent
        // The user's own wallpaper; the shipped one when it was not exported.
        property bool fallback: false
        readonly property string own: root.greeter.userFile("wallpaper")
        onOwnChanged: fallback = false
        source: fallback || own === "" ? root.greeter.defaultWallpaper : own
        onStatusChanged: if (status === Image.Error && !fallback)
            fallback = true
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
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Appearance.lock.dim)
    }

    // ---- Island -----------------------------------------------------------

    IslandShape {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: BarSettings.notch ? 0 : Appearance.lock.islandTop
        width: pill.implicitWidth
        height: pill.implicitHeight
        radius: height / 2
        danger: pill.hasError

        // Wrong password: the whole island shakes.
        property real shakeX: 0
        transform: Translate {
            x: island.shakeX
        }

        IdentityPill {
            id: pill
            anchors.fill: parent
            lock: root.auth
            typing: !root.auth.unlocking && (root.auth.revealed || root.auth.password.length > 0 || root.auth.busy || root.auth.prompt !== "" || hasError)
            name: root.greeter.displayName
            avatarSource: root.greeter.userFile("face")
        }

        MouseArea {
            anchors.fill: parent
            visible: !pill.typing
            cursorShape: Qt.PointingHandCursor
            onClicked: root.auth.view.reveal()
        }
    }

    // Wrong password, lockout or a second question from PAM.
    StyledText {
        id: message
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: island.bottom
        anchors.topMargin: Appearance.spacing.sm
        text: pill.message
        textFormat: Text.PlainText
        font.pixelSize: Appearance.font.size.small
        color: Colors.overImage
    }

    SequentialAnimation {
        id: shake
        readonly property int d: Appearance.lock.shakeDistance
        readonly property int t: 50
        NumberAnimation { target: island; property: "shakeX"; to: -shake.d; duration: shake.t }
        NumberAnimation { target: island; property: "shakeX"; to: shake.d; duration: shake.t }
        NumberAnimation { target: island; property: "shakeX"; to: -shake.d * 0.6; duration: shake.t }
        NumberAnimation { target: island; property: "shakeX"; to: shake.d * 0.6; duration: shake.t }
        NumberAnimation { target: island; property: "shakeX"; to: 0; duration: shake.t }
    }

    Connections {
        target: root.auth
        function onFailSerialChanged() {
            shake.restart();
        }
    }

    // ---- Clock ------------------------------------------------------------

    Column {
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

    // ---- Users ------------------------------------------------------------

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Appearance.lock.edgeMargin
        spacing: Appearance.spacing.lg
        visible: root.greeter.users.length > 1

        Repeater {
            model: root.greeter.users

            Column {
                id: account
                required property var modelData
                readonly property bool current: root.greeter.user?.name === modelData.name
                spacing: Appearance.spacing.xs
                opacity: current || accountArea.containsMouse ? 1 : 0.65

                Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: Appearance.lock.powerButton
                    source: root.greeter.fileOf(account.modelData.name, "face")

                    MouseArea {
                        id: accountArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.greeter.selectUser(account.modelData)
                    }
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: account.modelData.fullName || account.modelData.name
                    textFormat: Text.PlainText
                    font.pixelSize: Appearance.font.size.small
                    color: account.current ? Colors.overImage : Colors.alpha(Colors.overImage, 0.8)
                }
            }
        }
    }

    // ---- Corners ----------------------------------------------------------

    Row {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: Appearance.lock.edgeMargin
        spacing: Appearance.spacing.sm

        GreeterPicker {
            icon: "\u{f0379}" // monitor
            text: root.greeter.session?.name ?? ""
            entries: root.greeter.sessions.map(s => s.name)
            currentIndex: root.greeter.sessions.indexOf(root.greeter.session)
            onPicked: index => root.greeter.session = root.greeter.sessions[index]
        }
        GreeterPicker {
            visible: root.greeter.layoutCount > 1
            icon: "\u{f030c}" // keyboard
            text: root.greeter.keymap
            onClicked: root.greeter.nextLayout()
        }
    }

    LockPower {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: Appearance.lock.edgeMargin
    }
}
