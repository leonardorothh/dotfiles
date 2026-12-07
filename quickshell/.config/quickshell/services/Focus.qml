pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Focus timer: plain countdowns and a Pomodoro cycle. The end time is an
// absolute timestamp, so the countdown stays right across config reloads
// (state lives in PersistentProperties) and while the tick timer sleeps.
// Every phase end sends a notification through the shell's own server.
//
//   phase  "idle" | "timer" | "focus" | "break" | "longBreak"
Singleton {
    id: root

    readonly property string phase: persist.phase
    readonly property bool active: phase !== "idle"
    readonly property bool paused: persist.paused
    readonly property bool pomodoro: phase === "focus" || phase === "break" || phase === "longBreak"
    readonly property int round: persist.round
    readonly property int durationMs: persist.durationMs

    // Minutes picked for the next plain countdown (the -/+ control).
    property alias minutes: persist.minutes

    // Wall clock, ticking once a second while a timer runs.
    property real now: Date.now()

    readonly property int remainingMs: {
        if (!active)
            return minutes * 60000;
        if (paused)
            return persist.remainingMs;
        return Math.max(0, persist.endTime - now);
    }
    // 0 at the start of the phase, 1 at the end.
    readonly property real progress: active && durationMs > 0 ? 1 - remainingMs / durationMs : 0

    // "mm:ss", or "h:mm:ss" past an hour.
    readonly property string remainingText: {
        const s = Math.ceil(remainingMs / 1000);
        const h = Math.floor(s / 3600);
        const m = Math.floor(s % 3600 / 60);
        const sec = s % 60;
        const pad = n => String(n).padStart(2, "0");
        return h > 0 ? h + ":" + pad(m) + ":" + pad(sec) : pad(m) + ":" + pad(sec);
    }

    readonly property string phaseLabel: {
        switch (phase) {
        case "timer":
            return I18n.tr("Timer");
        case "focus":
            return I18n.tr("Focus · %1/%2").arg(round).arg(Config.focus.pomodoroRounds);
        case "break":
            return I18n.tr("Break");
        case "longBreak":
            return I18n.tr("Long break");
        default:
            return I18n.tr("Ready");
        }
    }

    function start(min) {
        const m = Math.max(1, Math.min(Config.focus.maxMinutes, Math.round(min)));
        persist.minutes = m;
        _begin("timer", m, 0);
    }
    function startPomodoro() {
        _begin("focus", Config.focus.pomodoroFocus, 1);
    }
    function togglePause() {
        if (!active)
            return start(minutes);
        if (paused) {
            persist.endTime = Date.now() + persist.remainingMs;
            persist.paused = false;
        } else {
            persist.remainingMs = Math.max(0, persist.endTime - Date.now());
            persist.paused = true;
        }
        now = Date.now();
    }
    function stop() {
        persist.phase = "idle";
        persist.paused = false;
        persist.round = 0;
    }
    // Pomodoro: jump to the next phase without a notification.
    function skip() {
        if (pomodoro)
            _advance(false);
    }
    function adjust(deltaMinutes) {
        if (active)
            return;
        persist.minutes = Math.max(1, Math.min(Config.focus.maxMinutes, minutes + deltaMinutes));
    }

    function _begin(phase, min, round) {
        persist.phase = phase;
        persist.round = round;
        persist.durationMs = min * 60000;
        persist.endTime = Date.now() + persist.durationMs;
        persist.paused = false;
        now = Date.now();
    }

    // Phase finished (or skipped): notify and move on.
    function _advance(notify) {
        const rounds = Config.focus.pomodoroRounds;
        switch (phase) {
        case "timer":
            if (notify)
                _notify(I18n.tr("Timer done"), I18n.tr("%1 minute timer finished.").arg(persist.minutes));
            stop();
            break;
        case "focus":
            if (round >= rounds) {
                if (notify)
                    _notify(I18n.tr("Focus done"), I18n.tr("Round %1 finished. Take a long break (%2 min).").arg(round).arg(Config.focus.pomodoroLongBreak));
                _begin("longBreak", Config.focus.pomodoroLongBreak, round);
            } else {
                if (notify)
                    _notify(I18n.tr("Focus done"), I18n.tr("Round %1 finished. Take a break (%2 min).").arg(round).arg(Config.focus.pomodoroBreak));
                _begin("break", Config.focus.pomodoroBreak, round);
            }
            break;
        case "break":
            if (notify)
                _notify(I18n.tr("Break over"), I18n.tr("Back to focus: round %1 of %2.").arg(round + 1).arg(rounds));
            _begin("focus", Config.focus.pomodoroFocus, round + 1);
            break;
        case "longBreak":
            if (notify)
                _notify(I18n.tr("Pomodoro complete"), I18n.tr("%1 rounds done.").arg(rounds));
            stop();
            break;
        }
    }

    // Critical urgency: the end of a phase is an alarm, so it still pops up
    // when Do Not Disturb is on.
    function _notify(summary, body) {
        notifier.command = ["notify-send", "-a", "Focus", "-i", "alarm-symbolic", "-u", "critical", summary, body];
        notifier.running = true;
    }

    Process {
        id: notifier
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.active && !root.paused
        onTriggered: {
            root.now = Date.now();
            if (persist.endTime - root.now <= 0)
                root._advance(true);
        }
    }

    PersistentProperties {
        id: persist
        reloadableId: "focus"

        property string phase: "idle"
        property bool paused: false
        property int round: 0
        property int minutes: Config.focus.defaultMinutes
        property int durationMs: 0
        property real endTime: 0
        property int remainingMs: 0
    }

    // `qs ipc call focus start 25`, `... pomodoro`, `... toggle`, `... stop`, `... skip`
    IpcHandler {
        target: "focus"
        function start(minutes: int): void {
            root.start(minutes);
        }
        function pomodoro(): void {
            root.startPomodoro();
        }
        function toggle(): void {
            root.togglePause();
        }
        function stop(): void {
            root.stop();
        }
        function skip(): void {
            root.skip();
        }
    }
}
