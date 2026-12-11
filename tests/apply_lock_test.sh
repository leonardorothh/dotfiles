#!/usr/bin/env bash
# The apply-*.sh scripts rewrite the same GTK and Qt files, so each one must
# wait for the shared lock before touching them.
# Run: bash tests/apply_lock_test.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
scripts=$root/quickshell/.config/quickshell/scripts
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if "${@:2}"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

mkdir -p "$tmp/bin" "$tmp/run" "$tmp/cfg/gtk-3.0"
printf '#!/bin/sh\n[ "$1" = get ] && echo old\nexit 0\n' >"$tmp/bin/gsettings"
printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/hyprctl"
chmod +x "$tmp/bin"/*
export PATH="$tmp/bin:$PATH" XDG_CONFIG_HOME="$tmp/cfg" XDG_RUNTIME_DIR="$tmp/run"
# Without a display apply-cursor.sh leaves the live XWayland cursor alone.
unset DISPLAY
ini=$tmp/cfg/gtk-3.0/settings.ini

# waits <expected line> <script> <args...>
waits() {
    local line=$1 script=$2 pid
    shift 2
    printf '[Settings]\ngtk-font-name=old\ngtk-theme-name=old\ngtk-cursor-theme-name=old\n' >"$ini"
    exec 8>"$XDG_RUNTIME_DIR/atol-appconf.lock"
    flock 8
    bash "$scripts/$script" "$@" 8>&- &
    pid=$!
    timeout 0.7 tail -f /dev/null
    check "$script waits for the lock" test "$(grep -cxF -- "$line" "$ini")" -eq 0
    exec 8>&-
    wait "$pid"
    check "$script writes after release" grep -qxF -- "$line" "$ini"
}

waits "gtk-font-name=SF Pro Text 10" apply-fonts.sh "SF Pro Text" 13
waits "gtk-cursor-theme-name=Bibata" apply-cursor.sh Bibata 24
waits "gtk-theme-name=adw" apply-mode.sh dark adw Papirus

exit $fail
