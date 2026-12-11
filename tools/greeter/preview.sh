#!/bin/sh
# Shows the greeter in a window of the running session, against a fake greetd
# (password: atol). Nothing of the real session or system is changed.
# Usage: sh tools/greeter/preview.sh [seconds]
repo=$(cd "$(dirname "$0")/../.." && pwd)
shell=$repo/quickshell/.config/quickshell
tmp=$(mktemp -d "${TMPDIR:-/tmp}/atol-greeter-preview.XXXXXX") || exit 1
user=$(id -un)
mkdir -p "$tmp/data/$user" "$tmp/home/.config/atol" "$tmp/bin"

# This user's real look, exported the way the shell does it.
wallpaper=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n 1)
ATOL_GREETER_DIR=$tmp/data sh "$shell/scripts/greeter-sync.sh" "$wallpaper"

# The preview must not reach the live session: no Hyprland commands, no
# power actions, no desktop settings over D-Bus.
printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/hyprctl"
printf '#!/bin/sh\necho "preview: systemctl $*" >&2\n' >"$tmp/bin/systemctl"
chmod +x "$tmp/bin/hyprctl" "$tmp/bin/systemctl"

python3 -I "$repo/tools/greeter/fake-greetd.py" "$tmp/greetd.sock" >"$tmp/greetd.log" &
server=$!
trap 'kill "$server" 2>/dev/null; rm -rf "$tmp"' EXIT INT TERM

export HOME="$tmp/home"
: >"$HOME/.atol-greeter-home"
cp -r "$repo/atol/.config/atol/defaults" "$repo/atol/.config/atol/themes" "$HOME/.config/atol/"
ATOL_GREETER_DIR=$tmp/data sh "$shell/scripts/greeter-load.sh" "$user"

unset XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_STATE_HOME HYPRLAND_INSTANCE_SIGNATURE
env PATH="$tmp/bin:$PATH" DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/no-bus" \
    GREETD_SOCK="$tmp/greetd.sock" ATOL_GREETER=1 ATOL_GREETER_PREVIEW=1 ATOL_GREETER_DIR="$tmp/data" \
    ATOL_GREETER_STATE="$tmp/state.json" ATOL_GREETER_WALLPAPERS="$repo/atol/.config/atol/wallpapers" \
    timeout "${1:-600}" qs -p "$shell/greeter.qml"
