import QtQuick
import "LockLogic.js" as Logic
import qs.components
import qs.config
import qs.services

// The password input of the island pill, with the submit arrow. Enter submits,
// Esc clears and closes the field. The text input keeps keyboard focus the
// whole time the surface is shown, also while the field is not visible.
// `message` is what the surface shows under the island.
Item {
    id: root

    required property var lock

    // Space kept free on both sides, so the dots stay centred in the pill.
    property int sideMargin: Appearance.spacing.lg
    // The submit arrow takes clicks (only while the field is shown).
    property bool clickable: true
    readonly property bool hasError: lock.error !== "" || Faillock.locked

    readonly property string message: {
        // A faillock lockout (from sudo, polkit or here) refuses every
        // password until it ends: say so, with a countdown.
        if (Faillock.locked)
            return Faillock.message;
        if (lock.error === "")
            return lock.prompt ?? "";
        // pam_faillock locks the account after 3 failures by default.
        if (lock.failures > 0 && lock.error.indexOf("locked") < 0)
            return lock.error + " (" + lock.failures + (lock.failures === 1 ? " attempt)" : " attempts)");
        return lock.error;
    }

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

    StyledText {
        anchors.centerIn: input
        // A second question from PAM is shown under the island instead.
        visible: input.length === 0 && !root.lock.prompt
        text: I18n.tr("Password")
        color: Colors.foregroundMuted
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: root.sideMargin
        anchors.rightMargin: root.sideMargin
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

        // No caret over the placeholder.
        cursorDelegate: Rectangle {
            width: 1
            color: Colors.primary
            visible: input.length > 0 && !input.readOnly
        }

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
        anchors.rightMargin: Appearance.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        icon: root.lock.busy ? "\u{f0772}" : "\u{f0054}" // dots-horizontal / arrow-right-circle
        // Faded through the colour, so the busy pulse owns the opacity.
        color: input.length > 0 || root.lock.busy ? Colors.foreground : "transparent"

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
            visible: root.clickable && input.length > 0
            cursorShape: Qt.PointingHandCursor
            onClicked: root.lock.submit()
        }
    }
}
