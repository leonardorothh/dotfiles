#!/bin/sh
# Run: sh tests/scripts/caffeine_countdown_test.sh
# With Caffeine on, the "Locking in 30s" / "Screen turns off" countdowns of
# the real services/Alerts.qml must not appear, and turning it on during a
# countdown ends it. The compositor's idle state is simulated by a stub
# IdleTimer.
. "$(dirname "$0")/qs_harness.sh"
service Alerts.qml
service AlertLogic.js
service Caffeine.qml
singleton_stub components/World.qml '    property bool userIdle: false'
stub components/IdleTimer.qml <<'QML'
import QtQuick
QtObject {
    property int seconds: 0
    property bool active: true
    property bool enabled: active && seconds > 0
    property bool isIdle: enabled && World.userIdle
}
QML
singleton_stub config/Config.qml '    property var alerts: ({ chargerMs: 1, lowMs: 1, criticalMs: 1, plugDebounceMs: 1 })
    property var island: ({ settleMs: 100000 })'
singleton_stub services/Settings.qml '    property bool loaded: false
    property var idle: ({ lockMinutes: 5, screenOffMinutes: 15 })
    property var notifications: ({ idleWarningSeconds: 30, batteryLow: 0, batteryCritical: 0, chargerAlerts: false })'
singleton_stub services/Power.qml '    property bool hasBattery: false
    property bool unplugged: false
    property real percentage: 1
    property bool charging: false
    property bool full: false
    property string batteryStatus: ""'
singleton_stub services/Session.qml '    property bool locked: false'
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.components
import qs.services

ShellRoot {
    function step(name) {
        console.log("TEST " + name + " [" + Alerts.kind + "]");
    }
    Timer {
        interval: 500
        running: true
        onTriggered: {
            step("start");
            World.userIdle = true;
            step("idle");
            World.userIdle = false;
            Caffeine.enabled = true;
            World.userIdle = true;
            step("idle with caffeine");
            World.userIdle = false;
            Caffeine.enabled = false;
            World.userIdle = true;
            Caffeine.enabled = true;
            step("caffeine during countdown");
            Qt.quit();
        }
    }
}
QML
run_config
expect "countdown without caffeine" "TEST idle [lock]"
expect "no countdown with caffeine" "TEST idle with caffeine []"
expect "caffeine ends a countdown" "TEST caffeine during countdown []"
