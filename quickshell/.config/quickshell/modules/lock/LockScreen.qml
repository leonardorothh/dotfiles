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
// (Ctrl+Alt+F2), log in and run `qs` with WAYLAND_DISPLAY set, then lock
// again; Hyprland's misc.allow_session_lock_restore lets the new lock take
// over and the password unlocks as usual.
Scope {
    id: root

    // Shared state for the surfaces.
    property string password: ""
    property bool busy: pam.active
    property string error: ""
    property int failures: 0
    // Bumped on every failure so the surfaces can shake the field.
    property int failSerial: 0
    // True while the fade-out runs, after PAM accepted the password.
    property bool unlocking: false
    // What the island shows.
    readonly property LockViewState view: LockViewState {
        lock: root
    }

    function submit() {
        if (busy || unlocking || password.length === 0)
            return;
        error = "";
        if (!pam.start())
            fail("Could not start authentication");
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
            const msg = root.error || (result === PamResult.MaxTries ? "Too many attempts" : "Wrong password");
            root.fail(msg);
        }

        onError: err => root.fail("Authentication error: " + PamError.toString(err))
    }

    // Let the surfaces fade out before the lock goes away.
    Timer {
        id: unlockTimer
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
