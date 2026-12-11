#!/bin/sh
# Run: sh tests/scripts/global_dns_test.sh
# scripts/global-dns.sh against a fake root directory and stand-in
# systemctl, resolvectl, getent and ip: the system is not touched.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/global-dns.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
called() { grep -qF -- "$1" "$dir/calls"; }
not_called() { ! called "$1"; }
line_of() { grep -nF -- "$1" "$dir/calls" | head -n1 | cut -d: -f1; }
before() { [ "$(line_of "$1")" -lt "$(line_of "$2")" ]; }
has() { grep -qF -- "$1" "$2" 2>/dev/null; }
linked() { [ "$(readlink "$resolv")" = /run/systemd/resolve/stub-resolv.conf ]; }
original() { [ ! -L "$resolv" ] && has "nameserver 10.0.0.53" "$resolv"; }

stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$dir" "$2" >"$bin/$1"
    chmod +x "$bin/$1"
}
setup() {
    rm -rf "$dir"/*
    bin=$dir/bin
    root=$dir/root
    resolv=$root/etc/resolv.conf
    dropin=$root/etc/systemd/resolved.conf.d/50-atol-dns.conf
    state=$root/var/lib/atol-dns
    mkdir -p "$bin" "$root/etc"
    : >"$dir/calls"
    echo "nameserver 10.0.0.53" >"$resolv"
    for tool in sh cat rm cp mv ln mkdir grep sed sleep readlink chmod mktemp dirname timeout flock kill; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    echo yes >"$dir/online"
    # resolvectl answers: "ok" or "fail"; one per call, the last repeats.
    echo ok >"$dir/answers"
    stub ip "[ \$(cat '$dir/online') = yes ] && echo 'default via 10.0.0.1 dev wlan0'; exit 0"
    units=$dir/units
    mkdir -p "$units"
    : >"$units/active.tailscaled.service"
    stub systemctl "$(printf 'units=%s\n' "$units"; cat <<'STUB'
verb=$1; shift
[ "$1" = --quiet ] && shift
# A signal sent to the script from inside one of its steps.
if [ -s "$units/kill" ] && [ "$verb $1" = "$(sed -n 1p "$units/kill")" ]; then
    n=$(sed -n 2p "$units/kill")
    if [ "$n" -gt 1 ]; then printf '%s\n%s\n' "$verb $1" $((n - 1)) >"$units/kill"; else rm "$units/kill"; fi
    kill -TERM $PPID
fi
for u in "$@"; do
    case $verb in
    is-active) [ -e "$units/active.$u" ]; exit ;;
    is-enabled) if [ -e "$units/enabled.$u" ]; then echo enabled; exit 0; fi; echo disabled; exit 1 ;;
    start | restart | reload-or-restart) : >"$units/active.$u" ;;
    stop) rm -f "$units/active.$u" ;;
    enable) : >"$units/enabled.$u" ;;
    disable) rm -f "$units/enabled.$u" ;;
    esac
done
exit 0
STUB
)"
    stub nmcli 'exit 0'
    stub resolvectl "a=\$(sed -n 1p '$dir/answers'); [ \$(grep -c . '$dir/answers') -gt 1 ] && sed -i 1d '$dir/answers'; [ \"\$a\" = ok ]"
    stub getent 'exit 0'
}
run() { env -i PATH="$bin" DNS_ROOT="$root" DNS_TRIES=1 "$(command -v sh)" "$script" "$@" >"$dir/out" 2>&1; }

setup
run status
check "status before" has "setup=no" "$dir/out"

run set cloudflare-dns.com 1.1.1.1 1.0.0.1; rc=$?
check "set exit" [ $rc -eq 0 ]
check "servers" has "DNS=1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com" "$dropin"
check "opportunistic" has "DNSOverTLS=opportunistic" "$dropin"
check "all domains" has "Domains=~." "$dropin"
check "linked" linked
check "saved original" has "10.0.0.53" "$state/resolv.conf"
check "tailscale stopped first" before "systemctl stop tailscaled.service" "systemctl restart systemd-resolved.service"
check "resolved enabled" called "systemctl enable systemd-resolved.service"
check "network restarted" called "systemctl restart NetworkManager.service"
check "tailscale back" before "systemctl restart NetworkManager.service" "systemctl start tailscaled.service"
run status
check "status after" has "setup=yes" "$dir/out"
check "status servers" has "dns=1.1.1.1#cloudflare-dns.com" "$dir/out"

: >"$dir/calls"
run set - 9.9.9.9; rc=$?
check "change exit" [ $rc -eq 0 ]
check "no tls name" has "DNS=9.9.9.9" "$dropin"
check "change reloads" called "systemctl reload-or-restart systemd-resolved.service"
check "change keeps network" not_called "NetworkManager"

printf 'fail\nok\n' >"$dir/answers"
run set dns.google 8.8.8.8; rc=$?
check "failed change exit" [ $rc -eq 3 ]
check "failed change reverted" has "DNS=9.9.9.9" "$dropin"

run auto; rc=$?
check "auto exit" [ $rc -eq 0 ]
check "auto removes drop-in" [ ! -e "$dropin" ]
check "auto keeps resolved" linked

: >"$dir/calls"
run restore; rc=$?
check "restore exit" [ $rc -eq 0 ]
check "restore file" original
check "restore disables" called "systemctl disable systemd-resolved.service"
# The sockets would start resolved again at the next lookup.
check "restore stops with its sockets" called "systemctl stop systemd-resolved-varlink.socket systemd-resolved-monitor.socket systemd-resolved.service"
check "restore forgets" [ ! -e "$state" ]

setup
printf 'fail\n' >"$dir/answers"
run set dns.google 8.8.8.8; rc=$?
check "failed setup exit" [ $rc -eq 3 ]
check "failed setup original file" original
check "failed setup no drop-in" [ ! -e "$dropin" ]
check "failed setup no state" [ ! -e "$state" ]

setup
printf 'fail\n' >"$dir/answers"
stub getent 'exit 2'
run set dns.google 8.8.8.8; rc=$?
check "still broken exit" [ $rc -eq 5 ]

setup
printf '# resolv.conf(5) file generated by tailscale\nnameserver 100.100.100.100\n' >"$resolv"
run set dns.google 8.8.8.8
run restore; rc=$?
check "tailscale file restore exit" [ $rc -eq 0 ]
check "tailscale file not copied back" [ ! -e "$resolv" ]

setup
run set dns.google 8.8.8.8
stub getent 'exit 2'
run restore; rc=$?
check "failed restore exit" [ $rc -eq 5 ]
check "failed restore keeps preset" has "DNS=8.8.8.8" "$dropin"
check "failed restore keeps link" linked
check "failed restore keeps original" has "10.0.0.53" "$state/resolv.conf"

setup
: >"$units/active.systemd-resolved-monitor.socket"
run set dns.google 8.8.8.8
: >"$dir/calls"
run restore
check "socket active before is kept" called "systemctl stop systemd-resolved-varlink.socket systemd-resolved.service"

setup
echo no >"$dir/online"
run set dns.google 8.8.8.8; rc=$?
check "offline exit" [ $rc -eq 4 ]
check "offline untouched" original

setup
for bad in "dns.google 8.8.8" "dns.google 999.1.1.1" "bad;name 8.8.8.8" "dns.google 8.8.8.8;reboot" "- :::zz" "dns.google"; do
    run set $bad; rc=$?
    check "invalid $bad" [ $rc -eq 2 ]
done
run set - 2606:4700:4700::1111; rc=$?
check "ipv6 accepted" [ $rc -eq 0 ]

setup
run auto; rc=$?
check "auto without setup" [ $rc -eq 0 ]
check "auto without setup untouched" original

active() { [ -e "$units/active.$1" ]; }

# A setup made under the old name: read as it is, moved over on the next run.
setup
run set dns.google 8.8.8.8
mv "$dropin" "${dropin%/*}/50-rice-dns.conf"
mv "$state" "${state%/*}/rice-dns"
run status
check "old name: status finds the setup" has "setup=yes" "$dir/out"
check "old name: status finds the servers" has "dns=8.8.8.8#dns.google" "$dir/out"
run set - 9.9.9.9; rc=$?
check "old name: change exit" [ $rc -eq 0 ]
check "old name: drop-in moved" [ ! -e "${dropin%/*}/50-rice-dns.conf" ]
check "old name: state moved" [ ! -e "${state%/*}/rice-dns" ]
check "old name: original kept" has "10.0.0.53" "$state/resolv.conf"
run restore; rc=$?
check "old name: restore exit" [ $rc -eq 0 ]
check "old name: restored" original

# Interrupted while switching: everything back, tailscaled running again.
setup
printf 'restart NetworkManager.service\n1\n' >"$units/kill"
run set dns.google 8.8.8.8; rc=$?
check "interrupted exit" [ $rc -eq 3 ]
check "interrupted original" original
check "interrupted tailscale running" active tailscaled.service
check "interrupted no state" [ ! -e "$state" ]

# A second signal while reverting does not cut the revert short.
setup
printf 'restart NetworkManager.service\n2\n' >"$units/kill"
run set dns.google 8.8.8.8
check "twice interrupted original" original
check "twice interrupted tailscale running" active tailscaled.service
check "twice interrupted no state" [ ! -e "$state" ]

# Interrupted while saving the original: no half state is left behind.
setup
printf 'is-active systemd-resolved.service\n1\n' >"$units/kill"
run set dns.google 8.8.8.8
check "interrupted save no state" [ ! -e "$state" ]
check "interrupted save original" original

# State present but the system not switched (power loss): switch it fully.
setup
run set dns.google 8.8.8.8
rm "$resolv" "$units/enabled.systemd-resolved.service"
echo "nameserver 10.0.0.53" >"$resolv"
: >"$dir/calls"
run set - 9.9.9.9; rc=$?
check "half switched exit" [ $rc -eq 0 ]
check "half switched enables" called "systemctl enable systemd-resolved.service"
check "half switched restarts network" called "systemctl restart NetworkManager.service"
check "half switched linked" linked

setup
mkdir -p "$root/run"
exec 8>"$root/run/atol-dns.lock"
flock -n 8
run set dns.google 8.8.8.8; rc=$?
check "locked exit" [ $rc -eq 6 ]
check "locked untouched" original
run status
check "status ignores the lock" has "setup=no" "$dir/out"
exec 8>&-

setup
rm "$bin/ln"
stub ln 'exit 1'
run set dns.google 8.8.8.8; rc=$?
check "failed link is a failure" [ $rc -eq 3 ]

# Automatic must stay reachable behind a sign-in portal.
setup
run set dns.google 8.8.8.8
echo fail >"$dir/answers"
stub nmcli 'echo 10.0.0.1'
run auto; rc=$?
check "portal auto exit" [ $rc -eq 0 ]
check "portal auto applied" [ ! -e "$dropin" ]
setup
run set dns.google 8.8.8.8
echo fail >"$dir/answers"
run auto; rc=$?
check "auto without network dns exit" [ $rc -eq 3 ]
check "auto without network dns reverted" has "DNS=8.8.8.8" "$dropin"

setup
run set dns.google 8.8.8.8
: >"$dir/calls"
run restore
check "restore reads resolv.conf" called "getent -s dns ahosts"

setup
nl='
'
for bad in "8.8.8.8${nl}DNSSEC=yes" ":" "1:2" "abcd:" ":abcd" "1::2::3" "12345::1" "1:2:3:4:5:6:7:8:9" "010.1.1.1"; do
    run set - "$bad"; rc=$?
    check "invalid address $bad" [ $rc -eq 2 ]
done
check "invalid untouched" original
for good in "::1" "fe80::" "2001:db8:0:0:0:0:0:1" "2620:fe::fe:9"; do
    setup
    run set - "$good"; rc=$?
    check "valid address $good" [ $rc -eq 0 ]
done

exit $failures
