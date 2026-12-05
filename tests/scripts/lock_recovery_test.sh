#!/bin/sh
# Run: sh tests/scripts/lock_recovery_test.sh
# A shell that starts while the compositor holds an orphaned lock takes it
# back, asking again while the answer is "cannot tell".
. "$(dirname "$0")/qs_harness.sh"
service Session.qml
mkdir -p "$tmp/config/scripts"
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Component.onCompleted: console.log("TEST start " + Session.locked)
    Timer {
        interval: 4000
        running: true
        onTriggered: {
            console.log("TEST locked " + Session.locked);
            Qt.quit();
        }
    }
}
QML
# answers <exit codes...>: one per call, the last one repeats.
answers() {
    printf '%s\n' "$@" >"$tmp/answers"
    cat >"$tmp/config/scripts/lock-stranded.sh" <<STUB
code=\$(head -n 1 "$tmp/answers")
[ \$(wc -l <"$tmp/answers") -gt 1 ] && sed -i 1d "$tmp/answers"
exit \$code
STUB
}
answers 0
run_config
expect "stranded lock is taken back" "TEST locked true"
answers 2 2 0
run_config
expect "asks again until it can tell" "TEST locked true"
answers 1 0
run_config
expect "unlocked session stays unlocked" "TEST locked false"
