import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/CommandHighlight.js" as Highlight

// Password prompt shown by the island in its "auth" mode, for polkit and
// sudo alike (see services/Auth.qml).
//   header   app icon (or a lock), title, message
//   details  polkit action id or the sudo command (folds open)
//   field    password; Enter submits, Esc cancels; shakes on a wrong password
//   buttons  Cancel, Authenticate
Item {
    id: root

    // Set by the island: true while this view is the one shown.
    property bool shown: false
    // Details start open for sudo (the command is the useful part) and
    // folded for polkit (the action id is mostly noise).
    property bool detailsOpen: false

    implicitWidth: Appearance.auth.width
    implicitHeight: column.implicitHeight + Appearance.spacing.lg * 2

    function reset() {
        input.text = "";
        detailsOpen = Auth.kind === "sudo";
        if (shown)
            input.forceActiveFocus();
    }

    onShownChanged: if (shown)
        reset()
    // Already shown when created (a prompt pending across a config reload).
    Component.onCompleted: if (shown)
        reset()

    Connections {
        target: Auth
        function onKindChanged() {
            root.reset();
        }
        function onFailSerialChanged() {
            input.text = "";
            shake.restart();
            if (root.shown)
                input.forceActiveFocus();
        }
        // A new sudo request from the same command (retry) keeps the view.
        function onSudoChanged() {
            input.text = "";
        }
    }

    Column {
        id: column
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.spacing.lg
        anchors.leftMargin: Appearance.spacing.xl
        anchors.rightMargin: Appearance.spacing.xl
        spacing: Appearance.spacing.md

        // ---- Header -------------------------------------------------------

        Row {
            width: parent.width
            spacing: Appearance.spacing.md

            AppIcon {
                id: appIcon
                anchors.verticalCenter: parent.verticalCenter
                size: Appearance.auth.iconSize
                source: Auth.iconName
                fallback: Auth.kind === "sudo" ? "\u{f018d}" : "\u{f033e}" // console / lock
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - appIcon.width - parent.spacing
                spacing: 2

                StyledText {
                    width: parent.width
                    text: Auth.title
                    font.pixelSize: Appearance.font.size.large
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    width: parent.width
                    text: Auth.message
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small + 1
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }
            }
        }

        // ---- Details ------------------------------------------------------

        Column {
            width: parent.width
            spacing: Appearance.spacing.xs
            visible: Auth.detail !== ""

            Item {
                width: detailsToggle.implicitWidth
                height: detailsToggle.implicitHeight

                Row {
                    id: detailsToggle
                    spacing: 2

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Details")
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: root.detailsOpen ? "\u{f0143}" : "\u{f0140}" // chevron-up / down
                        color: Colors.foregroundMuted
                        font.pixelSize: Appearance.font.size.small + 2
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.detailsOpen = !root.detailsOpen
                }
            }

            Rectangle {
                width: parent.width
                height: detailText.implicitHeight + Appearance.spacing.sm * 2
                visible: root.detailsOpen
                radius: Appearance.rounding.normal
                color: Colors.surfaceContainer

                Text {
                    id: detailText
                    anchors.fill: parent
                    anchors.margins: Appearance.spacing.sm
                    anchors.leftMargin: Appearance.spacing.md
                    anchors.rightMargin: Appearance.spacing.md
                    // The sudo command in colors; polkit's action id as is.
                    textFormat: Auth.kind === "sudo" ? Text.StyledText : Text.PlainText
                    text: Auth.kind === "sudo" ? Highlight.markup(Auth.detail, {
                        command: String(Colors.primary),
                        option: String(Colors.foregroundMuted),
                        string: String(Colors.green),
                        operator: String(Colors.red),
                        path: String(Colors.secondary)
                    }, 300) : Auth.detail
                    color: Colors.foreground
                    font.family: Appearance.font.mono
                    font.weight: Font.Bold
                    font.pixelSize: Appearance.font.size.normal
                    wrapMode: Text.WrapAnywhere
                    // Never cut what is about to run as root: long commands
                    // are shortened by markup(), which says how much.
                    maximumLineCount: Auth.kind === "sudo" ? 12 : 4
                    elide: Auth.kind === "sudo" ? Text.ElideNone : Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                }
            }
        }

        // ---- Field --------------------------------------------------------

        Rectangle {
            id: field
            width: parent.width
            height: Appearance.auth.fieldHeight
            radius: height / 2
            color: Colors.surfaceContainer
            border.width: 1
            border.color: Auth.error !== "" || Faillock.locked ? Colors.red : (input.activeFocus ? Colors.alpha(Colors.primary, 0.7) : Colors.alpha(Colors.foreground, 0.12))

            property real shakeX: 0
            transform: Translate {
                x: field.shakeX
            }

            Behavior on border.color {
                ColorAnimation {
                    duration: Appearance.anim.fast
                }
            }

            SequentialAnimation {
                id: shake
                readonly property int d: Appearance.auth.shakeDistance
                readonly property int t: 50
                NumberAnimation { target: field; property: "shakeX"; to: -shake.d; duration: shake.t }
                NumberAnimation { target: field; property: "shakeX"; to: shake.d; duration: shake.t }
                NumberAnimation { target: field; property: "shakeX"; to: -shake.d * 0.6; duration: shake.t }
                NumberAnimation { target: field; property: "shakeX"; to: shake.d * 0.6; duration: shake.t }
                NumberAnimation { target: field; property: "shakeX"; to: 0; duration: shake.t }
            }

            Icon {
                id: keyIcon
                anchors.left: parent.left
                anchors.leftMargin: Appearance.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                icon: "\u{f0306}" // key-variant
                color: Colors.foregroundMuted
                font.pixelSize: Appearance.font.size.normal + 2

                // Pulses while the password is checked.
                SequentialAnimation on opacity {
                    running: Auth.busy && root.shown
                    loops: Animation.Infinite
                    onStopped: keyIcon.opacity = 1
                    NumberAnimation { to: 0.3; duration: Appearance.anim.slow }
                    NumberAnimation { to: 1; duration: Appearance.anim.slow }
                }
            }

            TextInput {
                id: input
                anchors.left: keyIcon.right
                anchors.leftMargin: Appearance.spacing.sm
                anchors.right: parent.right
                anchors.rightMargin: Appearance.spacing.lg
                anchors.verticalCenter: parent.verticalCenter
                echoMode: Auth.echo ? TextInput.Normal : TextInput.Password
                passwordCharacter: "●"
                passwordMaskDelay: 0
                color: Colors.foreground
                selectionColor: Colors.alpha(Colors.primary, 0.4)
                selectedTextColor: Colors.foreground
                font.family: Appearance.font.text
                // Smaller while masked: the dots look big at the body size.
                font.pixelSize: Auth.echo ? Appearance.font.size.normal : Appearance.font.size.small
                renderType: Text.NativeRendering
                readOnly: Auth.busy
                clip: true
                focus: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        Auth.submit(input.text);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        Auth.cancel();
                        event.accepted = true;
                    }
                }
                onTextChanged: if (text.length > 0 && Auth.error !== "" && !Auth.busy)
                    Auth.error = ""

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text.length === 0
                    text: Auth.busy ? I18n.tr("Checking…") : Auth.prompt
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.normal
                    font.weight: Appearance.font.weight.regular
                }
            }

            // Clicking the field takes the keyboard back after a click outside.
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onPressed: mouse => {
                    input.forceActiveFocus();
                    mouse.accepted = false;
                }
            }
        }

        // ---- Error + buttons ----------------------------------------------

        // Own line, so long messages (faillock lockout) are not cut.
        StyledText {
            width: parent.width
            // A faillock lockout explains every failure while it lasts.
            visible: text !== ""
            text: Faillock.message || Auth.error
            color: Colors.red
            font.pixelSize: Appearance.font.size.small
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }

        Row {
            anchors.right: parent.right
            spacing: Appearance.spacing.sm

            PillButton {
                text: I18n.tr("Cancel")
                onClicked: Auth.cancel()
            }
            PillButton {
                text: I18n.tr("Authenticate")
                highlighted: true
                enabled: !Auth.busy && input.text.length > 0
                onClicked: Auth.submit(input.text)
            }
        }
    }
}
