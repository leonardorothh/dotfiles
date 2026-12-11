#!/bin/sh
# Copies what the greeter shows into $ATOL_GREETER_DIR/<user>, a folder other
# users can read. Does nothing unless the installer made that folder for this
# user (tools/install-greeter.sh).
# Usage: greeter-sync.sh [wallpaper]
wallpaper=${1:-}
dir=${ATOL_GREETER_DIR:-/var/cache/atol-greeter}/${USER:-$(id -un)}
[ -d "$dir" ] && [ -w "$dir" ] || exit 0
config=${XDG_CONFIG_HOME:-$HOME/.config}
rice=$config/rice
umask 022
mkdir -p "$dir/settings" || exit 1

# Written aside and renamed: the greeter never reads half a file.
put() { # source destination
    [ -f "$1" ] || { rm -f "$2"; return; }
    cmp -s "$1" "$2" && return
    cp -- "$1" "$2.tmp" && chmod 644 "$2.tmp" && mv -f "$2.tmp" "$2"
}

# A defaults file with the user's changes over it.
merged() { # domain
    set -- "$rice/defaults/$1.json" "$rice/settings/$1.json"
    [ -f "$2" ] || set -- "$1"
    jq -s 'reduce .[] as $f ({}; . * $f)' "$@" 2>/dev/null
}

for domain in appearance bar datetime theme; do
    put "$rice/settings/$domain.json" "$dir/settings/$domain.json"
done

theme=$(merged theme | jq -r '"\(.name // "atol")/\(.variant // "dark")"')
case $theme in
*..* | /*) theme=atol/dark ;;
esac
put "$rice/themes/$theme.json" "$dir/theme.json"
put "$HOME/.cache/matugen/colors.json" "$dir/colors.json"
put "$wallpaper" "$dir/wallpaper"

avatar=$(merged profile | jq -r '.avatar // ""')
[ -n "$avatar" ] || avatar=$HOME/.face
put "$avatar" "$dir/face"

language=$(merged language | jq -r '.code // ""')
[ -n "$language" ] || language=${LC_MESSAGES:-${LANG:-en}}
name=$(merged profile | jq -r '.name // ""')
jq -n --arg language "$(printf %.2s "$language")" --arg name "$name" '{language: $language, name: $name}' >"$dir/user.json.new" &&
    put "$dir/user.json.new" "$dir/user.json"
rm -f "$dir/user.json.new"

# The password is typed in the same layouts as in the session.
merged input | jq '{layouts, capsLock, switchKeys, extraOptions, kbModel, numlock}' >"$dir/keyboard.json.new" &&
    put "$dir/keyboard.json.new" "$dir/keyboard.json"
rm -f "$dir/keyboard.json.new"
