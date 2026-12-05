#!/bin/sh
# Settings > Network > Firewall > Tailscale. Run detached.
#
#   tailscale.sh up|down         opens a terminal for that action
#   tailscale.sh --run up|down   runs the commands, inside the terminal
#
# Everything happens in a terminal: sudo asks the password there, and
# `tailscale up` prints the sign-in link.
docs=https://tailscale.com/docs/how-to/quickstart

has() { command -v "$1" >/dev/null; }
# Shows a command, then runs it.
step() {
    printf '\n$ %s\n' "$*"
    "$@"
}

turn_on() {
    echo "Connecting Tailscale. When a link appears, open it to sign in."
    step sudo systemctl enable --now tailscaled &&
        step sudo tailscale up &&
        printf '\nThis computer on Tailscale:\n' &&
        step tailscale ip -4 &&
        printf '\nOn the other device: install Tailscale, sign in with the same account\nand use the address above.\n'
}

turn_off() {
    echo "Disconnecting Tailscale."
    step sudo tailscale down &&
        step sudo systemctl disable --now tailscaled
}

case $1 in
up | down)
    terminal="${RICE_TERMINAL:-kitty}"
    if ! has "$terminal"; then
        notify-send -a Tailscale -h boolean:x-rice-show-summary:true "Could not open the terminal" "$terminal is not installed"
        exit 1
    fi
    exec "$terminal" --title Tailscale "$0" --run "$1"
    ;;
--run)
    case $2 in up | down) ;; *) exit 2 ;; esac
    # Ctrl+C cancels the running command, not this script: the link stays.
    trap : INT
    if ! has tailscale; then
        printf 'Tailscale is not installed. Install it with:\n\n$ sudo pacman -S tailscale\n\nthen turn the switch on again.\n'
    elif [ "$2" = up ]; then
        turn_on || printf '\nTailscale did not finish connecting (see the message above).\n'
    else
        turn_off || printf '\nTailscale did not finish disconnecting (see the message above).\n'
    fi
    printf '\nDocumentation: %s\n' "$docs"
    printf '\nPress Enter to close. '
    read -r _
    exit 0
    ;;
*)
    echo "usage: tailscale.sh up|down" >&2
    exit 2
    ;;
esac
