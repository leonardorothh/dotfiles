#!/bin/sh
# What scripts/system-update.sh does around an update, so it can be undone or
# at least understood afterwards.
#   update-safety.sh space      fails when / is almost full
#   update-safety.sh backup     writes the package lists and the Atol settings
#                               to ~/.local/state/atol/backups/<date>/ (keeps 5)
#   update-safety.sh snapshot   a Timeshift snapshot, when Timeshift is set up
#                               (exit 0 also when it is not)
#   update-safety.sh mark       prints where the pacman log ends now
#   update-safety.sh boot MARK  fails and prints the errors when a kernel module
#                               or boot image build failed after MARK
#   update-safety.sh reboot     succeeds when the running kernel was replaced
#   update-safety.sh pacnew     prints the configuration files pacman left aside
# Test hooks: ATOL_MIN_FREE_MB, ATOL_MODULES, ATOL_ETC, ATOL_PACMAN_LOG.
export LC_ALL=C.UTF-8
state=${XDG_STATE_HOME:-${HOME:-}/.local/state}/atol/backups
settings=${XDG_CONFIG_HOME:-${HOME:-}/.config}/atol/settings
modules=${ATOL_MODULES:-/usr/lib/modules}
etc=${ATOL_ETC:-/etc}
paclog=${ATOL_PACMAN_LOG:-/var/log/pacman.log}
has() { command -v "$1" >/dev/null 2>&1; }

case ${1:-} in
space)
    # A full disk in the middle of an upgrade leaves a broken system.
    has df || exit 0
    free=$(df -Pm / | awk 'NR == 2 { print $4 }')
    case $free in '' | *[!0-9]*) exit 0 ;; esac
    [ "$free" -ge "${ATOL_MIN_FREE_MB:-3072}" ]
    ;;
backup)
    has pacman || exit 0
    dir=$state/$(date +%Y-%m-%d_%H-%M-%S) || exit 1
    mkdir -p "$dir" || exit 1
    chmod 700 "$state" "$dir"
    pacman -Q >"$dir/packages.txt" || exit 1
    pacman -Qqe >"$dir/explicit.txt" || exit 1
    # Packages from outside the repositories (AUR); none is not an error.
    pacman -Qqm >"$dir/aur.txt" || :
    if [ -d "$settings" ] && has tar; then
        # -h: the settings folder may be a link into the dotfiles.
        tar -C "$settings/.." -chzf "$dir/settings.tar.gz" settings || exit 1
    fi
    ls -1d "$state"/????-??-??_??-??-?? 2>/dev/null | sort -r | tail -n +6 | while read -r old; do
        rm -rf "$old"
    done
    echo "$dir"
    ;;
snapshot)
    has timeshift || exit 0
    # Installed but never configured: there is nowhere to write to.
    grep -q '"backup_device_uuid" *: *"[^"]' "$etc/timeshift/timeshift.json" 2>/dev/null || exit 0
    SUDO_ASKPASS="${0%/*}/askpass.sh" sudo -A timeshift --create --scripted --comments "Before a system update"
    ;;
mark)
    if [ -r "$paclog" ]; then wc -l <"$paclog"; else echo 0; fi
    ;;
boot)
    # mkinitcpio and dkms can fail while pacman still succeeds: only the log
    # tells. /boot itself is readable by root alone.
    [ -r "$paclog" ] || exit 0
    found=$(tail -n "+$((${2:-0} + 1))" "$paclog" |
        grep -E '\[ALPM-SCRIPTLET\] (==> ERROR|.*errors were encountered during the build)')
    [ -n "$found" ] || exit 0
    echo "$found" | tail -n 3 | sed 's/^.*\[ALPM-SCRIPTLET\] //'
    exit 1
    ;;
reboot)
    # Without its modules the running kernel cannot load anything new (USB
    # devices, VPN) until a restart.
    [ -d "$modules" ] && [ ! -d "$modules/$(uname -r)" ]
    ;;
pacnew)
    find "$etc" \( -name '*.pacnew' -o -name '*.pacsave' \) 2>/dev/null
    ;;
*)
    echo "Usage: update-safety.sh space|backup|snapshot|mark|boot|reboot|pacnew" >&2
    exit 2
    ;;
esac
