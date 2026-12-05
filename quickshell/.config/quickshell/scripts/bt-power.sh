#!/bin/sh
# Bluetooth on or off through the rfkill soft block: BlueZ forgets Powered at
# reboot, while systemd-rfkill restores the block.
# Usage: bt-power.sh on|off
case $1 in
on)
    rfkill unblock bluetooth || exit 1
    # bluetoothd usually powers the adapter by itself once unblocked, but not
    # one that was powered down without a block.
    tries=${BT_POWER_TRIES:-10}
    while [ "$tries" -gt 0 ]; do
        bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && exit 0
        tries=$((tries - 1))
        sleep 0.2
    done
    bluetoothctl power on >/dev/null
    ;;
off)
    # Only the controllers: blocking a platform switch (ideapad_bluetooth,
    # tpacpi_bluetooth_sw) can remove the adapter altogether.
    ids=$(LC_ALL=C rfkill --raw --noheadings --output ID,DEVICE list bluetooth |
        awk '$2 ~ /^hci/ { print $1 }')
    # $ids is a list of numbers, split on purpose.
    rfkill block ${ids:-bluetooth}
    ;;
*)
    echo "Usage: bt-power.sh on|off" >&2
    exit 2
    ;;
esac
