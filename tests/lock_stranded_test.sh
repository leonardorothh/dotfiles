#!/usr/bin/env bash
# Exit 0: the compositor holds a lock nobody owns. 1: unlocked.
# 2: cannot tell yet, or another locker is alive.
# Run: bash tests/lock_stranded_test.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
script=$root/quickshell/.config/quickshell/scripts/lock-stranded.sh
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
fail=0
mkdir -p "$tmp/bin"
printf '#!/bin/sh\ncat "%s/monitors"\n' "$tmp" >"$tmp/bin/hyprctl"
printf '#!/bin/sh\ncat "%s/instances"\n' "$tmp" >"$tmp/bin/qs"
printf '#!/bin/sh\n[ -f "%s/hyprlock" ]\n' "$tmp" >"$tmp/bin/pgrep"
chmod +x "$tmp/bin/hyprctl" "$tmp/bin/qs" "$tmp/bin/pgrep"
expect() {
    # The script's parent stands for the shell asking.
    PATH="$tmp/bin:$PATH" sh "$script"
    got=$?
    if [ $got = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: exit $got, want $2"; fail=1; fi
}
printf '[{"solitaryBlockedBy":["LOCK","CANDIDATE"]}]' >"$tmp/monitors"
printf '[{"pid":%s}]' $$ >"$tmp/instances"
expect "lock with only this shell alive is stranded" 0
printf '[{"pid":%s},{"pid":1}]' $$ >"$tmp/instances"
expect "another shell instance owns it" 2
printf '[{"pid":%s}]' $$ >"$tmp/instances"
: >"$tmp/hyprlock"
expect "hyprlock owns it" 2
rm -f "$tmp/hyprlock"
printf '[{"solitaryBlockedBy":["WINDOWED"]},{"solitaryBlockedBy":["WORKSPACE"]}]' >"$tmp/monitors"
expect "no lock" 1
printf '[{"solitaryBlockedBy":null}]' >"$tmp/monitors"
expect "nothing blocking means unlocked" 1
printf '[{"solitaryBlockedBy":["WORKSPACE"]}]' >"$tmp/monitors"
expect "monitor without a workspace cannot answer" 2
printf '[]' >"$tmp/monitors"
expect "no monitor cannot answer" 2
printf 'garbage' >"$tmp/monitors"
expect "unreadable answer" 2
exit $fail
