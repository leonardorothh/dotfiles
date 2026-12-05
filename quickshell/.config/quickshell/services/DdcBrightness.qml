pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "DisplayLogic.js" as L

// Brightness of external screens over DDC/CI (ddcutil, VCP feature 0x10).
// Laptop panels have no DDC (services/Brightness.qml handles them) and
// most projectors neither: such screens are simply not `supported`.
// ddcutil is slow (100+ ms a call), so calls run one at a time and only the
// latest value per screen is sent. Needs the i2c-dev module and the user in
// group i2c.
Singleton {
    id: root

    // { port: i2c bus number } of the screens that answered detection.
    property var buses: ({})
    // { port: 0..100 } last known level.
    property var levels: ({})
    // false when ddcutil cannot reach the i2c devices.
    property bool available: true
    // Level shown by the OSD after a key press (0..1).
    property real osdLevel: 0

    // Detection finished (Displays restores saved levels then).
    signal detected
    // A level changed from a key press (drives the OSD).
    signal changed

    function supported(port) {
        return buses[port] !== undefined;
    }

    function level(port) {
        return levels[port] ?? -1;
    }

    function detect() {
        if (!detector.running)
            detector.running = true;
        else
            _detectAgain = true;
    }
    property bool _detectAgain: false

    function read(port) {
        if (supported(port))
            _queue(port, "get", 0);
    }

    // `osd`: show the level on the island (key presses).
    function set(port, percent, osd) {
        if (!supported(port))
            return;
        const p = Math.max(0, Math.min(100, Math.round(percent)));
        const l = Object.assign({}, levels);
        l[port] = p;
        levels = l;
        if (osd) {
            osdLevel = p / 100;
            changed();
        }
        _queue(port, "set", p);
    }

    // ---- one ddcutil call at a time ----

    // [{ port, op, value }], at most one entry per port and op.
    property var _jobs: []

    function _queue(port, op, value) {
        const jobs = _jobs.filter(j => !(j.port === port && j.op === op));
        jobs.push({
            port: port,
            op: op,
            value: value
        });
        _jobs = jobs;
        if (!runner.running)
            _next();
    }

    function _next() {
        if (_jobs.length === 0)
            return;
        const j = _jobs[0];
        _jobs = _jobs.slice(1);
        if (!supported(j.port)) {
            _next();
            return;
        }
        runner.job = j;
        const bus = String(buses[j.port]);
        runner.command = j.op === "get" ? ["ddcutil", "--bus", bus, "--brief", "getvcp", "10"] : ["ddcutil", "--bus", bus, "--noverify", "setvcp", "10", String(j.value)];
        runner.running = true;
    }

    function _permissionProblem(text) {
        if (/Permission denied|No \/dev\/i2c|i2c-dev/i.test(text)) {
            if (available)
                console.warn("DdcBrightness: cannot open the i2c devices; load i2c-dev and add the user to group i2c");
            available = false;
            return true;
        }
        return false;
    }

    Process {
        id: runner
        // The call running now; read by the collectors, which may finish
        // before or after `exited`.
        property var job: null
        stdout: StdioCollector {
            onStreamFinished: {
                const j = runner.job;
                if (!j || j.op !== "get")
                    return;
                const v = L.parseVcp(text);
                if (v >= 0) {
                    const l = Object.assign({}, root.levels);
                    l[j.port] = v;
                    root.levels = l;
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (t !== "" && !root._permissionProblem(t))
                    console.warn("DdcBrightness:", runner.job?.op, runner.job?.port, t);
            }
        }
        onExited: root._next()
    }

    Process {
        id: detector
        command: ["ddcutil", "detect", "--terse"]
        stdout: StdioCollector {
            onStreamFinished: root.buses = L.parseDdcDetect(text)
        }
        stderr: StdioCollector {
            onStreamFinished: root._permissionProblem(text)
        }
        onExited: {
            if (root._detectAgain) {
                root._detectAgain = false;
                running = true;
                return;
            }
            root.detected();
        }
    }
}
