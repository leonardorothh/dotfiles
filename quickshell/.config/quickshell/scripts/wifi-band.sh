#!/bin/sh
# Locks a Wi-Fi profile to a band and reconnects, restoring the old setting
# unless the connection comes back working. Run as a transient user service
# (services/WifiBand.qml), so it finishes even if the shell is gone.
# Usage: wifi-band.sh <uuid> <ifname> <auto|bg|a|6GHz>
# Exit: 0 ok, 2 invalid or not the profile on <ifname>, 3 reverted,
# 5 reverted but not reconnected, 6 busy, 7 the old setting could not be put
# back.
# Test hook: BAND_TRIES.
. "${0%/*}/i18n.sh"

export LC_ALL=C.UTF-8
[ $# -eq 3 ] || exit 2
uuid=$1
ifname=$2
case $3 in
auto) band= ;;
bg | a | 6GHz) band=$3 ;;
*) exit 2 ;;
esac
tries=${BAND_TRIES:-10}

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/atol-wifi-band.lock"
flock -n 9 || exit 6

active() { nmcli -g GENERAL.CON-UUID device show "$ifname"; }
[ "$(active)" = "$uuid" ] || exit 2
old=$(nmcli -g 802-11-wireless.band connection show uuid "$uuid") || exit 3
[ "$old" != "$band" ] || exit 0

# retry <command...>: until it succeeds, once per second.
retry() {
    n=0
    while :; do
        "$@" && return 0
        n=$((n + 1))
        [ $n -lt "$tries" ] || return 1
        sleep 1
    done
}
# Three attempts only: a router that ignores ping must not delay the change.
quick() {
    all=$tries
    [ "$tries" -le 3 ] || tries=3
    retry "$@"
    result=$?
    tries=$all
    return $result
}
router() { ip -4 route show default dev "$ifname" | awk '$1 == "default" && $2 == "via" { print $3; exit }'; }
router_answers() {
    gateway=$(router)
    [ -n "$gateway" ] && ping -n -c 1 -W 1 -I "$ifname" "$gateway" >/dev/null 2>&1
}
# The router is in the neighbour table with a hardware address.
router_seen() {
    gateway=$(router)
    [ -n "$gateway" ] && ip neigh show "$gateway" dev "$ifname" | grep -v FAILED | grep -q lladdr
}
ours() { [ "$(active)" = "$uuid" ]; }
has_address() { [ -n "$(ip -o addr show dev "$ifname" scope global)" ]; }
on_band() {
    [ -n "$band" ] || return 0
    mhz=$(nmcli -t -f IN-USE,FREQ device wifi list ifname "$ifname" --rescan no | sed -n 's/^\*:\([0-9]*\).*/\1/p' | head -n1)
    [ -n "$mhz" ] || return 1
    if [ "$mhz" -lt 2500 ]; then
        [ "$band" = bg ]
    elif [ "$mhz" -lt 5925 ]; then
        [ "$band" = a ]
    else
        [ "$band" = 6GHz ]
    fi
}
set_band() { nmcli connection modify uuid "$uuid" 802-11-wireless.band "$1"; }
reconnect() { nmcli --wait "${1:-45}" connection up uuid "$uuid" ifname "$ifname" >/dev/null; }
# Three short attempts and then whatever NetworkManager can bring up: this
# stays within the time systemd gives a stopping service.
recover() {
    for attempt in 1 2 3; do
        reconnect 20 && return 0
        [ $attempt = 3 ] || sleep 2
    done
    nmcli --wait 10 device connect "$ifname" >/dev/null
}
notify() { notify-send -a Network -u critical "$(_t "Wi-Fi band")" "$1" 9>&- 2>/dev/null; }

# What the router shows now is what it must show afterwards: an answer to
# ping, or at least its hardware address when it ignores ping.
check=
if quick router_answers; then
    check=router_answers
elif router_seen; then
    check=router_seen
fi

pending=
revert() {
    # A second signal must not leave the new band behind.
    trap '' HUP INT TERM
    [ -n "$pending" ] || return 0
    pending=
    if ! retry set_band "$old"; then
        notify "$(_t "The band lock could not be removed. Set it back to Automatic.")"
        recover
        exit 7
    fi
    # Another network chosen meanwhile: leave the adapter to it.
    other=$(active)
    if [ -n "$other" ] && [ "$other" != "$uuid" ]; then
        notify "$(_t "The band change was undone.")"
        exit 3
    fi
    if recover; then
        notify "$(_t "That band did not work: the previous setting is back.")"
        exit 3
    fi
    notify "$(_t "The band change failed and the network did not reconnect.")"
    exit 5
}
trap revert EXIT
trap 'exit 3' HUP INT TERM

pending=1
set_band "$band" || exit 3
reconnect || exit 3
retry has_address || exit 3
retry on_band || exit 3
if [ -n "$check" ]; then
    # A ping also fills the neighbour table again.
    [ $check = router_answers ] || router_answers
    retry $check || exit 3
fi
retry ours || exit 3
pending=
exit 0
