pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Screen backlight level, read from sysfs. The first device under
// /sys/class/backlight is used. Writing goes through brightnessctl
// (Hyprland binds), the shell only reads.
Singleton {
    id: root

    property string device: ""
    property int _max: 0
    property int _value: -1

    readonly property bool available: device !== "" && _max > 0
    readonly property real level: available && _value >= 0 ? _value / _max : 0

    // Emitted when the level changes after startup (drives the OSD).
    signal changed

    // Set the level (0..1) through brightnessctl. Slider drags fire many
    // values: only the latest pending one is sent once the previous call ends.
    property real _pending: -1

    function set(v) {
        _pending = Math.max(0.01, Math.min(1, v));
        if (!setter.running)
            _flush();
    }
    function _flush() {
        if (_pending < 0)
            return;
        setter.command = ["brightnessctl", "-q", "set", Math.round(_pending * 100) + "%"];
        _pending = -1;
        setter.running = true;
    }

    Process {
        id: setter
        onExited: root._flush()
    }

    Process {
        running: true
        command: ["sh", "-c", "ls /sys/class/backlight | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: root.device = text.trim()
        }
    }

    FileView {
        id: maxFile
        path: root.device ? "/sys/class/backlight/" + root.device + "/max_brightness" : ""
        onLoaded: root._max = parseInt(text()) || 0
    }

    FileView {
        id: valueFile
        path: root.device ? "/sys/class/backlight/" + root.device + "/brightness" : ""
        onLoaded: {
            const v = parseInt(text());
            if (isNaN(v) || v === root._value)
                return;
            const first = root._value < 0;
            root._value = v;
            if (!first)
                root.changed();
        }
    }

    // sysfs does not emit inotify events, so poll the tiny value file.
    Timer {
        interval: Config.brightness.pollMs
        running: root.available
        repeat: true
        onTriggered: valueFile.reload()
    }
}
