#!/bin/sh
# Installs the Atol login screen (greetd). Run with sudo from the repo.
#
#   sudo sh tools/install-greeter.sh             install or update the files
#   sudo sh tools/install-greeter.sh --enable    ... and use it from next boot
#   sudo sh tools/install-greeter.sh --disable   back to the console login
#
# Run it again after updating the shell: the greeter uses its own copy.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
share=/usr/share/atol-greeter

# The code the greeter runs: a copy of the shell, themes and Hyprland Lua.
stage() { # destination (must not exist)
    mkdir -p "$1/atol" "$1/hypr"
    shell=$repo/quickshell/.config/quickshell
    cp -rL "$shell/greeter.qml" "$shell/assets" "$shell/components" "$shell/config" "$shell/i18n" \
        "$shell/modules" "$shell/scripts" "$shell/services" "$1/"
    cp -rL "$repo/atol/.config/atol/defaults" "$repo/atol/.config/atol/themes" "$repo/atol/.config/atol/wallpapers" "$1/atol/"
    cp -rL "$repo/hypr/.config/hypr/lua" "$1/hypr/"
    cp "$repo/tools/greeter/session.sh" "$repo/tools/greeter/hyprland.lua" "$1/"
    chmod -R u=rwX,go=rX "$1"
    chmod 755 "$1/session.sh"
}

# --stage <dir> only builds that copy, without root (for tests).
if [ "${1:-}" = --stage ]; then
    stage "$2"
    exit 0
fi

[ "$(id -u)" = 0 ] || { echo "Run with sudo." >&2; exit 1; }

case ${1:-} in
--disable)
    systemctl disable greetd.service
    echo "greetd disabled: the next boot shows the console login."
    exit 0
    ;;
"" | --enable) ;;
*) echo "Unknown option: $1" >&2; exit 1 ;;
esac

user=${SUDO_USER:-}
[ -n "$user" ] && [ "$user" != root ] || { echo "Run with sudo from your own account." >&2; exit 1; }

missing=
for command in greetd agreety qs start-hyprland jq; do
    command -v "$command" >/dev/null || missing="$missing $command"
done
[ -z "$missing" ] || { echo "Missing:$missing (sudo pacman -S greetd quickshell hyprland jq)" >&2; exit 1; }
id greeter >/dev/null 2>&1 || { echo "No 'greeter' user: reinstall greetd." >&2; exit 1; }

# Owned by root: nothing a user can write is ever run.
rm -rf "$share.new"
stage "$share.new"
chown -R root:root "$share.new"
rm -rf "$share"
mv "$share.new" "$share"

install -d -m 755 /var/cache/atol-greeter
install -d -m 755 -o "$user" -g "$(id -gn "$user")" "/var/cache/atol-greeter/$user"
install -d -m 755 -o greeter -g greeter /var/lib/atol-greeter

mkdir -p /etc/greetd
if [ -f /etc/greetd/config.toml ] && [ ! -f /etc/greetd/config.toml.orig ]; then
    cp /etc/greetd/config.toml /etc/greetd/config.toml.orig
fi
install -m 644 "$repo/tools/greeter/greetd.toml" /etc/greetd/config.toml

echo "Installed. Now, in your session: qs ipc call greeter sync"
if [ "${1:-}" = --enable ]; then
    systemctl enable greetd.service
    echo "greetd enabled: the login screen starts on the next boot."
    echo "If it fails, Ctrl+Alt+F2 gives a console; then: sudo sh $repo/tools/install-greeter.sh --disable"
else
    echo "To use it at boot: sudo sh tools/install-greeter.sh --enable"
fi
