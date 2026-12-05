#!/bin/sh
# Run: sh tests/scripts/system_rate_reset_test.sh
# Starting the system monitor again must not show the network rate of the
# previous run until the first new sample.
. "$(dirname "$0")/qs_harness.sh"
service SystemInfo.qml
service SystemParse.js
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        interval: 300
        running: true
        onTriggered: {
            SystemInfo.rxRate = 12345;
            SystemInfo.txRate = 6789;
            SystemInfo.monitor(true, "test");
            console.log("TEST rates " + SystemInfo.rxRate + " " + SystemInfo.txRate);
            Qt.quit();
        }
    }
}
QML
run_config
expect "rates reset on start" "TEST rates 0 0"
