#!/bin/sh
# Keyboard backlight keys (hypr lua/config/binds.lua): kbd-backlight.sh up | down | cycle
# Does nothing on machines without a *kbd_backlight LED.
dev=$(brightnessctl -l -c leds -m 2>/dev/null | cut -d, -f1 | grep -i 'kbd_backlight' | head -n1)
[ -n "$dev" ] || exit 0
max=$(brightnessctl -d "$dev" max)
cur=$(brightnessctl -d "$dev" get)
# Few levels (usually 0-3): one level per press; otherwise 10%.
if [ "$max" -le 10 ]; then step=1; else step=$((max / 10)); fi
case "$1" in
    up) brightnessctl -q -d "$dev" set "+$step" ;;
    down) brightnessctl -q -d "$dev" set "$step-" ;;
    cycle)
        next=$((cur + step))
        [ "$next" -gt "$max" ] && next=0
        brightnessctl -q -d "$dev" set "$next" ;;
    *) echo "usage: $0 up|down|cycle" >&2; exit 2 ;;
esac
# Show the new level in the island; silent if the shell is not running.
qs ipc call osd keyboardLight "$(brightnessctl -d "$dev" get)" "$max" >/dev/null 2>&1 || true
