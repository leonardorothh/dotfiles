#!/bin/sh
# Run: sh tests/migrations_test.sh
# scripts/run-migrations.sh and the first migration (prune-defaults) with a
# throwaway HOME.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
runner=$repo/quickshell/.config/quickshell/scripts/run-migrations.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cfg=$tmp/.config/atol
state=$tmp/.local/state/atol
mkdir -p "$cfg/migrations" "$cfg/defaults" "$cfg/settings"
cp "$repo"/atol/.config/atol/migrations/*-prune-defaults.sh "$cfg/migrations/"
run() { HOME="$tmp" XDG_STATE_HOME="" sh "$runner"; }
fail() { echo "FAIL $1"; exit 1; }
same() { python3 -I -c 'import json,sys; sys.exit(json.load(open(sys.argv[1])) != json.loads(sys.argv[2]))' "$1" "$2"; }

echo '{"a": 1, "b": true, "list": [1, 2], "map": {}, "group": {"x": 1, "y": "s"}}' >"$cfg/defaults/d.json"
echo '{"a": 1, "b": 1, "list": [1, 2], "map": {}, "group": {"x": 1, "y": "t"}, "old": 5}' >"$cfg/settings/d.json"
echo '{"a": 1}' >"$cfg/settings/nodefaults.json"
echo '{broken' >"$cfg/settings/bad.json"
echo '{"a": 1}' >"$cfg/defaults/bad.json"

run || fail "runner exit"
same "$cfg/settings/d.json" '{"b": 1, "group": {"y": "t"}, "old": 5}' || fail "pruned to the changes ($(cat "$cfg/settings/d.json"))"
same "$cfg/settings/nodefaults.json" '{"a": 1}' || fail "file without defaults kept"
[ "$(cat "$cfg/settings/bad.json")" = '{broken' ] || fail "broken file kept"
[ -e "$state/migrations/$(basename "$cfg"/migrations/*-prune-defaults.sh .sh)" ] || fail "marker"
backups=$(ls "$state/backups")
[ "$(echo "$backups" | wc -l)" = 1 ] || fail "one backup"
grep -q '"old": 5' "$state/backups/$backups/d.json" || fail "backup holds the old file"

run || fail "second run"
[ "$(ls "$state/backups" | wc -l)" = 1 ] || fail "ran twice"

# A failure stops the run and leaves no marker; later ones wait.
echo 'exit 3' >"$cfg/migrations/2000000000-fails.sh"
echo ': >"$ATOL_STATE/after"' >"$cfg/migrations/2000000001-after.sh"
if run 2>"$tmp/err"; then fail "failure not reported"; fi
grep -q "2000000000-fails failed (exit 3)" "$tmp/err" || fail "failure message"
[ ! -e "$state/migrations/2000000000-fails" ] || fail "marker after failure"
[ ! -e "$state/after" ] || fail "later migration ran"
echo 'exit 0' >"$cfg/migrations/2000000000-fails.sh"
run || fail "retry"
[ -e "$state/migrations/2000000000-fails" ] && [ -e "$state/after" ] || fail "retry ran both"

# No migrations folder: nothing to do.
rm -rf "$cfg/migrations"
run || fail "no folder"
echo "PASS migrations"
