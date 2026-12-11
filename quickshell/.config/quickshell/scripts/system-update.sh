#!/bin/sh
# Settings > System > Updates > Update. Run detached.
#
# Without arguments: updates the repositories and Flatpak in the background
# (sudo password asked by the shell) and reports with notifications. AUR
# packages are only announced: their PKGBUILDs should be read, so they are
# installed in a terminal. --noconfirm takes pacman's default answers: a
# conflict aborts the run, a replacement is accepted.
#
#   --run       interactive full update, inside a terminal
#   --run-aur   interactive AUR update, inside a terminal
#
# One run at a time: the lock is also how the shell knows a run is going on.
. "${0%/*}/i18n.sh"
. "${0%/*}/apps.sh"
dir=$(dirname "$0")
lock="${XDG_RUNTIME_DIR:-/tmp}/atol-system-update.lock"
log="${XDG_CACHE_HOME:-$HOME/.cache}/atol/system-update.log"

# Waits a moment: the shell takes the lock briefly to look at it.
take_lock() { exec 9>"$lock" && flock -w 2 9; }
release_lock() { exec 9>&-; }
notify() { notify-send -a "System update" -h boolean:x-atol-show-summary:true "$@"; }
has() { command -v "$1" >/dev/null; }
safety() { sh "$dir/update-safety.sh" "$@" 9>&-; }

# A Timeshift snapshot, when Timeshift is set up. sudo runs from this shell, not
# from a helper script: without a terminal it remembers the password per parent
# process, and pacman would ask for it again.
snapshot() {
    safety timeshift || return 0
    SUDO_ASKPASS="$dir/askpass.sh" sudo -A timeshift --create --scripted --comments "Before a system update" 9>&-
}

# Fails, with a notification, when a build for the next boot reported errors.
boot_ok() {
    broken=$(safety boot "$mark") && return 0
    notify -u critical "$(_t "Do not restart yet")" "$(_t "The kernel or boot image reported errors: %1" "$broken")"
    return 1
}

# Shown after an update that went through.
after_update() {
    if boot_ok && safety reboot; then
        notify -u critical "$(_t "Restart the computer")" "$(_t "The kernel was updated: some devices only work again after a restart.")"
    fi
    aside=$(safety pacnew)
    if [ -n "$aside" ]; then
        notify "$(_t "Configuration files to review")" "$aside"
    fi
}

open_terminal() {
    terminal="${ATOL_TERMINAL:-$(_app terminal kitty)}"
    if ! has "$terminal"; then
        notify "$(_t "Could not open the terminal")" "$(_t "%1 is not installed" "$terminal")"
        exit 1
    fi
    "$terminal" --title "System update" "$0" "$1" 9>&-
    qs ipc call updates check
}

# A notification with an "Open terminal" button; waits for it to be answered.
offer_terminal() {
    mode=$1
    shift
    [ "$(notify --action=open="$(_t "Open terminal")" "$@")" = open ] && open_terminal "$mode"
}

case $1 in
--run | --run-aur)
    # Ctrl+C cancels the running tool, not this script. A handler (unlike
    # ignoring the signal) is reset for the commands it starts.
    trap : INT
    if ! take_lock; then
        _t "An update is already running."; echo
    else
        # The shell only watches the lock once it knows about the run.
        qs ipc call updates probe 9>&-
        safety backup >/dev/null
        if ! snapshot; then
            _t "No snapshot before this update"; echo
        fi
        mark=$(safety mark)
        if [ "$1" = --run-aur ]; then
            yay -Sua 9>&-
        else
            # pacman first, on its own: `yay -Syu` stops before the
            # repositories when the AUR does not answer.
            # The keyring first: with an old one, new packages fail to verify.
            sudo pacman -Sy --needed --noconfirm archlinux-keyring 9>&- &&
                sudo pacman -Syu 9>&-
            has yay && yay -Sua 9>&-
            # Also after a failed or cancelled run.
            has flatpak && flatpak update 9>&-
            after_update
        fi
    fi
    release_lock
    printf '\n%s ' "$(_t "Press Enter to close.")"
    read -r _
    exit 0
    ;;
esac

take_lock || exit 1
mkdir -p "$(dirname "$log")"
: >"$log"
if ! safety space; then
    notify -u critical "$(_t "System update failed")" "$(_t "Not enough free disk space")"
    release_lock
    exit 1
fi
notify "$(_t "Update started")"
safety backup >>"$log" 2>&1 || echo "backup of the package lists failed" >>"$log"
if ! snapshot >>"$log" 2>&1; then
    notify -u critical "$(_t "No snapshot before this update")" "$(_t "Details in %1" "$log")"
fi

mark=$(safety mark)
pacman_run() { SUDO_ASKPASS="$dir/askpass.sh" sudo -A pacman "$@" --noconfirm >>"$log" 2>&1 9>&-; }
failed=
# The keyring first: with an old one, new packages fail to verify.
{ pacman_run -Sy --needed archlinux-keyring && pacman_run -Syu; } || failed=1
if [ -z "$failed" ] && has flatpak; then
    flatpak update -y --noninteractive >>"$log" 2>&1 9>&- || failed=1
fi
aur=
aur_unknown=
if [ -z "$failed" ] && has yay; then
    errors="$log.aur"
    aur=$(timeout "${ATOL_AUR_TIMEOUT:-60}" yay -Qua 2>"$errors" 9>&-)
    code=$?
    # yay exits 1 both when there is nothing and when the AUR cannot be
    # reached: only stderr tells them apart (same rule as UpdatesLogic.js).
    if [ -z "$aur" ] && { [ "$code" -gt 1 ] ||
        grep -qiE 'request failed|(^|[[:space:]])error:|^[[:space:]]*(->[[:space:]]*)?error([^-[:alnum:]_]|$)' "$errors"; }; then
        aur_unknown=1
    fi
    cat "$errors" >>"$log"
    rm -f "$errors"
fi

# Before the last notification, which may stay unanswered for hours.
release_lock
# Pending settings migrations (a dotfiles pull may have brought some).
sh "$dir/run-migrations.sh" >>"$log" 2>&1 9>&-
# The user's own hooks (~/.config/atol/hooks/post-update[.d]).
bash "$dir/hook.sh" post-update "$([ -n "$failed" ] && echo 1 || echo 0)" >>"$log" 2>&1 9>&-
qs ipc call updates check

if [ -n "$failed" ]; then
    boot_ok
    offer_terminal --run -u critical "$(_t "System update failed")" "$(_t "Details in %1" "$log")"
    exit 1
elif [ -n "$aur" ]; then
    after_update
    offer_terminal --run-aur "$(_t "System updated, AUR updates pending")"
elif [ -n "$aur_unknown" ]; then
    after_update
    offer_terminal --run-aur "$(_t "System updated, could not check the AUR")" "$(_t "Details in %1" "$log")"
else
    notify "$(_t "System updated")"
    after_update
fi
exit 0
