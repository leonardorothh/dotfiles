#!/bin/sh
# Run: sh tests/scripts/tailscale_test.sh
# scripts/tailscale.sh with a PATH of stand-in tools: nothing is started, no
# real sudo.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/tailscale.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
printed() { grep -qF -- "$1" "$dir/out"; }
calls() { [ "$(cat "$dir/calls" 2>/dev/null)" = "$1" ]; }

setup() {
    rm -rf "$dir/bin" "$dir/calls" "$dir/out"
    bin=$dir/bin
    mkdir -p "$bin"
    for tool in sh cat dirname; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done
    stub sudo 'exec "$@"'
    stub systemctl 'exit ${SYSTEMCTL_EXIT:-0}'
    stub tailscale '[ "$1" = ip ] && echo 100.1.2.3; exit 0'
    stub kitty 'exit 0'
    stub notify-send 'exit 0'
}
stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$dir" "$2" >"$bin/$1"
    chmod +x "$bin/$1"
}
run() { env -i PATH="$bin" "$@" </dev/null >"$dir/out" 2>&1; }
docs=https://tailscale.com/docs/how-to/quickstart

setup
run "$script" up
check "opens a terminal" calls "kitty --title Tailscale $script --run up"

setup
run "$script" --run up
check "up commands" calls "sudo systemctl enable --now tailscaled
systemctl enable --now tailscaled
sudo tailscale up
tailscale up
tailscale ip -4"
check "commands are shown" printed '$ sudo tailscale up'
check "documentation link" printed "$docs"
check "address shown" printed 100.1.2.3
check "waits before closing" printed "Press Enter to close."

setup
run "$script" --run down
check "down commands" calls "sudo tailscale down
tailscale down
sudo systemctl disable --now tailscaled
systemctl disable --now tailscaled"
check "link when turning off" printed "$docs"

setup
run SYSTEMCTL_EXIT=1 "$script" --run up
check "stops after a failure" calls "sudo systemctl enable --now tailscaled
systemctl enable --now tailscaled"
check "failure is said" printed "did not finish"
check "link after a failure" printed "$docs"

setup
rm "$bin/tailscale"
run "$script" --run up
check "not installed runs nothing" test ! -e "$dir/calls"
check "install command" printed "sudo pacman -S tailscale"
check "link when not installed" printed "$docs"

setup
run RICE_TERMINAL=rice-no-such-terminal "$script" up
check "missing terminal is reported" grep -q "rice-no-such-terminal is not installed" "$dir/calls"

setup
run "$script" sideways
check "unknown action refused" test ! -e "$dir/calls"

[ "$failures" = 0 ] && echo "ALL PASS"
exit "$failures"
