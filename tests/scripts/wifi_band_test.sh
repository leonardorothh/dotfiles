#!/bin/sh
# Run: sh tests/scripts/wifi_band_test.sh
# scripts/wifi-band.sh with a PATH of stand-in tools: the network is not
# touched.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/wifi-band.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
called() { grep -qF -- "$1" "$dir/calls"; }
not_called() { ! called "$1"; }
band_is() { [ "$(cat "$dir/band")" = "$1" ]; }

stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\ndir=%s\n%s\n' "$1" "$dir" "$dir" "$2" >"$bin/$1"
    chmod +x "$bin/$1"
}
setup() {
    rm -rf "$dir"/*
    bin=$dir/bin
    mkdir -p "$bin" "$dir/run"
    : >"$dir/calls"
    for tool in sh cat rm sleep grep sed awk head flock timeout kill; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    : >"$dir/band"
    # The radio lands on 5 GHz when the profile asks for "a", else on 2.4.
    echo uuid-1 >"$dir/active"
    stub nmcli 'case "$*" in
*"-g 802-11-wireless.band"*) cat $dir/band ;;
*"-g GENERAL.CON-UUID"*) cat $dir/active ;;
*"connection modify"*)
    for v in "$@"; do :; done
    # Restoring ("") fails while $dir/sticky exists.
    if [ -z "$v" ] && [ -e $dir/sticky ]; then exit 1; fi
    printf %s "$v" >$dir/band ;;
*"connection up"*)
    if [ -s $dir/kill ]; then
        n=$(cat $dir/kill)
        if [ $n -gt 1 ]; then echo $((n - 1)) >$dir/kill; else rm $dir/kill; fi
        kill -TERM $PPID
    fi
    # Another network takes the adapter right after the activation.
    if [ -e $dir/steal ] && [ "$(cat $dir/band)" = a ]; then echo uuid-2 >$dir/active; fi
    if [ -s $dir/flaky ] && [ -z "$(cat $dir/band)" ]; then rm $dir/flaky; exit 4; fi
    [ "$(cat $dir/band)" != "$(cat $dir/refuse 2>/dev/null || echo none)" ] ;;
*"device wifi list"*)
    if [ -e $dir/stuck ] || [ "$(cat $dir/band)" != a ]; then echo "*:2427 MHz"; else echo " :2427 MHz"; echo "*:5765 MHz"; fi ;;
esac'
    stub ip 'case "$*" in
*route*) echo "default via 10.0.0.1 proto dhcp" ;;
*addr*) [ -e $dir/noaddress ] && [ "$(cat $dir/band)" = a ] || echo "3: wlan0 inet 10.0.0.5/24 scope global" ;;
*neigh*) if [ -e $dir/gone ] && [ "$(cat $dir/band)" = a ]; then echo "10.0.0.1 FAILED"; else echo "10.0.0.1 lladdr aa:bb:cc:dd:ee:ff REACHABLE"; fi ;;
esac'
    stub ping '[ ! -e $dir/mute ] && { [ ! -e $dir/deaf ] || [ "$(cat $dir/band)" != a ]; }'
    stub notify-send 'exit 0'
}
run() { env -i PATH="$bin" XDG_RUNTIME_DIR="$dir/run" BAND_TRIES=2 "$(command -v timeout)" 30 "$(command -v sh)" "$script" "$@" >"$dir/out" 2>&1; }

setup
run uuid-1 wlan0 a; rc=$?
check "lock exit" [ $rc -eq 0 ]
check "lock kept" band_is a
check "activated" called "connection up uuid uuid-1 ifname wlan0"
check "no notice on success" not_called notify-send

: >"$dir/calls"
run uuid-1 wlan0 a; rc=$?
check "same band does nothing" not_called "connection up"
check "same band exit" [ $? -eq 0 ]
run uuid-1 wlan0 auto; rc=$?
check "automatic exit" [ $rc -eq 0 ]
check "automatic clears" band_is ""

for case in refuse stuck noaddress deaf; do
    setup
    if [ $case = refuse ]; then printf a >"$dir/refuse"; else : >"$dir/$case"; fi
    run uuid-1 wlan0 a; rc=$?
    check "$case exit" [ $rc -eq 3 ]
    check "$case reverted" band_is ""
    check "$case reconnected" [ "$(grep -c 'connection up' "$dir/calls")" -eq 2 ]
    check "$case notified" called notify-send
done

setup
: >"$dir/mute"
run uuid-1 wlan0 a; rc=$?
check "router that never answers is not required" [ $rc -eq 0 ]

setup
echo 1 >"$dir/kill"
run uuid-1 wlan0 a; rc=$?
check "interrupted exit" [ $rc -eq 3 ]
check "interrupted reverted" band_is ""
check "interrupted reconnected" [ "$(grep -c 'connection up' "$dir/calls")" -eq 2 ]
check "interrupted notified" called notify-send

setup
echo 2 >"$dir/kill"
run uuid-1 wlan0 a; rc=$?
check "second signal during revert exit" [ $rc -eq 3 ]
check "second signal during revert reverted" band_is ""

setup
stub nmcli 'case "$*" in
*"-g 802-11-wireless.band"*) cat $dir/band ;;
*"-g GENERAL.CON-UUID"*) cat $dir/active ;;
*"connection modify"*) for v in "$@"; do :; done; printf %s "$v" >$dir/band ;;
*"connection up"*) echo >$dir/active; exit 4 ;;
*"device connect"*) exit 4 ;;
esac'
run uuid-1 wlan0 a; rc=$?
check "revert fails too" [ $rc -eq 5 ]
check "revert still restores the setting" band_is ""
check "revert retries the connection" [ "$(grep -c 'connection up' "$dir/calls")" -ge 4 ]
check "last resort" called "device connect wlan0"

# The setting cannot be restored: never reported as back to normal.
setup
: >"$dir/sticky"
: >"$dir/deaf"
run uuid-1 wlan0 a; rc=$?
check "stuck lock exit" [ $rc -eq 7 ]
check "stuck lock is said" called "could not be removed"
check "stuck lock no false notice" not_called "previous setting is back"

setup
printf a >"$dir/refuse"
echo 1 >"$dir/flaky"
run uuid-1 wlan0 a; rc=$?
check "flaky reconnect recovers" [ $rc -eq 3 ]

# The user picks another network during the change.
setup
: >"$dir/steal"
run uuid-1 wlan0 a; rc=$?
check "other network exit" [ $rc -eq 3 ]
check "other network setting restored" band_is ""
check "other network left alone" [ "$(grep -c 'connection up' "$dir/calls")" -eq 1 ]

setup
echo uuid-2 >"$dir/active"
run uuid-1 wlan0 a; rc=$?
check "not the active profile" [ $rc -eq 2 ]
check "not the active profile untouched" not_called modify

# A router that ignores ping must at least stay in the neighbour table.
setup
: >"$dir/mute"
: >"$dir/gone"
run uuid-1 wlan0 a; rc=$?
check "silent router gone exit" [ $rc -eq 3 ]
check "silent router gone reverted" band_is ""

setup
exec 8>"$dir/run/atol-wifi-band.lock"
flock -n 8
run uuid-1 wlan0 a; rc=$?
check "busy" [ $rc -eq 6 ]
exec 8>&-

setup
for bad in "uuid-1 wlan0 5" "uuid-1 wlan0" "- wlan0 a x"; do
    run $bad; rc=$?
    check "invalid $bad" [ $rc -eq 2 ]
done
check "invalid untouched" not_called modify

exit $failures
