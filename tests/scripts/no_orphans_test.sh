#!/bin/sh
# Run inside the desktop session: sh tests/scripts/no_orphans_test.sh
# Restarts the shell. Nothing the shell started may outlive `pkill -x qs`.
tree() {
    for c in $(pgrep -P "$1"); do
        echo "$c"
        tree "$c"
    done
}
pkill -x qs
sleep 1
qs -d > /dev/null 2>&1
sleep 5
pid=$(pgrep -nx qs) || { echo "FAIL shell did not start"; exit 1; }
children=$(tree "$pid")
[ -n "$children" ] || { echo "FAIL no child processes to check"; exit 1; }
pkill -x qs
sleep 2
failures=0
for c in $children; do
    if [ -r "/proc/$c/cmdline" ]; then
        cmd=$(tr '\0' ' ' < "/proc/$c/cmdline")
        [ -n "$cmd" ] && { echo "FAIL still running: $c $cmd"; failures=1; }
    fi
done
qs -d > /dev/null 2>&1
[ "$failures" = 0 ] && echo "PASS no process outlives the shell"
exit "$failures"
