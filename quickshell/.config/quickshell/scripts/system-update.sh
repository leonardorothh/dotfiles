#!/bin/sh
# Settings > System > Updates > Update. Run detached: opens a terminal that
# installs the updates, then asks the shell to check again.
if [ "$1" = "--run" ]; then
    # Ctrl+C cancels the running tool, not this script. A handler (unlike
    # ignoring the signal) is reset for the commands it starts.
    trap : INT
    yay -Syu
    # Also after a failed or cancelled yay run.
    command -v flatpak >/dev/null && flatpak update
    printf '\nPress Enter to close. '
    read -r _
    exit 0
fi
terminal="${RICE_TERMINAL:-kitty}"
if ! command -v "$terminal" >/dev/null; then
    notify-send -a "System update" "Could not open the terminal" "$terminal is not installed"
    exit 1
fi
"$terminal" --title "System update" "$0" --run
qs ipc call updates check
