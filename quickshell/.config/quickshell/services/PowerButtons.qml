pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lid and power button. The shell holds a logind inhibitor for both keys, so
// logind does nothing with them; Hyprland reports them over IPC and the
// action chosen in Settings.power runs here. If the shell dies the inhibitor
// goes away and logind's defaults apply again.
//
// qs ipc call power lid closed|open | button | run <action>
Singleton {
    id: root

    // none | lock | screenoff | suspend | poweroff
    function run(action) {
        switch (action) {
        case "lock":
            Session.lock();
            break;
        case "screenoff":
            Session.screensOff();
            break;
        case "suspend":
            Session.suspend();
            break;
        case "poweroff":
            Session.poweroff();
            break;
        case "none":
            break;
        default:
            console.warn("PowerButtons: unknown action", action);
        }
    }

    function lid(closed) {
        // With an external screen on, closing the lid only turns the laptop
        // panel off (clamshell, services/Displays.qml).
        if (Displays.lidChanged(closed))
            return;
        if (closed) {
            runLidAction();
        } else {
            Session.screensOn();
        }
    }

    function runLidAction() {
        run(Power.unplugged ? Settings.power.lidBattery : Settings.power.lidAc);
    }

    // The last external screen went away while the lid was closed: the
    // panel is back on, now the normal lid action runs.
    Connections {
        target: Displays
        function onClamshellEnded() {
            root.runLidAction();
        }
    }

    function button() {
        run(Settings.power.powerButton);
    }

    // Blocks logind's own handling while the shell runs. `cat` holds it
    // until its stdin closes, which also happens when the shell is killed
    // (`sleep infinity` would outlive it).
    Process {
        running: true
        stdinEnabled: true
        command: ["systemd-inhibit", "--what=handle-lid-switch:handle-power-key", "--who=atol", "--why=Lid and power button are handled by the shell", "--mode=block", "cat"]
        onExited: code => console.warn("PowerButtons: inhibitor exited with", code)
    }

    IpcHandler {
        target: "power"
        function lid(state: string): void {
            root.lid(state === "closed");
        }
        function button(): void {
            root.button();
        }
        function run(action: string): void {
            root.run(action);
        }
    }
}
