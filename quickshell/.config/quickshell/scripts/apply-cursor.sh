#!/usr/bin/env bash
# Applies a cursor theme and size to the desktop.
#
#   apply-cursor.sh <theme> <size>
#
# - Hyprland: `hyprctl setcursor` (live; at start Hyprland reads the saved
#   values from ~/.config/rice/settings/appearance.json, see hypr lua/lib/settings.lua).
#   Its environment is updated too, for apps it starts later.
# - gsettings cursor-theme / cursor-size (GTK on Wayland, libadwaita).
# - gtk-3.0/gtk-4.0 settings.ini (apps that read the file, on next start).
# Idempotent: only rewrites what differs.

set -u
theme=$1 size=$2
[[ -n $theme && $size =~ ^[0-9]+$ ]] || { echo "usage: $0 <theme> <size>" >&2; exit 2; }

# One writer at a time: the apply-*.sh scripts rewrite the same files.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/rice-appconf.lock"
flock 9

hyprctl setcursor "$theme" "$size" >/dev/null

# XWayland keeps its own root cursor, which setcursor leaves untouched.
python3 "$(dirname "$0")/x-root-cursor.py" "$theme" "$size"

# Apps started by a keybind inherit Hyprland's environment, which is otherwise
# only refreshed on reload. The name goes into Lua code, so check it first.
if [[ $theme =~ ^[A-Za-z0-9\ ._+-]+$ ]]; then
    lua=
    for prefix in XCURSOR HYPRCURSOR; do
        lua+="hl.env('${prefix}_THEME', '$theme') hl.env('${prefix}_SIZE', '$size') "
    done
    hyprctl eval "$lua" >/dev/null
fi

gs() {
    [[ $(gsettings get org.gnome.desktop.interface "$1") == "$2" ]] ||
        gsettings set org.gnome.desktop.interface "$1" "$2"
}
gs cursor-theme "'$theme'"
gs cursor-size "$size"

# set_key <file> <key> <value>: replace or append `key=...`, keeping the file
# in place (sed -i would turn a stow symlink into a plain file).
set_key() {
    local file=$1 key=$2 value=$3 tmp
    [[ -f $file ]] || return 0
    grep -qxF "$key=$value" "$file" && return 0
    if grep -q "^$key=" "$file"; then
        tmp=$(sed "s|^$key=.*|$key=$value|" "$file") && printf '%s\n' "$tmp" >"$file"
    else
        printf '%s=%s\n' "$key" "$value" >>"$file"
    fi
}

cfg=${XDG_CONFIG_HOME:-$HOME/.config}
for v in 3.0 4.0; do
    set_key "$cfg/gtk-$v/settings.ini" gtk-cursor-theme-name "$theme"
    set_key "$cfg/gtk-$v/settings.ini" gtk-cursor-theme-size "$size"
done
