#!/bin/sh
# Temporary user and a minimal GNOME, to test switching users and sessions in
# the greeter. Run with sudo from your own terminal (it asks for a password).
#
#   sudo sh tools/greeter/test-env.sh          create
#   sudo sh tools/greeter/test-env.sh --undo   remove the user and GNOME
set -eu
user=teste
packages="gnome-shell gnome-session gnome-control-center"
cache=/var/cache/atol-greeter/$user
themes=/usr/share/atol-greeter/rice/themes
# Marks the account as made here, so --undo never deletes a real one.
comment="Atol greeter test"

die() { echo "$1" >&2; exit 1; }
ours() { [ "$(getent passwd "$user" | cut -d: -f5)" = "$comment" ]; }

[ "$(id -u)" = 0 ] || die "Run with sudo."
! getent passwd "$user" >/dev/null || ours || die "A user '$user' already exists: not touching it."

case ${1:-} in
--undo)
    if ours; then
        ! loginctl show-user "$user" >/dev/null 2>&1 ||
            die "'$user' still has a session: log out, reboot and try again."
        userdel -r "$user"
        rm -rf "$cache"
    fi
    installed=
    for package in $packages; do
        ! pacman -Q "$package" >/dev/null 2>&1 || installed="$installed $package"
    done
    # shellcheck disable=SC2086 # one word per package
    [ -z "$installed" ] || pacman -Rns $installed
    exit 0
    ;;
"") ;;
*) die "Unknown option: $1" ;;
esac

[ -d "$themes" ] || die "Install the greeter first: sudo sh tools/install-greeter.sh"

# No -y: a partial refresh could break the system. If a download fails with
# 404, update everything (sudo pacman -Syu), reboot and run this again.
# shellcheck disable=SC2086 # one word per package
pacman -S --needed $packages

ours || useradd -m -s /bin/bash -c "$comment" "$user"
echo "Password for the user '$user':"
passwd "$user"

# A light theme and English, so the greeter visibly changes with the user.
install -d -m 755 -o "$user" -g "$user" "$cache" "$cache/settings"
printf '{"name":"atol","variant":"light","mode":"light"}\n' >"$cache/settings/theme.json"
printf '{"language":"en","name":"Teste"}\n' >"$cache/user.json"
cp "$themes/atol/light.json" "$cache/theme.json"
chown -R "$user:$user" "$cache"
chmod -R u=rwX,go=rX "$cache"

echo "Done. Reboot, then pick the user and the session on the login screen."
