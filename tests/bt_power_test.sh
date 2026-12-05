#!/usr/bin/env bash
# Bluetooth on/off moves the rfkill soft block, which survives a reboot.
# Run: bash tests/bt_power_test.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
script=$root/quickshell/.config/quickshell/scripts/bt-power.sh
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if "${@:2}"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
mkdir -p "$tmp/bin"
cat >"$tmp/bin/rfkill" <<STUB
#!/bin/sh
case "\$*" in
*list*) cat "$tmp/switches" ;;
*) echo "rfkill \$*" >>"$tmp/calls" ;;
esac
STUB
cat >"$tmp/bin/bluetoothctl" <<STUB
#!/bin/sh
case "\$1" in
show) [ -f "$tmp/powered" ] && echo "Powered: yes" || echo "Powered: no" ;;
power) echo "bluetoothctl \$*" >>"$tmp/calls"; : >"$tmp/powered" ;;
esac
STUB
chmod +x "$tmp/bin/rfkill" "$tmp/bin/bluetoothctl"
run() { : >"$tmp/calls"; PATH="$tmp/bin:$PATH" BT_POWER_TRIES=2 sh "$script" "$@"; }
calls() { [ "$(cat "$tmp/calls")" = "$1" ]; }

printf '1 ideapad_bluetooth\n2 hci0\n5 hci1\n' >"$tmp/switches"
run off
check "off blocks only the controllers" calls "rfkill block 2 5"
printf '1 tpacpi_bluetooth_sw\n' >"$tmp/switches"
run off
check "off without a controller switch blocks the class" calls "rfkill block bluetooth"

: >"$tmp/powered"
run on
check "on only unblocks when the adapter comes up" calls "rfkill unblock bluetooth"
rm -f "$tmp/powered"
run on
check "on powers an adapter that stays down" calls "$(printf 'rfkill unblock bluetooth\nbluetoothctl power on')"
run nonsense 2>/dev/null
check "unknown action fails" test $? -eq 2
exit $fail
