pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import "AlertLogic.js" as Logic

// System alerts: charger plugged or unplugged, low and critical battery, and
// a countdown before the automatic lock and screen off. Holds the one current
// alert; the island and the lockscreen draw it (modules/bar/AlertView.qml).
// They ignore Do Not Disturb, like the volume OSD. Caffeine stops the idle
// countdowns.
Singleton {
    id: root

    // "" | plug | unplug | low | critical | lock | screen. A critical battery
    // alert comes first, then a countdown, then the other events.
    readonly property string kind: _event === "critical" ? _event : (_countdown || _event)
    readonly property bool countingDown: kind === "lock" || kind === "screen"
    // Worth closing the control center or the launcher for.
    readonly property bool preempts: countingDown || kind === "critical"
    // Countdown left, 1 down to 0.
    readonly property real progress: countingDown ? Math.max(0, Math.min(1, (_deadline - _now) / (_lead * 1000))) : 0

    readonly property string icon: {
        switch (kind) {
        case "plug":
            return "\u{f0084}"; // battery-charging
        case "unplug":
            return "\u{f06a5}"; // power-plug
        case "low":
        case "critical":
            return "\u{f0083}"; // battery-alert
        case "lock":
            return "\u{f033e}"; // lock
        case "screen":
            return "\u{f0379}"; // monitor
        }
        return "";
    }

    // Bound live: UPower reports the time to full a few seconds late.
    readonly property string text: {
        const percent = Math.round(Power.percentage * 100) + "%";
        const left = Math.max(0, Math.ceil((_deadline - _now) / 1000)) + "s";
        switch (kind) {
        case "plug":
            {
                const head = (Power.charging ? I18n.tr("Charging") : I18n.tr("Plugged in")) + " · " + percent;
                if (Power.full)
                    return head + " · " + I18n.tr("full");
                return Power.timeToFullText ? head + " · " + I18n.tr("full in %1").arg(Power.timeToFullText) : head;
            }
        case "unplug":
            return I18n.tr("Unplugged") + " · " + percent + (Power.timeToEmptyText ? " · " + I18n.tr("%1 left").arg(Power.timeToEmptyText) : "");
        case "low":
            return I18n.tr("Low battery") + " · " + percent;
        case "critical":
            return I18n.tr("Battery critical") + " · " + percent;
        case "lock":
            return I18n.tr("Locking in %1").arg(left);
        case "screen":
            return I18n.tr("Screen turns off in %1").arg(left);
        }
        return "";
    }

    readonly property string tone: kind === "critical" ? "danger" : (kind === "low" ? "warning" : "normal")

    // A new alert became the current one.
    signal raised

    // Drop the current alert.
    function dismiss() {
        if (kind !== "" && kind === _countdown)
            _countdown = "";
        else
            _event = "";
    }

    // Show an alert without any of its effects (no history, no lock, no
    // screen off).
    function test(name) {
        switch (name) {
        case "plug":
        case "unplug":
            return _showEvent(name, Config.alerts.chargerMs);
        case "low":
            return _showEvent(name, Config.alerts.lowMs);
        case "critical":
            return _showEvent(name, Config.alerts.criticalMs);
        case "lock":
        case "screen":
            return _startCountdown(name, 30);
        }
        console.warn("Alerts: unknown test", name);
    }

    // ---- State -------------------------------------------------------------

    property string _event: ""
    property string _countdown: ""
    property int _lead: 30
    property double _deadline: 0
    property double _now: 0
    property bool _ready: false

    readonly property var _warnAt: Logic.warnTimeouts(Settings.idle.lockMinutes, Settings.idle.screenOffMinutes, Settings.notifications.idleWarningSeconds)

    // Survives config reloads, so a reload does not repeat an alert.
    PersistentProperties {
        id: persist
        reloadableId: "alerts"
        property bool initialised: false
        property bool onBattery: false
        property string fired: "none"
    }

    function _showEvent(name, ms) {
        _event = name;
        eventTimer.interval = ms;
        eventTimer.restart();
        if (kind === name)
            raised();
    }

    function _startCountdown(name, seconds) {
        _lead = seconds;
        _now = Date.now();
        _deadline = _now + seconds * 1000;
        _countdown = name;
        if (kind === name)
            raised();
    }

    function _endCountdown(name) {
        if (_countdown === name)
            _countdown = "";
    }

    function _checkBattery() {
        if (!_ready || !Power.hasBattery)
            return;
        const r = Logic.batteryStep(persist.fired, Math.round(Power.percentage * 100), Power.unplugged, Settings.notifications.batteryLow, Settings.notifications.batteryCritical);
        persist.fired = r.fired;
        if (!r.alert)
            return;
        const critical = r.alert === "critical";
        Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/hook.sh", "battery-low", String(Math.round(Power.percentage * 100))]);
        _showEvent(r.alert, critical ? Config.alerts.criticalMs : Config.alerts.lowMs);
        // Into the notification history. The hint keeps Notifs from
        // announcing it a second time.
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-i", "battery-caution-symbolic", "-u", critical ? "critical" : "normal", "-h", "boolean:x-rice-announced:true", critical ? I18n.tr("Battery critical") : I18n.tr("Low battery"), I18n.tr("%1% remaining").arg(Math.round(Power.percentage * 100))]);
    }

    function _checkSource() {
        if (!_ready)
            return;
        const event = Logic.plugEvent(persist.onBattery, Power.unplugged);
        persist.onBattery = Power.unplugged;
        if (event === "plug" && (_event === "low" || _event === "critical"))
            _event = "";
        if (event && Settings.notifications.chargerAlerts)
            _showEvent(event, Config.alerts.chargerMs);
        _checkBattery();
    }

    // UPower and the settings need a moment after startup.
    Timer {
        interval: Config.island.settleMs
        running: Settings.loaded && !root._ready
        onTriggered: {
            root._ready = true;
            if (!persist.initialised) {
                persist.initialised = true;
                persist.onBattery = Power.unplugged;
            }
            root._checkSource();
        }
    }

    Connections {
        target: Power
        // The battery levels are also re-checked only after the debounce,
        // so a bouncing connector does not re-arm them.
        function onUnpluggedChanged() {
            debounce.restart();
        }
        function onPercentageChanged() {
            if (!debounce.running)
                root._checkBattery();
        }
    }

    Timer {
        id: debounce
        interval: Config.alerts.plugDebounceMs
        onTriggered: root._checkSource()
    }

    Timer {
        id: eventTimer
        onTriggered: root._event = ""
    }

    // Runs only while a countdown is set. A deadline already past (resume
    // from suspend) clears it at once.
    Timer {
        interval: 250
        repeat: true
        running: root._countdown !== ""
        onTriggered: {
            root._now = Date.now();
            if (root._now >= root._deadline)
                root._countdown = "";
        }
    }

    IdleTimer {
        seconds: root._warnAt.lock
        active: !Session.locked && !Caffeine.enabled
        onIsIdleChanged: isIdle ? root._startCountdown("lock", Settings.notifications.idleWarningSeconds) : root._endCountdown("lock")
        onEnabledChanged: if (!enabled)
            root._endCountdown("lock")
    }

    IdleTimer {
        seconds: root._warnAt.screen
        active: !Caffeine.enabled
        onIsIdleChanged: isIdle ? root._startCountdown("screen", Settings.notifications.idleWarningSeconds) : root._endCountdown("screen")
        onEnabledChanged: if (!enabled)
            root._endCountdown("screen")
    }

    // qs ipc call alerts info | test <kind> | dismiss
    IpcHandler {
        target: "alerts"

        function info(): string {
            return JSON.stringify({
                kind: root.kind,
                text: root.text,
                fired: persist.fired,
                onBattery: Power.unplugged,
                percent: Math.round(Power.percentage * 100),
                lockAt: root._warnAt.lock,
                screenAt: root._warnAt.screen
            });
        }
        function test(name: string): void {
            root.test(name);
        }
        function dismiss(): void {
            root.dismiss();
        }
    }
}
