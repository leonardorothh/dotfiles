#!/bin/sh
# Brings Wi-Fi back: lifts the software block, turns networking on and cycles
# the radio. Needs no root.
# Exit: 0 ok, 1 the radio did not come on, 3 blocked by hardware.

export LC_ALL=C.UTF-8
rfkill unblock wifi
# A hardware switch or key cannot be cleared from software.
if rfkill --raw --noheadings --output HARD list wifi | grep -qx blocked; then
    exit 3
fi
nmcli networking on

# Never leave the radio off, also when interrupted.
off=
restore() { [ -z "$off" ] || nmcli radio wifi on; }
trap restore EXIT
trap 'exit 1' HUP INT TERM
off=1
nmcli radio wifi off
sleep 1
nmcli radio wifi on || exit 1
off=
# The radio needs a moment before it accepts a scan.
sleep 2
nmcli device wifi rescan 2>/dev/null
exit 0
