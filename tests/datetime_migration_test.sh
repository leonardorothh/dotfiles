#!/bin/sh
# Run: sh tests/datetime_migration_test.sh
# The clock24h-to-datetime migration with a throwaway settings folder.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
migration=$(ls "$repo"/atol/.config/atol/migrations/*-clock24h-to-datetime.sh)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL $1"; exit 1; }
same() { python3 -I -c 'import json,sys; sys.exit(json.load(open(sys.argv[1])) != json.loads(sys.argv[2]))' "$1" "$2"; }
run() { ATOL_SETTINGS=$tmp/settings ATOL_STATE=$tmp/state sh "$migration"; }
start() { rm -rf "$tmp/settings" "$tmp/state"; mkdir -p "$tmp/settings"; printf '%s' "$1" >"$tmp/settings/bar.json"; }

start '{"clock24h": true, "height": 32}'
run || fail "24h: exit"
same "$tmp/settings/bar.json" '{"height": 32}' || fail "24h: bar.json $(cat "$tmp/settings/bar.json")"
same "$tmp/settings/datetime.json" '{"clock24h": true}' || fail "24h: datetime.json"

start '{"clock24h": false, "height": 32}'
run || fail "12h: exit"
same "$tmp/settings/bar.json" '{"height": 32}' || fail "12h: bar.json"
[ ! -e "$tmp/settings/datetime.json" ] || fail "12h: no file for the default"

start '{"height": 32}'
run || fail "no key: exit"
same "$tmp/settings/bar.json" '{"height": 32}' || fail "no key: changed"

start '{broken'
run || fail "broken: exit"
[ "$(cat "$tmp/settings/bar.json")" = '{broken' ] || fail "broken: changed"

start '{"clock24h": true}'
printf '{"shortDate": "dd/MM"}' >"$tmp/settings/datetime.json"
run || fail "merge: exit"
same "$tmp/settings/datetime.json" '{"shortDate": "dd/MM", "clock24h": true}' || fail "merge: kept the other key"

rm -rf "$tmp/settings" "$tmp/state"
run || fail "no settings folder"
echo "PASS datetime migration"
