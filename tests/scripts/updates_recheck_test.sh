#!/bin/sh
# Run: sh tests/scripts/updates_recheck_test.sh
# The check asked after an update must not be lost when another one (the
# System page being opened) is still running.
. "$(dirname "$0")/qs_harness.sh"
service Updates.qml
service UpdatesLogic.js
singleton_stub config/Config.qml '    readonly property QtObject updates: QtObject {
        readonly property string terminal: "true"
        readonly property int timeoutS: 10
    }'
printf '#!/bin/sh\necho run >> "%s/runs"\nsleep 1\nexit 2\n' "$tmp" > "$tmp/bin/checkupdates"
printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/yay"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/flatpak"
chmod +x "$tmp/bin/"*
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        interval: 300
        running: true
        onTriggered: {
            Updates.check();
            Updates.recheck();
        }
    }
    Timer {
        interval: 4000
        running: true
        onTriggered: {
            console.log("TEST done " + Updates.checking);
            Qt.quit();
        }
    }
}
QML
run_config
expect "checks finished" "TEST done false"
runs=$(grep -c run "$tmp/runs")
if [ "$runs" = 2 ]; then
    echo "PASS recheck runs after the busy check"
else
    echo "FAIL recheck runs after the busy check (ran $runs times)"
    exit 1
fi
