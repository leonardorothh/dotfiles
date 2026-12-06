#!/usr/bin/env bash
# Builds the per-mode folder colors for Papirus, without root.
#
#   papirus-folders-user.sh <dark color> <light color>
#
# Writes two small icon themes in ~/.local/share/icons:
#   Papirus-Atol-Dark   inherits Papirus-Dark,  folders in <dark color>
#   Papirus-Atol-Light  inherits Papirus-Light, folders in <light color>
# Each holds only links: for every folder and user-dir icon of the color
# (folder-<color>[-*].svg, user-<color>[-*].svg), a link with the color left
# out of the name (folder.svg, folder-documents.svg, user-home.svg), the same
# renaming papirus-folders does, but outside /usr/share. The shell applies
# Papirus-Atol-<Mode> when the icon theme is Papirus (Look.iconThemeFor).
# Idempotent: a theme whose color did not change is left as is.

set -eu
dark=${1:?usage: $0 <dark color> <light color>}
light=${2:?usage: $0 <dark color> <light color>}
[[ $dark =~ ^[a-z]+$ && $light =~ ^[a-z]+$ ]] || { echo "papirus-folders-user: bad color" >&2; exit 2; }

src_root=/usr/share/icons
dest_root=${XDG_DATA_HOME:-$HOME/.local/share}/icons
[[ -f $src_root/Papirus/index.theme ]] || { echo "papirus-folders-user: Papirus is not installed" >&2; exit 1; }

build() {
    local mode=$1 color=$2
    local parent=Papirus-$mode dest=$dest_root/Papirus-Atol-$mode
    local stamp=$dest/.color
    [[ -f $stamp && $(<"$stamp") == "$color" && -f $dest/index.theme ]] && return 0
    [[ -f $src_root/Papirus/48x48/places/folder-$color.svg ]] || {
        echo "papirus-folders-user: no '$color' folders in Papirus" >&2
        return 1
    }

    local tmp
    tmp=$(mktemp -d "$dest_root/.Papirus-Atol-$mode.XXXXXX")
    local -a dirs=()
    local size_dir size places file name
    for size_dir in "$src_root/$parent"/*/; do
        size=$(basename "$size_dir")
        places=$size_dir/places
        [[ -d $places ]] || continue
        local found=0
        for file in "$places"/folder-"$color"{-*,}.svg "$places"/user-"$color"{-*,}.svg; do
            [[ -e $file ]] || continue
            name=$(basename "$file")
            name=${name/-$color/}
            mkdir -p "$tmp/$size/places"
            ln -sf "$(readlink -f "$file")" "$tmp/$size/places/$name"
            found=1
        done
        ((found)) && dirs+=("$size/places")
    done

    {
        printf '[Icon Theme]\nName=Papirus Atol %s\nComment=Papirus %s with %s folders (Atol Shell)\n' "$mode" "$mode" "$color"
        printf 'Inherits=%s\nHidden=true\n' "$parent"
        printf 'Directories=%s\n' "$(IFS=,; echo "${dirs[*]}")"
        # Each directory's section (Size, Scale, Context, Type) from Papirus.
        local d
        for d in "${dirs[@]}"; do
            printf '\n'
            awk -v sec="[$d]" '$0 == sec { on = 1; print; next } /^\[/ { on = 0 } on && NF' "$src_root/Papirus/index.theme"
        done
    } >"$tmp/index.theme"
    printf '%s\n' "$color" >"$tmp/.color"

    rm -rf "$dest"
    mv "$tmp" "$dest"
    gtk-update-icon-cache -q -f -t "$dest" 2>/dev/null || true
}

mkdir -p "$dest_root"
build Dark "$dark"
build Light "$light"
