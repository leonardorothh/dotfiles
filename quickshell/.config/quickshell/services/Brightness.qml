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

    // Ambient light sensor (IIO): path of its raw illuminance file, "" when
    // the machine has none. Automatic brightness only exists with one.
    property string lightSensor: ""
    readonly property bool hasLightSensor: lightSensor !== ""
    readonly property bool autoActive: hasLightSensor && available && Settings.power.autoBrightness

    // Dim (idle) remembers the level to come back to. While dimming or
    // restoring, the OSD stays quiet.
    property real _beforeDim: -1
    property real _dimTarget: -1
    property bool _quiet: false

    function dim(percent) {
        if (!available || _beforeDim >= 0)
            return;
        const target = Math.max(0.01, percent / 100);
        if (level <= target)
            return;
        _beforeDim = level;
        _dimTarget = target;
        _hush();
        set(target);
    }

    // Restore the level from before the dim, unless it was changed by hand
    // in the meantime (then the new level stays).
    function undim() {
        if (_beforeDim < 0)
            return;
        const back = _beforeDim;
        const untouched = Math.abs(level - _dimTarget) < 0.03;
        _beforeDim = -1;
        _dimTarget = -1;
        if (untouched) {
            _hush();
            set(back);
        }
    }

    function _hush() {
        _quiet = true;
        quietTimer.restart();
    }

    Timer {
        id: quietTimer
        interval: 1500
        onTriggered: root._quiet = false
    }

    // Lux to level: logarithmic, from 8 % in the dark to 100 % at 1000 lux.
    function levelForLux(lux) {
        return Math.max(0.08, Math.min(1, 0.08 + 0.92 * Math.log(1 + Math.max(0, lux)) / Math.log(1001)));
    }

    Process {
        running: true
        command: ["sh", "-c", "ls /sys/bus/iio/devices/*/in_illuminance_raw /sys/bus/iio/devices/*/in_illuminance_input 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: root.lightSensor = text.trim()
        }
    }

    FileView {
        id: luxFile
        path: root.autoActive ? root.lightSensor : ""
        printErrors: false
        onLoaded: {
            if (root._beforeDim < 0)
                root.set(root.levelForLux(parseFloat(text()) || 0));
        }
    }

    Timer {
        interval: 3000
        running: root.autoActive
        repeat: true
        onTriggered: luxFile.reload()
    }

    IpcHandler {
        target: "brightness"
        function dim(percent: int): void {
            root.dim(percent);
        }
        function undim(): void {
            root.undim();
        }
        function sensor(): string {
            return root.lightSensor || "none";
        }
    }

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
            if (!first && !root._quiet)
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
