#!/bin/sh
# Restart this shell (Settings > System > Restart Quickshell). Run detached:
# it outlives the instance it stops. Only the default config's instances are
# stopped (not other `qs -c` configs or `qs ipc` clients); the new one starts
# after they are really gone, and -n refuses a duplicate if one survives.
pids=$(qs list -j 2>/dev/null | jq -r '.[].pid')
[ -n "$pids" ] && kill -TERM $pids 2>/dev/null
# Wait up to 3 s for a clean exit, then force it.
for _ in $(seq 30); do
    alive=""
    for p in $pids; do kill -0 "$p" 2>/dev/null && alive="$alive $p"; done
    [ -z "$alive" ] && break
    sleep 0.1
done
[ -n "$alive" ] && kill -KILL $alive 2>/dev/null
exec qs -d -n
