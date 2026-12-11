#!/usr/bin/env bash
# Applies the UI font to GTK and Qt applications, and its size to kitty.
#
#   apply-fonts.sh <family> <size-px>
#
# The shell sizes text in px, GTK and Qt in points: pt = px * 0.75, rounded.
# - gsettings font-name / document-font-name (UI family) and
#   monospace-font-name.
# - gtk-3.0/gtk-4.0 settings.ini gtk-font-name.
# - qt5ct/qt6ct [Fonts] general (UI family) and fixed (monospace), Regular.
# - kitty/font-size.conf (generated, included by kitty.conf): the terminal
#   follows the UI text size, 13 px in the shell being 12 pt there.
# Idempotent: only rewrites what differs. Missing files are skipped.

set -u
family=${1-} size=${2-}
[[ -n $family && $size =~ ^[1-9][0-9]*$ ]] || { echo "usage: $0 <family> <size-px>" >&2; exit 2; }

# One writer at a time: the apply-*.sh scripts rewrite the same files.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/atol-appconf.lock"
flock 9

mono="JetBrainsMono Nerd Font Mono"
pt=$(((size * 3 + 2) / 4))

gs() {
    local value=${2//\\/\\\\}
    value="'${value//\'/\\\'}'"
    [[ $(gsettings get org.gnome.desktop.interface "$1") == "$value" ]] ||
        gsettings set org.gnome.desktop.interface "$1" "$value"
}

# set_key <file> <section> <key> <value>: set `key=value` inside [section],
# writing the file in place (renaming over it would break a stow symlink).
set_key() {
    local file=$1 new
    [[ -f $file ]] || return 0
    # ENVIRON, unlike awk -v and sed, takes the value literally.
    new=$(SECTION="[$2]" KEY="$3=" VALUE=$4 awk '
        function add() { print ENVIRON["KEY"] ENVIRON["VALUE"]; done = 1 }
        /^\[/ {
            if (inside && !done) add()
            inside = ($0 == ENVIRON["SECTION"])
        }
        inside && index($0, ENVIRON["KEY"]) == 1 { if (!done) add(); next }
        { print }
        END {
            if (!done) {
                if (!inside) print ENVIRON["SECTION"]
                add()
            }
        }
    ' "$file") || return 1
    [[ $new == "$(<"$file")" ]] || printf '%s\n' "$new" >"$file"
}

status=0
gs font-name "$family $pt" || status=1
gs document-font-name "$family $pt" || status=1
gs monospace-font-name "$mono $pt" || status=1

cfg=${XDG_CONFIG_HOME:-$HOME/.config}
for v in 3.0 4.0; do
    set_key "$cfg/gtk-$v/settings.ini" Settings gtk-font-name "$family $pt" || status=1
done

# QFont string: family, point size, pixel size, style hint, weight, ...
# Regular is 50 in Qt5 and 400 in Qt6, which also has more fields.
for v in 5 6; do
    if ((v == 5)); then
        rest="-1,5,50,0,0,0,0,0"
    else
        rest="-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"
    fi
    file=$cfg/qt${v}ct/qt${v}ct.conf
    set_key "$file" Fonts general "\"$family,$pt,$rest\"" || status=1
    set_key "$file" Fonts fixed "\"$mono,$pt,$rest\"" || status=1
done

if [[ -f $cfg/kitty/kitty.conf ]]; then
    wanted="font_size $((size > 7 ? size - 1 : 6)).0"
    if [[ ! -f $cfg/kitty/font-size.conf || $(<"$cfg/kitty/font-size.conf") != "$wanted" ]]; then
        if printf '%s\n' "$wanted" >"$cfg/kitty/font-size.conf"; then
            # Running terminals re-read their config (not from a test dir).
            [[ $cfg == "$HOME/.config" ]] && pkill -USR1 -x -u "$(id -u)" kitty
        else
            status=1
        fi
    fi
fi

exit $status
