import QtQuick
import Quickshell
import Quickshell.Services.Greetd
import qs.config
import qs.services

// The greetd conversation. It has the interface PasswordField expects from
// the lock screen (password, busy, error, failures, submit(), view), so the
// same field serves both.
Scope {
    id: root

    property string user: ""
    // The command and environment of the chosen session.
    property var command: []
    property var environment: []

    property string password: ""
    property bool busy: false
    property string error: ""
    // A second question from PAM (one-time code, new password); "" otherwise.
    property string prompt: ""
    property int failures: 0
    property int failSerial: 0
    property bool unlocking: false
    // The screen is on its way out.
    property bool leaving: false
    // A key was pressed: the field stands in for the name.
    property bool revealed: false
    readonly property var view: ({
            reveal: function () {
                root.revealed = true;
                hideTimer.restart();
            },
            dismiss: function () {
                root.revealed = false;
                root.cancel();
            }
        })

    // PAM waits for an answer typed after `prompt` was shown.
    property bool _waiting: false
    property bool _passwordSent: false

    // About to hand over to the session.
    signal accepted

    function submit() {
        if (busy || unlocking || password.length === 0 || user === "")
            return;
        error = "";
        busy = true;
        if (_waiting) {
            _waiting = false;
            Greetd.respond(password);
            return;
        }
        _passwordSent = false;
        Greetd.createSession(user);
    }

    function cancel() {
        if (unlocking)
            return;
        if (Greetd.state !== GreetdState.Inactive)
            Greetd.cancelSession();
        _waiting = false;
        busy = false;
        prompt = "";
    }

    function fail(message) {
        cancel();
        error = message;
        failures++;
        failSerial++;
        password = "";
    }

    onUserChanged: {
        cancel();
        password = "";
        error = "";
        failures = 0;
        revealed = false;
    }

    // An empty field gives the name back.
    Timer {
        id: hideTimer
        interval: Appearance.lock.hideFieldMs
        onTriggered: if (root.password.length === 0 && !root.busy)
            root.revealed = false
    }

    Connections {
        target: Greetd

        function onAuthMessage(message: string, error: bool, responseRequired: bool, echoResponse: bool) {
            if (!responseRequired) {
                if (error)
                    root.error = message.trim();
                return;
            }
            if (!root._passwordSent) {
                root._passwordSent = true;
                Greetd.respond(root.password);
                return;
            }
            root.password = "";
            root.prompt = message.trim();
            root._waiting = true;
            root.busy = false;
        }

        function onAuthFailure(message: string) {
            root.fail(root.error || I18n.tr("Wrong password"));
        }

        function onError(message: string) {
            root.fail(I18n.tr("Authentication error: %1").arg(message));
        }

        function onReadyToLaunch() {
            root.unlocking = true;
            root.accepted();
            unlockTimer.restart();
        }
    }

    // Let the padlock open and the screen fade out first.
    Timer {
        id: unlockTimer
        interval: Appearance.anim.unlock
        onTriggered: {
            root.leaving = true;
            launchTimer.restart();
        }
    }
    Timer {
        id: launchTimer
        interval: Appearance.anim.slow
        onTriggered: Greetd.launch(root.command, root.environment, true)
    }
}
