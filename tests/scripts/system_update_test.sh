#!/bin/sh
# Run: sh tests/scripts/system_update_test.sh
# Background update, terminal runs, lock and notifications. PATH holds only
# stand-in tools and a few coreutils: nothing is installed, no real sudo.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/system-update.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
pass() { echo "PASS $1"; }
fail() { echo "FAIL $1"; failures=1; }
check() { name=$1; shift; if "$@"; then pass "$name"; else fail "$name"; fi; }
called() { grep -q -- "$1" "$dir/calls" 2>/dev/null; }
not_called() { ! called "$1"; }

# A fresh sandbox: $bin is the whole PATH.
setup() {
    rm -rf "$dir/bin" "$dir/run" "$dir/cache" "$dir/calls" "$dir/pacman.log"
    bin=$dir/bin
    mkdir -p "$bin" "$dir/run" "$dir/cache"
    for tool in sh env cat rm sleep grep mkdir dirname flock setsid timeout wc tail sed sort; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    stub sudo 'exit ${SUDO_EXIT:-0}'
    stub flatpak 'exit 0'
    stub yay '[ "$1" = -Qua ] || exit 0; [ -n "$AUR" ] && echo "$AUR" && exit 0; exit 1'
    stub qs 'exit 0'
    stub kitty 'exit 0'
    stub notify-send 'case "$*" in *--action*) sleep ${NOTIFY_SLEEP:-0}; echo "$NOTIFY_ANSWER" ;; esac'
}
stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$dir" "$2" > "$bin/$1"
    chmod +x "$bin/$1"
}
run() { env -i PATH="$bin" XDG_RUNTIME_DIR="$dir/run" XDG_CACHE_HOME="$dir/cache" ATOL_PACMAN_LOG="$dir/pacman.log" ATOL_ETC="$dir/etc" "$@" </dev/null >"$dir/out" 2>&1; }

setup
run "$script"
check "success exits 0" test $? = 0
check "pacman through sudo askpass" called "^sudo -A pacman -Syu --noconfirm$"
check "flatpak unattended" called "^flatpak update -y --noninteractive$"
check "start notification" called "^notify-send .*Update started"
check "success notification" called "^notify-send .*System updated$"
check "recheck" called "^qs ipc call updates check$"
check "AUR not installed unattended" not_called "^yay -S"

setup
run AUR="foo 1 -> 2" NOTIFY_ANSWER=open "$script"
check "AUR notification" called "^notify-send .*System updated, AUR updates pending"
check "AUR terminal on open" called "^kitty --title System update .*system-update.sh --run-aur$"

setup
run AUR="foo 1 -> 2" "$script"
check "no terminal unless asked" not_called "^kitty"

setup
run SUDO_EXIT=1 NOTIFY_ANSWER=open "$script"
check "failure notification" called "^notify-send .*-u critical.*System update failed"
check "flatpak skipped after failure" not_called "^flatpak update"
check "full terminal on open" called "^kitty --title System update .*system-update.sh --run$"

setup
run AUR=x NOTIFY_ANSWER=open ATOL_TERMINAL=atol-no-such-terminal "$script"
check "missing terminal" called "atol-no-such-terminal is not installed"

setup
flock "$dir/run/atol-system-update.lock" sleep 5 &
holder=$!
sleep 0.3
run "$script"
code=$?
check "second run refused" test "$code" != 0
check "second run starts nothing" not_called "^sudo"
kill $holder 2>/dev/null
wait $holder 2>/dev/null
pkill -f "$dir/run/atol-system-update.lock" 2>/dev/null
sleep 0.3

setup
run AUR=x NOTIFY_SLEEP=4 "$script" &
waiting=$!
sleep 1.5
check "recheck before the last notification is answered" called "^qs ipc call updates check$"
check "lock free while it waits" flock -n "$dir/run/atol-system-update.lock" true
wait $waiting

setup
rm "$bin/yay" "$bin/flatpak"
run "$script"
check "without yay and flatpak" called "^notify-send .*System updated$"

setup
# Ctrl+C during yay (SIGINT to the whole foreground group) must not skip
# Flatpak or the final prompt.
stub yay 'kill -INT 0; sleep 1'
env -i PATH="$bin" XDG_RUNTIME_DIR="$dir/run" setsid -w "$script" --run </dev/null >"$dir/out" 2>&1
check "flatpak after Ctrl+C" called "^flatpak update"
check "final prompt after Ctrl+C" grep -q "Press Enter to close." "$dir/out"

setup
run "$script" --run-aur
check "AUR terminal run" called "^yay -Sua$"
check "AUR terminal run skips flatpak" not_called "^flatpak"

check "terminal run tells the shell" called "^qs ipc call updates probe$"

setup
run "$script" --run
check "full terminal run tells the shell" called "^qs ipc call updates probe$"

setup
stub yay 'echo " -> request failed" >&2; exit 1'
run "$script" --run
check "repositories updated with unreachable AUR" called "^sudo pacman -Syu$"
check "AUR updated on its own" called "^yay -Sua$"

setup
stub yay 'echo " -> error: request failed" >&2; exit 1'
run "$script"
check "unreachable AUR is not called updated" called "^notify-send .*System updated, could not check the AUR"
check "no plain success with unreachable AUR" not_called "^notify-send .*System updated$"

setup
stub yay 'echo "warning: libgpg-error is newer" >&2; exit 1'
run "$script"
check "a yay warning is still success" called "^notify-send .*System updated$"

setup
stub yay 'sleep 5'
run ATOL_AUR_TIMEOUT=1 "$script"
check "stalled AUR query times out" called "^notify-send .*System updated, could not check the AUR"

setup
run "$script"
check "keyring before the rest" called "^sudo -A pacman -Sy --needed archlinux-keyring --noconfirm$"
check "keyring comes first" sh -c "grep '^sudo' '$dir/calls' | { read -r first; case \$first in *archlinux-keyring*) ;; *) exit 1 ;; esac; }"

setup
stub sudo 'case "$*" in *-Syu*) echo "[now] [ALPM-SCRIPTLET] ==> ERROR: module not found" >>"'"$dir"'/pacman.log" ;; esac'
run "$script"
check "boot build error is announced" called "^notify-send .*Do not restart yet .*module not found"

setup
echo "[old] [ALPM-SCRIPTLET] ==> ERROR: an old failure" >"$dir/pacman.log"
run "$script"
check "old errors are ignored" not_called "Do not restart yet"

# Without a terminal sudo remembers the password per parent process: the
# snapshot and pacman must share one, or the island asks twice.
setup
mkdir -p "$dir/etc/timeshift"
echo '{ "backup_device_uuid" : "abcd" }' >"$dir/etc/timeshift/timeshift.json"
stub timeshift 'exit 0'
stub sudo 'echo $PPID >>"'"$dir"'/parents"'
rm -f "$dir/parents"
run "$script"
check "snapshot before the update" called "^sudo -A timeshift --create --scripted"
check "one sudo parent, one password" test "$(sort -u "$dir/parents" | wc -l)" = 1

setup
mkdir -p "$dir/etc/timeshift"
echo '{ "backup_device_uuid" : "abcd" }' >"$dir/etc/timeshift/timeshift.json"
stub timeshift 'exit 0'
stub sudo 'case "$*" in *timeshift*) exit 1 ;; esac'
run "$script"
check "failed snapshot is announced" called "^notify-send .*No snapshot before this update"
check "update goes on without a snapshot" called "^sudo -A pacman -Syu --noconfirm$"

[ "$failures" = 0 ] && echo "ALL PASS"
exit "$failures"
