pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Warm screen filter through hyprsunset. The shell owns the hyprsunset
// process: enabling starts it, disabling stops it (hyprsunset restores the
// normal gamma when it exits).
Singleton {
    id: root

    property bool enabled: false
    property bool available: false

    function toggle() {
        if (available)
            enabled = !enabled;
    }

    // Is hyprsunset installed?
    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset"]
        onExited: exitCode => root.available = exitCode === 0
    }

    Process {
        id: sunset
        running: root.enabled && root.available
        // setpriv: ends with the shell, even when it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "--", "hyprsunset", "-t", String(Config.nightLight.temperature)]
        onExited: exitCode => {
            // Exited on its own (crash, another instance): reflect it.
            if (root.enabled && exitCode !== 0) {
                console.warn("NightLight: hyprsunset exited with", exitCode);
                root.enabled = false;
            }
        }
    }
}
