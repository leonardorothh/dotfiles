#!/bin/sh
# Run: sh tests/scripts/apps_test.sh
# scripts/apps.sh: the user's settings/apps.json wins over defaults/apps.json,
# and the fallback applies when neither file has the key.
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/atol/defaults" "$tmp/atol/settings"
printf '{"terminal":"kitty","browser":"brave-origin"}' >"$tmp/atol/defaults/apps.json"
export XDG_CONFIG_HOME=$tmp
. "$here/../../quickshell/.config/quickshell/scripts/apps.sh"
fail=0
check() { [ "$2" = "$3" ] && echo "PASS $1" || { echo "FAIL $1: expected '$3', got '$2'"; fail=1; }; }

check "default" "$(_app terminal)" kitty
printf '{"terminal":"foot"}' >"$tmp/atol/settings/apps.json"
check "user overrides" "$(_app terminal)" foot
check "other key keeps default" "$(_app browser)" brave-origin
check "fallback" "$(_app fileManager nautilus)" nautilus
printf 'not json' >"$tmp/atol/settings/apps.json"
check "broken user file" "$(_app terminal)" kitty
exit $fail
