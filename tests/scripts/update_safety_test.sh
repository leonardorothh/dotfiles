#!/bin/sh
# Run: sh tests/scripts/update_safety_test.sh
# scripts/update-safety.sh in a throwaway home with stand-in pacman, sudo and
# timeshift: nothing on the system is read or changed.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/update-safety.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
not() { ! "$@"; }
called() { grep -q -- "$1" "$dir/calls" 2>/dev/null; }

mkdir -p "$dir/bin" "$dir/home/.config/atol/settings" "$dir/etc/timeshift" "$dir/modules"
echo '{"a":1}' >"$dir/home/.config/atol/settings/bar.json"
stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$dir" "$2" >"$dir/bin/$1"
    chmod +x "$dir/bin/$1"
}
stub pacman 'case $1 in -Q) echo "linux 1.0" ;; -Qqe) echo linux ;; -Qqm) exit 1 ;; esac'
stub sudo 'exit ${SUDO_EXIT:-0}'
stub timeshift 'exit 0'
run() { env HOME="$dir/home" XDG_STATE_HOME="$dir/state" XDG_CONFIG_HOME="$dir/home/.config" ATOL_ETC="$dir/etc" ATOL_MODULES="$dir/modules" PATH="$dir/bin:$PATH" "$@"; }

check "space: enough" run ATOL_MIN_FREE_MB=1 sh "$script" space
check "space: not enough" not run ATOL_MIN_FREE_MB=999999999 sh "$script" space

backups=$dir/state/atol/backups
mkdir -p "$backups/2020-01-0"1_00-00-00 "$backups/2020-01-02_00-00-00" "$backups/2020-01-03_00-00-00" "$backups/2020-01-04_00-00-00" "$backups/2020-01-05_00-00-00" "$backups/mine"
made=$(run sh "$script" backup)
check "backup: succeeds without AUR packages" test -n "$made"
check "backup: package versions" grep -q "linux 1.0" "$made/packages.txt"
check "backup: explicit packages" grep -q linux "$made/explicit.txt"
check "backup: settings" sh -c "tar -tzf '$made/settings.tar.gz' | grep -q settings/bar.json"
check "backup: private" test "$(stat -c %a "$made")" = 700
check "backup: keeps five" test "$(ls -d "$backups"/????-??-??_??-??-?? | wc -l)" = 5
check "backup: oldest dropped" not test -e "$backups/2020-01-01_00-00-00"
check "backup: other folders left alone" test -d "$backups/mine"

: >"$dir/calls"
check "snapshot: not configured is not an error" run sh "$script" snapshot
check "snapshot: not configured does nothing" not called "^sudo"
echo '{ "backup_device_uuid" : "" }' >"$dir/etc/timeshift/timeshift.json"
run sh "$script" snapshot
check "snapshot: no device does nothing" not called "^sudo"
echo '{ "backup_device_uuid" : "abcd" }' >"$dir/etc/timeshift/timeshift.json"
check "snapshot: configured" run sh "$script" snapshot
check "snapshot: through askpass" called "^sudo -A timeshift --create --scripted"
check "snapshot: failure is reported" not run SUDO_EXIT=1 sh "$script" snapshot

mkdir -p "$dir/modules/$(uname -r)"
check "reboot: same kernel" not run sh "$script" reboot
rmdir "$dir/modules/$(uname -r)"
check "reboot: replaced kernel" run sh "$script" reboot

check "pacnew: none" test -z "$(run sh "$script" pacnew)"
: >"$dir/etc/pacman.conf.pacnew"
check "pacnew: found" sh -c "[ \"\$1\" = '$dir/etc/pacman.conf.pacnew' ]" sh "$(run sh "$script" pacnew)"

exit $failures
