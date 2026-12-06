#!/bin/sh
# Run: sh tests/theme_migration_test.sh
# The theme-default-to-atol migration with a throwaway settings folder.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
migration=$(ls "$repo"/rice/.config/rice/migrations/*-theme-default-to-atol.sh)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL $1"; exit 1; }
same() { python3 -I -c 'import json,sys; sys.exit(json.load(open(sys.argv[1])) != json.loads(sys.argv[2]))' "$1" "$2"; }
run() {
    RICE_SETTINGS=$tmp/settings RICE_STATE=$tmp/state RICE_DEFAULTS=$repo/rice/.config/rice/defaults sh "$migration"
}
case_() { # name, user file, expected file
    rm -rf "$tmp/settings" "$tmp/state"
    mkdir -p "$tmp/settings"
    printf '%s' "$2" >"$tmp/settings/theme.json"
    run || fail "$1: exit"
    [ "$3" = KEEP ] && { [ "$(cat "$tmp/settings/theme.json")" = "$2" ] || fail "$1: changed"; return; }
    same "$tmp/settings/theme.json" "$3" || fail "$1: got $(cat "$tmp/settings/theme.json")"
}

case_ "default dark becomes the default" '{"name": "default", "variant": "dark", "mode": "dark"}' '{}'
case_ "default light keeps light" '{"name": "default", "variant": "light", "mode": "light"}' '{"variant": "light", "mode": "light"}'
case_ "other theme untouched" '{"name": "nord", "variant": "nord", "mode": "dark"}' KEEP
case_ "broken file untouched" '{broken' KEEP
case_ "empty file untouched" '{}' KEEP

rm -rf "$tmp/settings" "$tmp/state"
run || fail "no settings file"
echo "PASS theme migration"
