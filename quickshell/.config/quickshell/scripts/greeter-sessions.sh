#!/bin/sh
# One line per Wayland session: id, Name, Exec, DesktopNames (tab separated).
# Usage: greeter-sessions.sh [dir...]
[ $# -gt 0 ] || set -- /usr/share/wayland-sessions /usr/local/share/wayland-sessions
for dir in "$@"; do
    for file in "$dir"/*.desktop; do
        [ -f "$file" ] || continue
        awk -v id="$(basename "$file" .desktop)" '
            /^\[/ { main = ($0 == "[Desktop Entry]"); next }
            !main { next }
            {
                eq = index($0, "=")
                if (eq == 0) next
                key = substr($0, 1, eq - 1)
                value = substr($0, eq + 1)
                if (!(key in v)) v[key] = value
            }
            END {
                if (v["Hidden"] == "true" || v["NoDisplay"] == "true" || v["Exec"] == "") exit
                printf "%s\t%s\t%s\t%s\t%s\n", id, v["Name"], v["Exec"], v["DesktopNames"], v["TryExec"]
            }' "$file"
    done
done | while IFS= read -r line; do
    try=${line##*	}
    [ -z "$try" ] || command -v "$try" >/dev/null 2>&1 || continue
    printf '%s\n' "${line%	*}"
done
