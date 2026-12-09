#!/bin/sh
# Run: sh tests/scripts/system_tweaks_test.sh
# tools/system-tweaks.sh against a throwaway folder standing in for /.
script="$(cd "$(dirname "$0")/../.." && pwd)/tools/system-tweaks.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
not() { ! "$@"; }
faillock=$dir/etc/security/faillock.conf
mkdir -p "$dir/etc/security"
printf '# deny = 3\nsilent\n' >"$faillock"
cp "$faillock" "$dir/original"

realtek=$dir/etc/modprobe.d/50-atol-rtw88.conf
ROOT=$dir sh "$script" --apply >/dev/null
check "no Realtek card: no driver options" not test -e "$realtek"
mkdir -p "$dir/sys/module/rtw88_8822ce"
ROOT=$dir sh "$script" --apply >/dev/null
check "Realtek card: driver options" grep -q disable_lps_deep=Y "$realtek"
rm -r "$dir/sys"
ROOT=$dir sh "$script" --revert >/dev/null
check "revert removes them without the card" not test -e "$realtek"
rm -rf "$dir/etc/systemd" "$dir/etc/NetworkManager" "$dir/etc/modprobe.d"
cp "$dir/original" "$faillock"

check "show succeeds" sh -c "ROOT=$dir sh '$script' >'$dir/out'"
check "show changes nothing" cmp -s "$faillock" "$dir/original"
check "show writes no files" not test -e "$dir/etc/systemd"

ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "apply: drop-in" grep -q '^SystemMaxUse=100M$' "$dir/etc/systemd/journald.conf.d/50-atol.conf"
check "apply: dispatcher runs" test -x "$dir/etc/NetworkManager/dispatcher.d/50-atol-resync-time"
check "apply: dispatcher is valid sh" sh -n "$dir/etc/NetworkManager/dispatcher.d/50-atol-resync-time"
check "apply: faillock" grep -q '^deny = 10$' "$faillock"
check "apply: faillock keeps what was there" grep -q '^silent$' "$faillock"

ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "apply twice: one block" test "$(grep -c '^deny = 10$' "$faillock")" = 1

ROOT=$dir sh "$script" --revert >/dev/null || failures=1
check "revert: faillock as before" cmp -s "$faillock" "$dir/original"
check "revert: drop-ins gone" not test -e "$dir/etc/systemd/journald.conf.d/50-atol.conf"
check "bad option" not sh -c "ROOT=$dir sh '$script' --nope 2>/dev/null"

exit $failures
