#!/bin/sh
# Manual test, run from a terminal inside the Hyprland session:
#   sh tests/manual/lock_recovery_live.sh
# Locks the screen, kills the shell, starts it again after a few seconds and
# expects the new shell to bring the password field back.
# If it does not come back: Ctrl+Alt+F3, log in, run `reboot`.
if [ "$1" != detached ]; then
    echo "The screen will lock in 5 s and the shell will be restarted. Save your work."
    exec setsid -f sh "$0" detached
fi
sleep 5
qs ipc call lock lock
sleep 3
pkill -x qs
sleep 6
qs -d >/dev/null 2>&1
