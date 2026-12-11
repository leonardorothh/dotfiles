#!/bin/bash
# Run: bash tests/scripts/disk_speedtest_test.sh
# A very short run of scripts/disk-speedtest.sh on the home disk.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/disk-speedtest.sh"
dir=$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/atol-disk-test.XXXXXX") || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }

out=$(DISK_PHASE=3 DISK_FILE_MB=8 DISK_JOBS=2 bash "$script" "$dir")
check "exit 0" test $? -eq 0
check "names the disk" grep -q '^disk .' <<<"$out"
check "read rate" grep -qE '^read [0-9]' <<<"$out"
check "write rate" grep -qE '^write [0-9]' <<<"$out"
check "nothing left in the folder" test -z "$(ls -A "$dir")"
check "nothing left in shm" test -z "$(ls /dev/shm/atol-disk-speed-* 2>/dev/null)"

DISK_FILE_MB=100000000 bash "$script" "$dir" >/dev/null 2>&1
check "not enough space" test $? -eq 4
: >"$dir/file"
bash "$script" "$dir/file" >/dev/null 2>&1
check "not a folder" test $? -eq 2
exit $failures
