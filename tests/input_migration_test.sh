#!/bin/sh
# Run: sh tests/input_migration_test.sh
# The keep-old-input-defaults migration with a throwaway settings folder.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
migration=$(ls "$repo"/rice/.config/rice/migrations/*-keep-old-input-defaults.sh)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL $1"; exit 1; }
same() { python3 -I -c 'import json,sys; sys.exit(json.load(open(sys.argv[1])) != json.loads(sys.argv[2]))' "$1" "$2"; }
run() { RICE_SETTINGS=$tmp/settings RICE_STATE=$tmp/state sh "$migration"; }
old='{"layouts": [{"layout": "br", "variant": ""}], "devices": [{"name": "epic-mouse-v1", "sensitivity": -0.5}]}'

# Fresh install: no settings folder, nothing written.
run || fail "fresh: exit"
[ ! -e "$tmp/settings" ] || fail "fresh: folder created"

mkdir -p "$tmp/settings"
run || fail "no file: exit"
same "$tmp/settings/input.json" "$old" || fail "no file: got $(cat "$tmp/settings/input.json")"

echo '{}' >"$tmp/settings/input.json"
run || fail "empty: exit"
same "$tmp/settings/input.json" "$old" || fail "empty: got $(cat "$tmp/settings/input.json")"

echo '{"layouts": [{"layout": "de", "variant": ""}], "repeatRate": 30}' >"$tmp/settings/input.json"
run || fail "own layout: exit"
same "$tmp/settings/input.json" '{"layouts": [{"layout": "de", "variant": ""}], "repeatRate": 30, "devices": [{"name": "epic-mouse-v1", "sensitivity": -0.5}]}' ||
    fail "own layout: got $(cat "$tmp/settings/input.json")"

echo '{broken' >"$tmp/settings/input.json"
run || fail "broken: exit"
[ "$(cat "$tmp/settings/input.json")" = '{broken' ] || fail "broken: changed"
echo "PASS input migration"
