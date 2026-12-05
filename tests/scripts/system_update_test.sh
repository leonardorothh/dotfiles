#!/bin/sh
# Run: sh tests/scripts/system_update_test.sh
# Ctrl+C during yay (SIGINT to the whole foreground group) must not skip
# Flatpak or the final prompt. Stand-in tools: nothing is installed.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/system-update.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
printf '#!/bin/sh\nkill -INT 0\nsleep 1\n' > "$dir/yay"
printf '#!/bin/sh\necho "flatpak $*"\n' > "$dir/flatpak"
chmod +x "$dir/yay" "$dir/flatpak"
out=$(echo | PATH="$dir:$PATH" setsid -w "$script" --run 2>&1)
failures=0
for want in "flatpak update" "Press Enter to close."; do
    case $out in
        *"$want"*) echo "PASS $want" ;;
        *) echo "FAIL $want"; failures=1 ;;
    esac
done
[ "$failures" = 0 ] && echo "ALL PASS"
exit "$failures"
