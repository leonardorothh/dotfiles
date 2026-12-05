#!/bin/sh
# Run: sh tests/scripts/wifi_restart_test.sh
# scripts/wifi-restart.sh with a PATH of stand-in tools: no radio is touched.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/wifi-restart.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
called() { grep -qF -- "$1" "$dir/calls"; }
not_called() { ! called "$1"; }
line_of() { grep -nF -- "$1" "$dir/calls" | head -n1 | cut -d: -f1; }
before() { [ "$(line_of "$1")" -lt "$(line_of "$2")" ]; }

stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\ndir=%s\n%s\n' "$1" "$dir" "$dir" "$2" >"$bin/$1"
    chmod +x "$bin/$1"
}
setup() {
    rm -rf "$dir"/*
    bin=$dir/bin
    mkdir -p "$bin"
    : >"$dir/calls"
    for tool in sh cat grep sleep rm kill; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    echo unblocked >"$dir/hard"
    stub rfkill 'case "$*" in *HARD*) cat $dir/hard ;; esac'
    stub nmcli 'case "$*" in
"radio wifi off") [ -e $dir/kill ] && { rm $dir/kill; kill -TERM $PPID; } ;;
"radio wifi on") [ ! -e $dir/dead ] ;;
esac'
}
run() { env -i PATH="$bin" "$(command -v sh)" "$script" >"$dir/out" 2>&1; }

setup
run; rc=$?
check "exit" [ $rc -eq 0 ]
check "unblocks" called "rfkill unblock wifi"
check "networking on" called "nmcli networking on"
check "off then on" before "nmcli radio wifi off" "nmcli radio wifi on"
check "rescans" called "nmcli device wifi rescan"

setup
printf 'unblocked\nblocked\n' >"$dir/hard"
run; rc=$?
check "hardware block exit" [ $rc -eq 3 ]
check "hardware block leaves the radio" not_called "radio wifi off"

setup
: >"$dir/kill"
run
check "interrupted turns the radio back on" called "nmcli radio wifi on"

setup
: >"$dir/dead"
run; rc=$?
check "radio will not come on" [ $rc -eq 1 ]

exit $failures
