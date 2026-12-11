#!/bin/bash
# Reminders on systemd timers of the user manager, so they outlive the shell.
#
#   reminder.sh <minutes> [message]
#   reminder.sh list      JSON: [{"at": <epoch>, "message": "..."}], soonest first
#   reminder.sh show      the pending ones, in a notification
#   reminder.sh clear
#
# One file per pending reminder in $XDG_RUNTIME_DIR/rice-reminders (the time,
# then the message); the timer unit has the same name.
. "${0%/*}/i18n.sh"

dir=${XDG_RUNTIME_DIR:-/tmp}/rice-reminders
say() { notify-send -a Reminder "$@"; }

case ${1:-} in
list)
    now=$(date +%s)
    for file in "$dir"/atol-reminder-*; do
        [[ -f $file ]] || continue
        { read -r at; IFS= read -r message; } <"$file"
        # Past and gone (a reboot, a stopped timer).
        if ((at + 60 < now)); then
            unlink -- "$file"
            continue
        fi
        jq -cn --argjson at "$at" --arg message "$message" '{at: $at, message: $message}'
    done | jq -cs 'sort_by(.at)'
    ;;
show)
    body=$("$0" list | jq -r '.[] | "\(.at | strflocaltime("%H:%M"))  \(.message)"')
    say "$(_t "Reminders")" "${body:-$(_t "Nothing pending")}"
    ;;
clear)
    for file in "$dir"/atol-reminder-*; do
        [[ -f $file ]] || continue
        systemctl --user stop "${file##*/}.timer" 2>/dev/null
        unlink -- "$file"
    done
    say "$(_t "Reminders cleared")"
    ;;
*)
    minutes=${1:-}
    shift 2>/dev/null
    if ! [[ $minutes =~ ^[1-9][0-9]{0,4}$ ]] || ((minutes > 10080)); then
        echo "usage: reminder.sh <minutes 1..10080> [message] | list | show | clear" >&2
        exit 2
    fi
    message=${*:-$(_t "%1 minutes are up" "$minutes")}
    message=${message//$'\n'/ }
    mkdir -p "$dir" || exit 1
    unit=atol-reminder-$(date +%s%N)
    file=$dir/$unit
    at=$(($(date +%s) + minutes * 60))
    printf '%s\n%s\n' "$at" "$message" >"$file"
    if ! systemd-run --user --quiet --collect --unit="$unit" --on-active="${minutes}m" --timer-property=AccuracySec=1s -- \
        sh -c 'notify-send -a Reminder -u critical "$1" "$2"; unlink -- "$3"' sh "$(_t "Reminder")" "$message" "$file"; then
        unlink -- "$file"
        exit 1
    fi
    say "$(_t "Reminder set")" "$(_t "At %1: %2" "$(date -d "@$at" +%H:%M)" "$message")"
    ;;
esac
