#!/bin/sh
# Brightness keys (hypr lua/config/binds.lua): brightness-step.sh +5 | -5
# The shell changes the focused screen when it is an external one with DDC
# (services/Displays.qml answers "handled"); otherwise, or when the shell
# is not running, the laptop backlight changes through brightnessctl.
step="$1"
case "$step" in
    +[0-9]*|-[0-9]*) ;;
    *) echo "usage: $0 +N|-N" >&2; exit 2 ;;
esac
if qs ipc call displays brightnessStep "$step" 2>/dev/null | grep -qx handled; then
    exit 0
fi
sign=$(printf '%s' "$step" | cut -c1)
amount=$(printf '%s' "$step" | cut -c2-)
exec brightnessctl -e4 -n2 set "${amount}%${sign}"
