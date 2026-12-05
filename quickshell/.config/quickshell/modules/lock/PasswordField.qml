import QtQuick
import "LockLogic.js" as Logic
import qs.components
import qs.config
import qs.services

// Password pill with the submit arrow, and the error under it. Enter submits,
// Esc clears and closes the card. The text input keeps keyboard focus the
// whole time the surface is shown, also while the card is not visible.
Item {
    id: root

    required property var lock

    // The submit arrow takes clicks (only while the card is shown).
    property bool clickable: true
    readonly property bool hasError: lock.error !== "" || Faillock.locked

    implicitWidth: Appearance.lock.fieldWidth
    implicitHeight: Appearance.lock.fieldHeight + (hasError ? message.implicitHeight + Appearance.spacing.sm : 0)

    // Shared state cleared from outside (wrong password, reset): mirror it.
    Connections {
        target: root.lock
        function onPasswordChanged() {
            if (input.text !== root.lock.password)
                input.text = root.lock.password;
        }
        function onFailSerialChanged() {
            root.lock.view.reveal();
        }
    }

    // ---- Field ------------------------------------------------------------

    Rectangle {
        id: pill
        width: parent.width
        height: Appearance.lock.fieldHeight
        radius: height / 2
        color: Colors.alpha(Colors.foreground, 0.14)
        border.width: 1
        border.color: root.hasError ? Colors.red : (input.activeFocus ? Colors.alpha(Colors.primary, 0.7) : Colors.alpha(Colors.foreground, 0.2))

        Behavior on border.color {
            ColorAnimation {
                duration: Appearance.anim.fast
            }
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Appearance.spacing.lg
            anchors.rightMargin: Appearance.spacing.lg + submitIcon.width
            verticalAlignment: TextInput.AlignVCenter
            horizontalAlignment: TextInput.AlignHCenter
            focus: true
            echoMode: TextInput.Password
            passwordCharacter: "●"
            passwordMaskDelay: 0
            color: Colors.foreground
            selectionColor: Colors.alpha(Colors.primary, 0.4)
            font.family: Appearance.font.text
            font.pixelSize: Appearance.font.size.normal
            font.letterSpacing: 2
            readOnly: root.lock.busy || root.lock.unlocking
            // No clipboard paste into the lock: nothing useful, more surface.
            persistentSelection: false
            clip: true

            // Any key (including Shift alone) reveals the field.
            Keys.onPressed: event => {
                root.lock.view.reveal();
                if (!Logic.acceptsKey(event.isAutoRepeat, event.key)) {
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    root.lock.password = "";
                    root.lock.error = "";
                    root.lock.view.dismiss();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.lock.submit();
                    event.accepted = true;
                } else if (event.matches(StandardKey.Paste)) {
                    event.accepted = true;
                }
            }

            onTextChanged: {
                if (root.lock.password !== text)
                    root.lock.password = text;
                if (text.length > 0 && root.lock.error !== "" && !root.lock.busy)
                    root.lock.error = "";
            }

            // Keep focus even after clicks elsewhere on the surface.
            onActiveFocusChanged: if (!activeFocus)
                forceActiveFocus()
            Component.onCompleted: forceActiveFocus()
        }

        // Submit arrow, or a spinner-like pulse while PAM checks.
        Icon {
            id: submitIcon
            anchors.right: parent.right
            anchors.rightMargin: Appearance.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            icon: root.lock.busy ? "\u{f0772}" : "\u{f0054}" // dots-horizontal / arrow-right-circle
            color: input.text.length > 0 ? Colors.foreground : Colors.alpha(Colors.foreground, 0.4)

            SequentialAnimation on opacity {
                running: root.lock.busy
                loops: Animation.Infinite
                onStopped: submitIcon.opacity = 1
                NumberAnimation { to: 0.3; duration: Appearance.anim.slow }
                NumberAnimation { to: 1; duration: Appearance.anim.slow }
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                visible: root.clickable
                cursorShape: Qt.PointingHandCursor
                onClicked: root.lock.submit()
            }
        }
    }

    // ---- Message ----------------------------------------------------------

    StyledText {
        id: message
        anchors.top: pill.bottom
        anchors.topMargin: Appearance.spacing.sm
        width: parent.width
        wrapMode: Text.WordWrap
        visible: root.hasError
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance.font.size.small
        color: Colors.red
        text: {
            // A faillock lockout (from sudo, polkit or here) refuses every
            // password until it ends: say so, with a countdown.
            if (Faillock.locked)
                return Faillock.message;
            if (!root.hasError)
                return "";
            // pam_faillock locks the account after 3 failures by default.
            if (root.lock.failures > 0 && root.lock.error.indexOf("locked") < 0)
                return root.lock.error + " (" + root.lock.failures + (root.lock.failures === 1 ? " attempt)" : " attempts)");
            return root.lock.error;
        }
    }
}
