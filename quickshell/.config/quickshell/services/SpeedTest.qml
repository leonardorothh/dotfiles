pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Network speed test (Settings > Network > Speed test). Runs
// scripts/speedtest.sh (curl against speed.cloudflare.com, only on start)
// and turns its JSON lines into live state for the page's pulse. Finished
// runs are kept in `Settings.network.speedHistory` (last 5).
//
// qs ipc call network speedtest start|status|cancel (in Network.qml)
Singleton {
    id: root

    // idle | ping | down | up | done | error
    property string phase: "idle"
    readonly property bool running: phase === "ping" || phase === "down" || phase === "up"

    property var pings: []      // ms, in arrival order
    property real pingMs: 0     // median
    property real jitterMs: 0   // mean absolute difference of consecutive pings
    property real downMbps: 0   // live: last chunk; after the phase: result
    property real upMbps: 0
    property string colo: ""
    property string error: ""

    // The live value of the running phase (drives the pulse).
    readonly property real rate: phase === "down" ? downMbps : phase === "up" ? upMbps : 0

    readonly property var history: Settings.network.speedHistory ?? []
    // Epoch seconds of the last finished run (0 = never).
    readonly property real lastRun: history.length > 0 ? history[history.length - 1].time : 0

    property var _down: []      // [{mbps, bytes}] of this run
    property var _up: []
    property bool _cancelled: false

    function start() {
        if (running)
            return;
        pings = [];
        pingMs = 0;
        jitterMs = 0;
        downMbps = 0;
        upMbps = 0;
        colo = "";
        error = "";
        _down = [];
        _up = [];
        _cancelled = false;
        phase = "ping";
        proc.running = true;
    }

    // Stops the script and its curl: TERM to the script first (bash runs
    // the trap once its child exits), then to the child.
    function cancel() {
        if (!proc.running)
            return;
        _cancelled = true;
        const pid = String(proc.processId);
        Quickshell.execDetached(["sh", "-c", 'kill -TERM "$1"; pkill -TERM -P "$1"', "sh", pid]);
        phase = "idle";
    }

    function _median(xs) {
        const s = xs.slice().sort((a, b) => a - b);
        const n = s.length;
        return n === 0 ? 0 : n % 2 ? s[(n - 1) / 2] : (s[n / 2 - 1] + s[n / 2]) / 2;
    }

    // Byte-weighted rate of a phase, leaving out the first (warm-up) chunk.
    function _result(chunks) {
        const c = chunks.length > 1 ? chunks.slice(1) : chunks;
        let bytes = 0, seconds = 0;
        for (const x of c) {
            if (x.mbps <= 0)
                continue;
            bytes += x.bytes;
            seconds += x.bytes * 8 / (x.mbps * 1e6);
        }
        return seconds > 0 ? bytes * 8 / seconds / 1e6 : 0;
    }

    function _finishPhase(next) {
        if (phase === "down")
            downMbps = _result(_down);
        else if (phase === "up")
            upMbps = _result(_up);
        phase = next;
    }

    function _onEvent(ev) {
        if (_cancelled)
            return;
        if (ev.t === "colo") {
            colo = ev.colo;
        } else if (ev.t === "ping") {
            const p = pings.concat([ev.ms]);
            pings = p;
            pingMs = _median(p);
            let d = 0;
            for (let i = 1; i < p.length; i++)
                d += Math.abs(p[i] - p[i - 1]);
            jitterMs = p.length > 1 ? d / (p.length - 1) : 0;
        } else if (ev.t === "down") {
            if (phase === "ping")
                phase = "down";
            _down = _down.concat([ev]);
            downMbps = ev.mbps;
        } else if (ev.t === "up") {
            if (phase === "down")
                _finishPhase("up");
            _up = _up.concat([ev]);
            upMbps = ev.mbps;
        } else if (ev.t === "done") {
            _finishPhase("done");
            const h = history.concat([{
                    time: Math.round(Date.now() / 1000),
                    pingMs: Math.round(pingMs * 10) / 10,
                    jitterMs: Math.round(jitterMs * 10) / 10,
                    downMbps: Math.round(downMbps * 10) / 10,
                    upMbps: Math.round(upMbps * 10) / 10,
                    colo: colo
                }]);
            Settings.network.speedHistory = h.slice(-5);
        } else if (ev.t === "error") {
            error = ev.text;
            phase = "error";
        }
    }

    Process {
        id: proc
        command: [Quickshell.shellDir + "/scripts/speedtest.sh"]
        stdout: SplitParser {
            onRead: line => {
                let ev = null;
                try {
                    ev = JSON.parse(line);
                } catch (e) {
                    console.warn("SpeedTest: bad line", line);
                }
                if (ev)
                    root._onEvent(ev);
            }
        }
        onExited: code => {
            if (root._cancelled) {
                root.phase = "idle";
            } else if (root.running) {
                // Exited without "done" or "error".
                root.error = I18n.tr("The speed test stopped unexpectedly");
                root.phase = "error";
            }
        }
    }

    function status() {
        return {
            phase: phase,
            pingMs: Math.round(pingMs * 10) / 10,
            jitterMs: Math.round(jitterMs * 10) / 10,
            downMbps: Math.round(downMbps * 10) / 10,
            upMbps: Math.round(upMbps * 10) / 10,
            pings: pings.length,
            colo: colo,
            error: error,
            lastRun: lastRun,
            history: history
        };
    }
}
