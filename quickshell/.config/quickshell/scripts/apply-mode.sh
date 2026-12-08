#!/usr/bin/env bash
# Makes GTK and Qt apps follow the shell's dark/light mode.
#
#   apply-mode.sh <dark|light> <gtk theme> <icon theme>
#
# - gsettings: color-scheme, gtk-theme, icon-theme (GTK on Wayland and
#   libadwaita read these live).
# - gtk-3.0/gtk-4.0 settings.ini: same names, for apps that read the file.
# - qt5ct/qt6ct: icon_theme (Qt apps pick it up on their next start).
# - Mousepad: the Atol syntax colors of the mode (assets/gtksourceview).
# Idempotent: only rewrites a line whose value differs.

set -u
mode=$1 gtk=$2 icons=$3
[[ $mode == dark || $mode == light ]] || { echo "usage: $0 <dark|light> <gtk> <icons>" >&2; exit 2; }

# One writer at a time: the apply-*.sh scripts rewrite the same files.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/rice-appconf.lock"
flock 9

if [[ $mode == dark ]]; then scheme=prefer-dark prefer=1; else scheme=prefer-light prefer=0; fi

gs() {
    [[ $(gsettings get org.gnome.desktop.interface "$1") == "'$2'" ]] ||
        gsettings set org.gnome.desktop.interface "$1" "$2"
}
gs color-scheme "$scheme"
gs gtk-theme "$gtk"
gs icon-theme "$icons"

# set_key <file> <key> <value>: replace `key=...`, keeping the file in place
# (sed -i would turn a stow symlink into a plain file).
set_key() {
    local file=$1 key=$2 value=$3 tmp
    [[ -f $file ]] || return 0
    grep -qxF "$key=$value" "$file" && return 0
    tmp=$(sed "s|^$key=.*|$key=$value|" "$file") && printf '%s\n' "$tmp" >"$file"
}

cfg=${XDG_CONFIG_HOME:-$HOME/.config}
for v in 3.0 4.0; do
    f=$cfg/gtk-$v/settings.ini
    set_key "$f" gtk-theme-name "$gtk"
    set_key "$f" gtk-icon-theme-name "$icons"
    set_key "$f" gtk-application-prefer-dark-theme "$prefer"
done
for q in qt5ct qt6ct; do
    set_key "$cfg/$q/$q.conf" icon_theme "$icons"
done

# Mousepad: syntax colors of the mode. The schemes set no background, so the
# editor keeps the GTK theme's. A scheme the user picked is left alone.
schema=org.xfce.mousepad.preferences.view
if current=$(gsettings get "$schema" color-scheme 2>/dev/null); then
    case $current in
        "'none'" | "'atol-dark'" | "'atol-light'")
            styles=${XDG_DATA_HOME:-$HOME/.local/share}/gtksourceview-4/styles
            mkdir -p "$styles" && cp -- "${0%/*}/../assets/gtksourceview/atol-$mode.xml" "$styles/" &&
                gsettings set "$schema" color-scheme "atol-$mode"
            ;;
    esac
fi
