#!/bin/sh
# Run: sh tests/scripts/captive_portal_test.sh
# scripts/captive-portal.sh with a PATH of stand-in tools: no browser, no
# window and no network are touched.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/captive-portal.sh"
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

# $1: browser desktop id, $2: its command, $3: class of the window it opens
setup() {
    rm -rf "$dir"/*
    bin=$dir/bin
    mkdir -p "$bin" "$dir/data/applications" "$dir/run"
    : >"$dir/calls"
    for tool in sh cat rm sleep jq flock sed grep head date setsid mktemp mv id; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    printf '[Desktop Entry]\nExec=%s %%U\n' "$2" >"$dir/data/applications/$1"
    # One window of the same browser is already open.
    echo "0xold $3" >"$dir/windows"
    echo "$3" >"$dir/class"
    # Connectivity answers, one per line; the last one repeats.
    printf 'portal\nportal\nfull\n' >"$dir/answers"
    stub xdg-settings "echo $1"
    stub "$2" "echo \"0xnew \$(cat '$dir/class')\" >>'$dir/windows'"
    stub xdg-open 'exit 0'
    stub notify-send 'exit 0'
    stub nmcli "head -n1 '$dir/answers'; if [ \$(grep -c . '$dir/answers') -gt 1 ]; then sed -i 1d '$dir/answers'; fi"
    stub hyprctl "
case \$1 in
clients)
    [ -e '$dir/broken' ] && { rm '$dir/broken'; exit 1; }
    jq -Rn '[inputs | split(\" \") | {address: .[0], class: .[1]}]' <'$dir/windows' ;;
dispatch)
    case \$2 in *window.close*0xnew*) sed -i '/^0xnew /d' '$dir/windows' ;; esac ;;
esac"
}
run() {
    env -i PATH="$bin" HOME="$dir" XDG_DATA_HOME="$dir/data" XDG_DATA_DIRS="$dir/none" \
        XDG_RUNTIME_DIR="$dir/run" PORTAL_INTERVAL=0.1 PORTAL_TIMEOUT="${PORTAL_TIMEOUT:-20}" \
        timeout_unused=1 "$(command -v timeout)" 15 sh "$script" >"$dir/out" 2>&1
}

url=http://ping.archlinux.org/nm-check.txt

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
run; status=$?
check "chromium exit" [ $status -eq 0 ]
check "app mode" called "brave-x --app=$url"
check "floats" called 'window.float({ action = "enable", window = "address:0xnew" })'
check "size" called 'window.resize({ x = 900, y = 700, window = "address:0xnew" })'
check "centers" called 'window.center({ window = "address:0xnew" })'
check "closes own" called 'window.close({ window = "address:0xnew" })'
check "keeps others" not_called 'address:0xold'
check "notifies" called "notify-send"

setup firefox.desktop firefox firefox
run
check "firefox new window" called "firefox --new-window $url"
check "firefox closes own" called 'window.close({ window = "address:0xnew" })'
check "firefox keeps others" not_called 'address:0xold'

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
printf 'portal\n' >"$dir/answers"
# The user closes the window while the portal is still there.
(sleep 1; sed -i '/^0xnew /d' "$dir/windows") &
run; status=$?
wait
check "closed by hand ends" [ $status -eq 0 ]
check "closed by hand no notice" not_called notify-send

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
printf 'portal\nportal\nportal\nportal\nfull\n' >"$dir/answers"
stub nmcli "[ -e '$dir/once' ] || { : >'$dir/once'; : >'$dir/broken'; }; head -n1 '$dir/answers'; if [ \$(grep -c . '$dir/answers') -gt 1 ]; then sed -i 1d '$dir/answers'; fi"
run
check "hyprctl hiccup keeps watching" called 'window.close({ window = "address:0xnew" })'

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
printf 'portal\n' >"$dir/answers"
run &
first=$!
sleep 1.5
env -i PATH="$bin" HOME="$dir" XDG_DATA_HOME="$dir/data" XDG_RUNTIME_DIR="$dir/run" sh "$script" >/dev/null 2>&1
check "second click focuses" called 'hl.dsp.focus({ window = "address:0xnew" })'
check "second click opens nothing" [ "$(grep -c -- '--app=' "$dir/calls")" -eq 1 ]
printf 'full\n' >"$dir/answers"
wait $first

setup weird.desktop weird weird
run; status=$?
check "unknown browser exit" [ $status -eq 0 ]
check "unknown browser opens" called "xdg-open $url"
check "unknown browser closes nothing" not_called "window.close"

setup weird.desktop weird weird
printf 'portal\n' >"$dir/answers"
PORTAL_TIMEOUT=1 run; status=$?
check "gives up" [ $status -eq 0 ]

# A Tailscale exit node would send the sign-in page into the blocked tunnel.
tailnet() {
    stub tailscale "cat '$dir/tailscale.json'"
    echo "$1" >"$dir/tailscale.json"
    stub curl "[ ! -e '$dir/denied' ]"
}
setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
tailnet '{"ExitNodeStatus":{"ID":"n1"}}'
run
check "exit node paused" called "set-use-exit-node-enabled?enabled=false"
check "exit node restored" called "set-use-exit-node-enabled?enabled=true"

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
tailnet '{"ExitNodeStatus":null}'
run
check "no exit node, nothing paused" not_called "set-use-exit-node-enabled"

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
tailnet '{"ExitNodeStatus":{"ID":"n1"}}'
: >"$dir/denied"
run; status=$?
check "denied still signs in" [ $status -eq 0 ]
check "denied says how to allow it" called "tailscale set --operator="
check "denied restores nothing" not_called "enabled=true"
check "denied still opens" called "brave-x --app=$url"

setup brave-x.desktop brave-x brave-ping.archlinux.org__nm-check.txt-Default
tailnet '{"ExitNodeStatus":{"ID":"n1"}}'
printf 'portal\n' >"$dir/answers"
env -i PATH="$bin" HOME="$dir" XDG_DATA_HOME="$dir/data" XDG_RUNTIME_DIR="$dir/run" PORTAL_INTERVAL=0.1 sh "$script" >/dev/null 2>&1 &
watch=$!
sleep 1.5
kill -TERM $watch
wait $watch
check "interrupted restores the exit node" called "set-use-exit-node-enabled?enabled=true"

exit $failures
