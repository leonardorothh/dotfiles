#!/bin/sh
# Usage: portal-dns.sh <wifi interface>
# An open network that wants a sign-in often blocks outside DNS servers, so a
# fixed global DNS (Settings > Network > DNS) cannot resolve anything and the
# portal is never detected. Until NetworkManager reports full connectivity,
# this also sends every lookup to the network's own DNS. The change is runtime
# only: the saved profile is not touched.
# Test hooks: PORTAL_INTERVAL, PORTAL_TIMEOUT (seconds).
. "${0%/*}/i18n.sh"

ifname=$1
[ -n "$ifname" ] || exit 2
interval=${PORTAL_INTERVAL:-2}
timeout=${PORTAL_TIMEOUT:-600}

# A previous run may still be noticing that its connection is gone.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/rice-portal-dns.lock"
flock -w 5 9 || exit 0

# nmcli translates its answer.
connectivity() { LC_ALL=C nmcli networking connectivity check 2>/dev/null; }
# Changes on every activation, also of the same profile.
active() { nmcli -g GENERAL.CON-PATH device show "$ifname" 2>/dev/null; }

case $(connectivity) in
portal | limited) ;;
*) exit 0 ;;
esac
connection=$(active)
[ -n "$connection" ] || exit 0

# A new activation drops the change by itself.
restore() {
    [ "$(active)" = "$connection" ] && nmcli device reapply "$ifname" >/dev/null 2>&1
}
trap restore EXIT
trap 'exit 0' HUP INT TERM

nmcli device modify "$ifname" +ipv4.dns-search '~.' >/dev/null 2>&1 || exit 1
notify-send -a Network "$(_t "Sign-in network")" "$(_t "Using this network's DNS until the internet works.")" 9>&-

started=$(date +%s)
while [ $(($(date +%s) - started)) -lt "$timeout" ]; do
    sleep "$interval"
    [ "$(active)" = "$connection" ] || exit 0
    # Also makes NetworkManager look again, now that names resolve.
    [ "$(connectivity)" = full ] && exit 0
done
