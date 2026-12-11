#!/bin/sh
# Run: sh tests/scripts/greeter_data_test.sh
# scripts/greeter-sync.sh -> greeter-load.sh: the user's look reaches the
# greeter's temporary home, nothing is written without the installer's folder
# or outside a greeter home, and greeter-sessions.sh reads desktop files.
here=$(cd "$(dirname "$0")" && pwd)
scripts=$here/../../quickshell/.config/quickshell/scripts
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { [ "$2" = "$3" ] && echo "PASS $1" || { echo "FAIL $1: expected '$3', got '$2'"; fail=1; }; }

user=ana
real=$tmp/real
mkdir -p "$real/atol/defaults" "$real/atol/settings" "$real/atol/themes/mine" "$real/.cache/matugen" "$tmp/data"
cp "$here/../../atol/.config/atol/defaults/"*.json "$real/atol/defaults/"
printf '{"name":"mine","variant":"night"}' >"$real/atol/settings/theme.json"
printf '{"m":1}' >"$real/atol/themes/mine/night.json"
printf '{"c":1}' >"$real/.cache/matugen/colors.json"
printf '{"name":"Ana S"}' >"$real/atol/settings/profile.json"
printf '{"layouts":[{"layout":"br","variant":""}],"repeatRate":50}' >"$real/atol/settings/input.json"
printf 'picture' >"$real/.face"
printf 'wall' >"$tmp/wall.jpg"
sync() { HOME=$real XDG_CONFIG_HOME=$real USER=$user LANG=pt_BR.UTF-8 LC_MESSAGES= ATOL_GREETER_DIR=$tmp/data sh "$scripts/greeter-sync.sh" "$1"; }

sync "$tmp/wall.jpg"
check "no folder, nothing written" "$(ls -A "$tmp/data")" ""
mkdir "$tmp/data/$user"
sync "$tmp/wall.jpg"
out=$tmp/data/$user
check "wallpaper" "$(cat "$out/wallpaper")" wall
check "picture" "$(cat "$out/face")" picture
check "theme file" "$(cat "$out/theme.json")" '{"m":1}'
check "name and language" "$(jq -c . "$out/user.json")" '{"language":"pt","name":"Ana S"}'
check "layouts" "$(jq -r '.layouts[0].layout' "$out/keyboard.json")" br
check "only keyboard keys" "$(jq -r 'has("repeatRate")' "$out/keyboard.json")" false
check "readable by others" "$(stat -c %a "$out/wallpaper")" 644
check "no leftovers" "$(find "$out" -name '*.new' -o -name '*.tmp')" ""

home=$tmp/home
mkdir -p "$home"
load() { HOME=$home ATOL_GREETER_DIR=$tmp/data sh "$scripts/greeter-load.sh" "$1" 2>/dev/null; }
load $user
check "unmarked home is refused" "$(ls -A "$home")" ""
touch "$home/.atol-greeter-home"
load $user
check "accents" "$(cat "$home/.cache/matugen/colors.json")" '{"c":1}'
check "own theme" "$(cat "$home/.config/atol/themes/mine/night.json")" '{"m":1}'
check "language" "$(jq -r .code "$home/.config/atol/settings/language.json")" pt
check "keyboard" "$(jq -r '.layouts[0].layout' "$home/.config/atol/settings/input.json")" br
load someone-else
check "next user starts clean" "$(cat "$home/.config/atol/settings/theme.json" "$home/.cache/matugen/colors.json")" '{}
null'
load ../x
check "path in a user name" "$(cat "$home/.config/atol/settings/input.json")" '{}'

mkdir "$tmp/sessions"
printf '[Desktop Entry]\nName=Good\nExec=good --run\nDesktopNames=Good;\n[Desktop Action x]\nExec=bad\n' >"$tmp/sessions/good.desktop"
printf '[Desktop Entry]\nName=Hidden\nExec=x\nHidden=true\n' >"$tmp/sessions/hidden.desktop"
printf '[Desktop Entry]\nName=Gone\nExec=x\nTryExec=no-such-program-here\n' >"$tmp/sessions/gone.desktop"
check "sessions" "$(sh "$scripts/greeter-sessions.sh" "$tmp/sessions")" "$(printf 'good\tGood\tgood --run\tGood;')"
exit $fail
