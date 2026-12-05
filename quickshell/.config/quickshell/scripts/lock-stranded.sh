#!/bin/sh
# Is the compositor holding a session lock that no locker owns? Asked by the
# shell about itself (its parent), when it starts.
# Exits 0 stranded, 1 unlocked, 2 cannot tell yet or another locker is alive.
monitors=$(hyprctl -j monitors 2>/dev/null) || exit 2
# An active session lock shows as LOCK in what keeps a monitor from going
# solitary. Hyprland stops at the first reason on a monitor without a
# workspace, so that one cannot answer.
state=$(printf '%s' "$monitors" | jq -r '
    def blockers: .solitaryBlockedBy // [];
    if   any(.[]; blockers | index("LOCK")) then "locked"
    elif any(.[]; blockers | index("WORKSPACE") | not) then "unlocked"
    else "unknown" end' 2>/dev/null)
case $state in
locked) ;;
unlocked) exit 1 ;;
*) exit 2 ;;
esac
# Taking over a live locker's lock would strand it when this shell exits.
pgrep -x hyprlock >/dev/null && exit 2
others=$(qs list --all -j 2>/dev/null | jq -r --argjson me "$PPID" '[.[] | select(.pid != $me)] | length')
[ "$others" = 0 ] && exit 0
exit 2
