#!/usr/bin/env bash
# Power.unplugged must follow UPower's OnBattery. Runs the real
# services/Power.qml against a fake UPower on a private bus.
# Run: bash tests/power_unplugged_test.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
pids=()
trap 'kill "${pids[@]}" 2>/dev/null; rm -rf "$tmp"' EXIT

mkdir "$tmp/config" "$tmp/config/services"
cp "$root/quickshell/.config/quickshell/services/Power.qml" "$tmp/config/services/"
cat > "$tmp/config/shell.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.services

ShellRoot {
    property var seen: []
    Connections {
        target: Power
        function onUnpluggedChanged() {
            seen.push(Power.unplugged);
        }
    }
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: console.log("TEST upower", UPower.onBattery, "power", Power.unplugged)
    }
    Timer {
        interval: 7500
        running: true
        onTriggered: console.log("TEST seen", JSON.stringify(seen))
    }
}
QML

dbus-daemon --session --nofork --address="unix:path=$tmp/bus" &
pids+=($!)
for _ in $(seq 50); do [ -S "$tmp/bus" ] && break; read -rt 0.1 <> <(:); done
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/bus"
python3 "$root/tests/power/fake_upower.py" > "$tmp/fake.log" 2>&1 &
pids+=($!)
for _ in $(seq 50); do grep -q "fake: ready" "$tmp/fake.log" && break; read -rt 0.1 <> <(:); done
QT_QPA_PLATFORM=offscreen timeout 10 qs -p "$tmp/config" > "$tmp/qs.log" 2>&1

grep -a "TEST" "$tmp/qs.log"
if grep -aq 'TEST seen \[true,false\]' "$tmp/qs.log"; then
    echo "PASS Power.unplugged follows UPower"
else
    echo "FAIL Power.unplugged did not follow UPower"
    cat "$tmp/fake.log"
    tail -n 20 "$tmp/qs.log"
    exit 1
fi
