pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Session and power actions shared by the control center Power tab, the
// lockscreen and the idle timers.
Singleton {
    id: root

    // Locking is owned by the lockscreen module (`modules/lock`); this flag is
    // the single source of truth it binds to. Persistent so a config reload
    // while locked keeps the session locked instead of dropping the lock.
    readonly property bool locked: persist.locked

    function lock() {
        persist.locked = true;
    }
    // Called by the lockscreen after PAM accepted the password.
    function _unlocked() {
        persist.locked = false;
    }

    PersistentProperties {
        id: persist
        reloadableId: "session"
        property bool locked: false
    }

    // A shell that died while locked leaves the compositor locked with no
    // password field. A starting shell takes such a lock back
    // (hyprland misc.allow_session_lock_restore lets it). The answer can be
    // missing right after start, so it is asked a few times. The delay also
    // lets a reload restore `locked` first.
    property int _recoveryTries: 20

    Timer {
        id: recovery
        interval: 500
        running: true
        onTriggered: if (!root.locked)
            stranded.running = true
    }

    Process {
        id: stranded
        command: ["sh", Quickshell.shellDir + "/scripts/lock-stranded.sh"]
        onExited: code => {
            if (code === 0) {
                console.warn("Session: taking back an orphaned session lock");
                root.lock();
            } else if (code === 2 && --root._recoveryTries > 0) {
                recovery.restart();
            }
        }
    }

    function suspend() {
        _run(["systemctl", "suspend"]);
    }
    function reboot() {
        _run(["systemctl", "reboot"]);
    }
    function poweroff() {
        _run(["systemctl", "poweroff"]);
    }
    function logout() {
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
    }

    // SUPER+Escape: the first press arms, a second one within
    // `exitConfirmMs` exits Hyprland (hyprshutdown closes the apps first when
    // it is installed).
    readonly property int exitConfirmMs: 3000
    function requestExit() {
        if (exitArm.running) {
            exitArm.stop();
            _run(["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && exec hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"]);
            return;
        }
        exitArm.restart();
        OsdMessage.show("\u{f0343}", I18n.tr("Press again to exit"));
    }
    Timer {
        id: exitArm
        interval: root.exitConfirmMs
    }

    // Screen power (DPMS) on every monitor.
    function screensOff() {
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.dpms({ action = "off" })' : "dpms off");
    }
    function screensOn() {
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.dpms({ action = "on" })' : "dpms on");
    }

    function run(id) {
        switch (id) {
        case "lock":
            return lock();
        case "suspend":
            return suspend();
        case "reboot":
            return reboot();
        case "poweroff":
            return poweroff();
        case "logout":
            return logout();
        }
        console.warn("Session: unknown action", id);
    }

    function _run(command) {
        runner.command = command;
        runner.running = true;
    }

    Process {
        id: runner
    }

    // qs ipc call session exit (SUPER+Escape, asks for a second press)
    IpcHandler {
        target: "session"

        function exit(): void {
            root.requestExit();
        }
    }

    // qs ipc call lock lock | isLocked
    // There is deliberately no unlock call: only the password unlocks.
    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }
        function isLocked(): bool {
            return root.locked;
        }
    }
}
