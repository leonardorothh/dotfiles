#!/bin/sh
# Run: sh tests/scripts/rename_from_rice_test.sh
# scripts/rename-from-rice.sh against a throwaway HOME.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/rename-from-rice.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "${dir:?}"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
not() { ! "$@"; }
run() { env -i PATH="$PATH" HOME="$dir" sh "$script"; }

run
check "a system without the old name: nothing made" not test -e "$dir/.config/atol"

mkdir -p "$dir/.config/rice/settings" "$dir/.config/rice/hooks" "$dir/.local/state/rice/migrations" "$dir/.local/share/rice" "$dir/.config/atol/settings"
printf '{"avatar": "%s/.local/share/rice/a.png"}\n' "$dir" >"$dir/.config/rice/settings/profile.json"
: >"$dir/.local/share/rice/a.png"
: >"$dir/.local/state/rice/migrations/1-done"
ln -s "$dir/gone" "$dir/.config/rice/defaults"
run
check "settings moved, over an empty folder" test -f "$dir/.config/atol/settings/profile.json"
check "saved path follows" grep -qF "$dir/.local/share/atol/a.png" "$dir/.config/atol/settings/profile.json"
check "data moved" test -f "$dir/.local/share/atol/a.png"
check "migration markers moved" test -f "$dir/.local/state/atol/migrations/1-done"
check "old folders gone" not test -e "$dir/.config/rice"
run
check "twice is harmless" test -f "$dir/.config/atol/settings/profile.json"

mkdir -p "$dir/.cache/rice/wallpapers" "$dir/.cache/atol/wallpapers"
: >"$dir/.cache/rice/wallpapers/a.jpg"
: >"$dir/.cache/rice/usage.json"
echo new >"$dir/.cache/atol/binds.json"
echo old >"$dir/.cache/rice/binds.json"
run
check "cache folders are merged" test -f "$dir/.cache/atol/wallpapers/a.jpg"
check "cache files follow" test -f "$dir/.cache/atol/usage.json"
check "a newer file stays" grep -q new "$dir/.cache/atol/binds.json"

mkdir -p "$dir/.config/rice/settings"
echo old >"$dir/.config/rice/settings/profile.json"
run
check "nothing is overwritten" grep -q avatar "$dir/.config/atol/settings/profile.json"
check "the old copy stays" test -f "$dir/.config/rice/settings/profile.json"
exit $failures
