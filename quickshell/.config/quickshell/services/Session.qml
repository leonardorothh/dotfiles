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
