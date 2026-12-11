pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import "CaptureLogic.js" as Logic

// Screenshots and screen recording. Opening freezes every screen with grim,
// then the overlay (modules/capture/) shows those pictures and reports the
// picked area back through picked(). Tunables: defaults/capture.json plus the
// sparse user file (Settings.capture).
//
// qs ipc call capture open shot|record region|window|screen
//                     edit | screen | record | cancel | stop | pause | state
Singleton {
    id: root

    // "shot" | "record" and "region" | "window" | "screen".
    property string job: "shot"
    property string mode: "region"
    // The next screenshot opens in the editor.
    property bool edit: false
    // The overlay is up.
    property bool active: false
    readonly property bool busy: active || freezer.running
    // One folder per freeze, so removing an old one never hits a new one.
    property string frozenDir: ""
    // The running freeze was cancelled (or the session locked under it).
    property bool _cancelled: false
    // The recorder runs on its own (scripts/record.sh); this is what it last
    // reported.
    readonly property bool recording: _state !== null
    readonly property bool paused: recording && _state.pausedAt > 0
    property string elapsedText: ""
    property var _state: null
    // Polling: while recording, and for a moment after a start (or the shell
    // starting) until the recorder shows up.
    property int _grace: 4
    readonly property string _record: Quickshell.shellDir + "/scripts/record.sh"
    // `hyprctl -j` monitors and clients, as of the freeze.
    property var monitors: []
    property var clients: []
    property var defaults: ({})

    readonly property var _fallback: ({
            screenshotDir: "~/Pictures/Screenshots",
            recordingDir: "~/Videos/Recordings",
            maxFps: 60,
            quality: "high",
            systemSound: true,
            microphone: false,
            webcam: false,
            webcamDevice: "/dev/video0"
        })
    function value(key) {
        const user = Settings.capture ? Settings.capture[key] : undefined;
        const base = defaults[key] ?? _fallback[key];
        return typeof user === typeof base ? user : base;
    }
    function set(key, v) {
        const next = Object.assign({}, Settings.capture ?? {});
        next[key] = v;
        Settings.capture = next;
    }

    function _path(key, ext) {
        const dir = value(key).replace(/^~(?=\/|$)/, Quickshell.env("HOME"));
        return dir + "/" + Logic.fileName(new Date(), ext);
    }

    function _notify(summary, body) {
        Quickshell.execDetached(["notify-send", "-a", "Capture", "-u", "critical", summary, body]);
    }

    function monitor(name) {
        return monitors.find(m => m.name === name) ?? null;
    }
    function windows(name) {
        const m = monitor(name);
        return m ? Logic.visibleWindows(clients, m) : [];
    }

    function open(newJob, newMode, newEdit) {
        if (busy || Session.locked || starter.running)
            return;
        job = newJob === "record" ? "record" : "shot";
        mode = ["region", "window", "screen"].includes(newMode) ? newMode : "region";
        edit = newEdit === true;
        const needed = ["grim:grim", "magick:imagemagick", "gradia:gradia", "wl-copy:wl-clipboard", "notify-send:libnotify"];
        if (job === "record")
            needed.push("gpu-screen-recorder:gpu-screen-recorder");
        _cancelled = false;
        frozenDir = Quickshell.env("XDG_RUNTIME_DIR") + "/atol-capture/" + Date.now();
        freezer.command = ["sh", "-c", freezer.script, "sh", frozenDir, needed.join(" "), Quickshell.screens.map(s => s.name).join(" ")];
        freezer.running = true;
    }

    // From a button in the island: wait until it has closed, so it stays out
    // of the frozen picture.
    function openSoon(newJob) {
        deferred.job = newJob;
        deferred.restart();
    }
    Timer {
        id: deferred
        property string job: "shot"
        interval: Appearance.anim.slow + 100
        onTriggered: root.open(job, "region", false)
    }

    function cancel() {
        _cancelled = freezer.running;
        active = false;
        _discard();
    }
    // The frozen pictures show whatever was on screen: keep none around.
    function _discard() {
        if (frozenDir !== "")
            Quickshell.execDetached(["rm", "-rf", "--", frozenDir]);
    }

    // The overlay's answer: `rect` relative to the screen, null for all of it.
    function picked(screenName, rect) {
        const m = monitor(screenName);
        active = false;
        if (!m)
            return;
        if (job === "record") {
            _discard();
            _startRecording(m, rect);
            return;
        }
        const p = rect ? Logic.toPixels(rect, m.scale) : null;
        const geometry = p ? p.w + "x" + p.h + "+" + p.x + "+" + p.y : "full";
        _save(frozenDir + "/" + screenName + ".png", geometry, edit);
    }

    function _save(source, geometry, openEditor) {
        Quickshell.execDetached(["sh", Quickshell.shellDir + "/scripts/screenshot.sh", source, _path("screenshotDir", "png"), geometry, openEditor ? "1" : "0"]);
    }

    // The focused screen at once, without the overlay.
    function screen() {
        const name = Hyprland.focusedMonitor?.name ?? "";
        if (busy || name === "")
            return;
        _save("@" + name, "full", false);
    }

    function _startRecording(m, rect) {
        if (recording) {
            _notify(I18n.tr("Already recording"), I18n.tr("Stop the current recording first."));
            return;
        }
        const output = _path("recordingDir", "mp4");
        const args = Logic.recorderArgs({
            target: rect ? "region" : m.name,
            region: rect ? {
                x: m.x + rect.x,
                y: m.y + rect.y,
                w: rect.w,
                h: rect.h
            } : null,
            fps: Logic.fps(m.refreshRate, value("maxFps")),
            quality: Logic.quality(value("quality")),
            size: rect ? Logic.toPixels(rect, m.scale) : {
                w: m.width,
                h: m.height
            },
            system: value("systemSound"),
            mic: value("microphone"),
            output: output
        });
        starter.command = ["setsid", "-f", "sh", _record, "run", output, "--"].concat(args);
        starter.restart();
        if (value("webcam"))
            webcam.running = true;
    }

    // The webcam picture in a corner while recording: it is part of the screen,
    // so it lands in the video. Closed as soon as the recording ends.
    Process {
        id: webcam
        command: ["mpv", "av://v4l2:" + root.value("webcamDevice"), "--profile=low-latency", "--untimed", "--no-audio", "--no-osc", "--no-input-default-bindings", "--really-quiet", "--wayland-app-id=atol-webcam", "--title=atol-webcam", "--autofit=320", "--vf=hflip"]
        onExited: code => {
            // 4 is mpv's code for being stopped by a signal.
            if (code !== 0 && code !== 4 && root.value("webcam"))
                root._notify(I18n.tr("The webcam did not open"), I18n.tr("The recording continues without it"));
        }
    }
    // The recorder never showed up, or ended: no camera left on.
    on_GraceChanged: if (_grace === 0 && !recording)
        webcam.running = false

    // A moment for the overlay to leave the screen.
    Timer {
        id: starter
        property var command: []
        interval: 150
        onTriggered: {
            if (Session.locked)
                return;
            Quickshell.execDetached(command);
            root._grace = 6;
        }
    }

    function stop() {
        webcam.running = false;
        starter.stop();
        if (recording)
            _control("stop");
    }
    function togglePause() {
        if (recording)
            _control("pause");
    }
    function _control(action) {
        Quickshell.execDetached(["sh", _record, action]);
        _grace = 4;
    }
    // Stops when recording, else opens the overlay to start one.
    function record() {
        if (recording)
            stop();
        else
            open("record", "region", false);
    }

    function _polled(text) {
        const lines = text.split("\n");
        if (lines[0] === "recording" || lines[0] === "paused") {
            const n = (lines[1] ?? "").split(" ").map(Number);
            _state = {
                started: n[0],
                pausedAt: n[1],
                pausedTotal: n[2]
            };
            elapsedText = Logic.formatElapsed(Logic.elapsed(_state, Date.now() / 1000));
            // Locked while it was starting, or across a shell restart.
            if (Session.locked)
                _control("stop");
            return;
        }
        _state = null;
        if (_grace > 0)
            _grace--;
        if (_grace === 0)
            webcam.running = false;
        const result = /^result (\d+) (.*)$/.exec(lines[1] ?? "");
        if (result)
            _finished(Number(result[1]), result[2], lines[2] ?? "");
    }

    function _finished(code, output, lastLine) {
        _grace = 0;
        if (code !== 0) {
            console.warn("Capture: recording failed:", lastLine);
            _notify(I18n.tr("Recording failed"), lastLine || I18n.tr("The recorder exited with code %1.").arg(code));
            return;
        }
        Quickshell.execDetached(["sh", "-c", 'a=$(notify-send -a Capture -A "open=$2" -A "folder=$3" "$4" "${1##*/}"); case $a in open) exec xdg-open "$1" ;; folder) exec xdg-open "${1%/*}" ;; esac', "sh", output, I18n.tr("Open"), I18n.tr("Show folder"), I18n.tr("Recording saved")]);
    }

    Timer {
        interval: 500
        repeat: true
        triggeredOnStart: true
        running: root.recording || root._grace > 0
        onTriggered: if (!poller.running)
            poller.running = true
    }

    Process {
        id: poller
        command: ["sh", root._record, "poll"]
        stdout: StdioCollector {
            onStreamFinished: root._polled(text)
        }
    }

    Process {
        id: freezer
        // $1 directory, $2 command:package pairs, $3 output names. Prints the
        // hyprctl state, or the missing packages with exit code 3.
        readonly property string script: 'missing=""; for pair in $2; do command -v "${pair%%:*}" >/dev/null 2>&1 || missing="$missing ${pair#*:}"; done; [ -z "$missing" ] || { printf %s "$missing"; exit 3; }; mkdir -p "$1" && chmod 700 "$1" || exit 1; pids=""; for o in $3; do grim -o "$o" "$1/$o.png" & pids="$pids $!"; done; for p in $pids; do wait "$p" || exit 1; done; printf \'{"monitors":%s,"clients":%s}\' "$(hyprctl -j monitors)" "$(hyprctl -j clients)"'
        stdout: StdioCollector {
            id: freezerOut
        }
        stderr: StdioCollector {
            id: freezerErr
        }
        onExited: code => {
            if (root._cancelled || Session.locked) {
                root._discard();
                return;
            }
            if (code === 3) {
                root._notify(I18n.tr("Capture needs a package"), I18n.tr("Install:") + freezerOut.text);
                return;
            }
            try {
                if (code !== 0)
                    throw new Error(freezerErr.text.trim() || "exit " + code);
                const state = JSON.parse(freezerOut.text);
                root.monitors = state.monitors;
                root.clients = state.clients;
                root.active = true;
            } catch (e) {
                console.warn("Capture: freeze failed:", e);
                root._notify(I18n.tr("Capture failed"), I18n.tr("Could not take a picture of the screen."));
            }
        }
    }

    Connections {
        target: Session
        function onLockedChanged() {
            if (!Session.locked)
                return;
            // Locking (also before suspend) ends the recording.
            root.cancel();
            root.stop();
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/atol/defaults/capture.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.defaults = JSON.parse(text());
            } catch (e) {
                console.warn("Capture: bad defaults/capture.json:", e);
            }
        }
    }

    IpcHandler {
        target: "capture"
        function open(job: string, mode: string): void {
            root.open(job, mode, false);
        }
        function edit(): void {
            root.open("shot", "region", true);
        }
        function screen(): void {
            root.screen();
        }
        function record(): void {
            root.record();
        }
        function stop(): void {
            root.stop();
        }
        function pause(): void {
            root.togglePause();
        }
        function cancel(): void {
            root.cancel();
        }
        function state(): string {
            if (root.active)
                return "overlay";
            return root.paused ? "paused" : (root.recording ? "recording" : "idle");
        }
    }
}
