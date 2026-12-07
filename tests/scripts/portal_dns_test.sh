#!/bin/sh
# Run: sh tests/scripts/portal_dns_test.sh
# scripts/portal-dns.sh with a PATH of stand-in tools: no network is touched.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/portal-dns.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
called() { grep -qF -- "$1" "$dir/calls"; }
not_called() { ! called "$1"; }

stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$dir" "$2" >"$bin/$1"
    chmod +x "$bin/$1"
}

# $1: connectivity answers, $2: active connection answers; one per line, the
# last one repeats.
setup() {
    rm -rf "$dir"/*
    bin=$dir/bin
    mkdir -p "$bin" "$dir/run"
    : >"$dir/calls"
    for tool in sh cat sleep jq flock sed grep head date; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    printf "$1" >"$dir/answers"
    printf "$2" >"$dir/paths"
    stub notify-send 'exit 0'
    stub nmcli "
next() { head -n1 \"\$1\"; if [ \$(grep -c '' \"\$1\") -gt 1 ]; then sed -i 1d \"\$1\"; fi; }
case \$* in
*connectivity*) next '$dir/answers' ;;
*CON-PATH*) next '$dir/paths' ;;
esac"
}
run() {
    PATH=$bin XDG_RUNTIME_DIR=$dir/run XDG_CONFIG_HOME=$dir LANG=C \
        PORTAL_INTERVAL=0.1 PORTAL_TIMEOUT=${1:-5} sh "$script" wlan0
}
modify='nmcli device modify wlan0 +ipv4.dns-search ~.'
reapply='nmcli device reapply wlan0'

setup 'limited\nportal\nfull\n' '/ac/1\n'
run
check "adds the network DNS while signing in" called "$modify"
check "restores once the internet works" called "$reapply"

setup 'full\n' '/ac/1\n'
run
check "does nothing with full connectivity" not_called "$modify"

setup 'unknown\n' '/ac/1\n'
run
check "does nothing without a connectivity answer" not_called "$modify"

setup 'portal\n' '/ac/1\n/ac/2\n'
run
check "leaves a new connection alone" not_called "$reapply"

setup 'limited\n' '/ac/1\n'
run 1
check "restores after the timeout" called "$reapply"

exit $failures
