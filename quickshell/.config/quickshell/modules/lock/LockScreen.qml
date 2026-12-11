import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.config
import qs.services

// Session lock (ext-session-lock). `Session.locked` drives it; only a
// password accepted by PAM unlocks. The PAM state lives here and is shared
// by the surfaces on every monitor, so typing on any screen works.
//
// Recovery if the shell ever dies while locked: switch to a TTY
// (Ctrl+Alt+F3), log in and run `qs -d` with WAYLAND_DISPLAY and
// HYPRLAND_INSTANCE_SIGNATURE set (the directory name under
// $XDG_RUNTIME_DIR/hypr). The new shell takes the orphaned lock back (services/Session.qml, allowed by
// Hyprland's misc.allow_session_lock_restore) and the password unlocks.
Scope {
    id: root

    // Shared state for the surfaces.
    property string password: ""
    property bool busy: pam.active
    property string error: ""
    property int failures: 0
    // Bumped on every failure so the surfaces can shake the field.
    property int failSerial: 0
    // PAM accepted the password: the padlock opens, then the surfaces fade out.
    property bool unlocking: false
    property bool leaving: false
    // What the island shows.
    readonly property LockViewState view: LockViewState {
        lock: root
    }

    function submit() {
        if (busy || unlocking || password.length === 0)
            return;
        error = "";
        if (!pam.start())
            fail(I18n.tr("Could not start authentication"));
    }

    function fail(message) {
        error = message;
        Faillock.refresh();
        failures++;
        failSerial++;
        password = "";
    }

    function reset() {
        password = "";
        error = "";
        failures = 0;
        unlocking = false;
        leaving = false;
        view.reset();
    }

    PamContext {
        id: pam
        config: "login"
        user: Settings.userName

        // pam_unix asks for the password; anything else (pam_faillock
        // "account is locked" ...) is shown as a message.
        onPamMessage: {
            if (responseRequired) {
                respond(root.password);
            } else if (messageIsError) {
                root.error = message;
            }
        }

        onCompleted: result => {
            if (result === PamResult.Success) {
                root.unlocking = true;
                unlockTimer.restart();
                return;
            }
            // Keep a faillock message if PAM sent one.
            const msg = root.error || (result === PamResult.MaxTries ? I18n.tr("Too many attempts") : I18n.tr("Wrong password"));
            root.fail(msg);
        }

        onError: err => root.fail(I18n.tr("Authentication error: %1").arg(PamError.toString(err)))
    }

    // Let the padlock open, then the surfaces fade out before the lock goes away.
    Timer {
        id: unlockTimer
        interval: Appearance.anim.unlock
        onTriggered: {
            root.leaving = true;
            leaveTimer.restart();
        }
    }
    Timer {
        id: leaveTimer
        interval: Appearance.anim.slow
        onTriggered: {
            Session._unlocked();
            root.reset();
        }
    }

    WlSessionLock {
        id: lock
        locked: Session.locked

        onLockedChanged: {
            if (locked) {
                root.reset();
                Faillock.refresh();
                // The password is typed in the main layout.
                Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "0"]);
            } else if (Session.locked && !root.unlocking) {
                // The compositor refused or dropped the lock (e.g. another
                // locker is running). Keep the flag honest.
                console.warn("Lock: compositor did not keep the session lock");
                Session._unlocked();
            }
        }

        WlSessionLockSurface {
            color: "black"

            LockSurface {
                anchors.fill: parent
                lock: root
            }
        }
    }
}
