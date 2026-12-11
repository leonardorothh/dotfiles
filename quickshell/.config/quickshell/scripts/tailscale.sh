#!/bin/sh
# Settings > Network > Firewall > Tailscale. Run detached.
#
#   tailscale.sh up|down         opens a terminal for that action
#   tailscale.sh --run up|down   runs the commands, inside the terminal
#
# Everything happens in a terminal: sudo asks the password there, and
# `tailscale up` prints the sign-in link.
. "${0%/*}/i18n.sh"
. "${0%/*}/apps.sh"
docs=https://tailscale.com/docs/how-to/quickstart

has() { command -v "$1" >/dev/null; }
# Shows a command, then runs it.
step() {
    printf '\n$ %s\n' "$*"
    "$@"
}

turn_on() {
    _t "Connecting Tailscale. When a link appears, open it to sign in."; echo
    step sudo systemctl enable --now tailscaled &&
        step sudo tailscale up &&
        printf '\n%s\n' "$(_t "This computer on Tailscale:")" &&
        step tailscale ip -4 &&
        printf '\n%s\n%s\n' "$(_t "On the other device: install Tailscale, sign in with the same account")" "$(_t "and use the address above.")"
}

turn_off() {
    _t "Disconnecting Tailscale."; echo
    step sudo tailscale down &&
        step sudo systemctl disable --now tailscaled
}

case $1 in
up | down)
    terminal="${ATOL_TERMINAL:-$(_app terminal kitty)}"
    if ! has "$terminal"; then
        notify-send -a Tailscale -h boolean:x-atol-show-summary:true "$(_t "Could not open the terminal")" "$(_t "%1 is not installed" "$terminal")"
        exit 1
    fi
    exec "$terminal" --title Tailscale "$0" --run "$1"
    ;;
--run)
    case $2 in up | down) ;; *) exit 2 ;; esac
    # Ctrl+C cancels the running command, not this script: the link stays.
    trap : INT
    if ! has tailscale; then
        printf '%s\n\n$ sudo pacman -S tailscale\n\n%s\n' "$(_t "Tailscale is not installed. Install it with:")" "$(_t "then turn the switch on again.")"
    elif [ "$2" = up ]; then
        turn_on || printf '\n%s\n' "$(_t "Tailscale did not finish connecting (see the message above).")"
    else
        turn_off || printf '\n%s\n' "$(_t "Tailscale did not finish disconnecting (see the message above).")"
    fi
    printf '\n%s %s\n' "$(_t "Documentation:")" "$docs"
    printf '\n%s ' "$(_t "Press Enter to close.")"
    read -r _
    exit 0
    ;;
*)
    echo "usage: tailscale.sh up|down" >&2
    exit 2
    ;;
esac
