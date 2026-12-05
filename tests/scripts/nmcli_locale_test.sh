#!/bin/sh
# Run: sh tests/scripts/nmcli_locale_test.sh
# The shell parses nmcli output, so nmcli must never answer in the user's
# language. C.UTF-8 keeps non-ASCII network names intact.
. "$(dirname "$0")/qs_harness.sh"
service Network.qml
service NetworkLogic.js
printf '#!/bin/sh\necho "$LC_ALL $*" >>"%s/calls"\n[ "$1" = monitor ] && sleep 2\nexit 0\n' "$tmp" >"$tmp/bin/nmcli"
chmod +x "$tmp/bin/nmcli"
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        interval: 500
        running: true
        onTriggered: Network.refreshSaved()
    }
    Timer {
        interval: 2500
        running: true
        onTriggered: Qt.quit()
    }
}
QML
export LC_ALL=en_US.UTF-8
run_config
for want in "C.UTF-8 monitor" "C.UTF-8 -t -f NAME,UUID"; do
    if grep -q "^$want" "$tmp/calls"; then
        echo "PASS $want"
    else
        echo "FAIL $want"
        cat "$tmp/calls"
        tail -n 15 "$tmp/qs.log"
        exit 1
    fi
done
