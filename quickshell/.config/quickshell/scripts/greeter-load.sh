#!/bin/sh
# Builds the greeter's HOME from one user's exported folder. Everything is
# written, so nothing of the previously shown user stays.
# Usage: greeter-load.sh <user>
# $HOME must be the greeter's temporary home, marked by .atol-greeter-home:
# without the mark nothing is written, so a stray run never touches the
# settings of a real account.
[ -f "$HOME/.atol-greeter-home" ] || {
    echo "greeter-load: $HOME is not a greeter home" >&2
    exit 1
}
src=${ATOL_GREETER_DIR:-/var/cache/atol-greeter}/$1
case $1 in
"" | */* | .*) src=/nonexistent ;;
esac
atol=$HOME/.config/atol
mkdir -p "$atol/settings" "$HOME/.cache/matugen" || exit 1

# Replaced whole and only when it changed: the shell's file watchers never
# read half a file.
put() { # destination; the content on stdin
    cat >"$1.new" || return
    if cmp -s "$1.new" "$1"; then
        rm -f "$1.new"
    else
        mv -f "$1.new" "$1"
    fi
}
take() { # source destination fallback
    if [ -f "$1" ]; then
        put "$2" <"$1"
    else
        printf '%s\n' "$3" | put "$2"
    fi
}

for domain in appearance bar datetime theme; do
    take "$src/settings/$domain.json" "$atol/settings/$domain.json" '{}'
done
language=$(jq -r '.language // ""' "$src/user.json" 2>/dev/null)
jq -n --arg code "$language" '{code: $code}' | put "$atol/settings/language.json"
take "$src/colors.json" "$HOME/.cache/matugen/colors.json" null
take "$src/keyboard.json" "$atol/settings/input.json" '{}'

# A theme the user made is not among the installed ones.
theme=$(jq -r '"\(.name // "atol")/\(.variant // "dark")"' "$atol/settings/theme.json" 2>/dev/null)
case $theme in
*..* | /* | "") theme=atol/dark ;;
esac
if [ -f "$src/theme.json" ]; then
    mkdir -p "$atol/themes/${theme%/*}"
    put "$atol/themes/$theme.json" <"$src/theme.json"
fi
