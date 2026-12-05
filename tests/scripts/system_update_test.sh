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
# A missing terminal is reported, not ignored.
printf '#!/bin/sh\necho "$*" >> "%s/notified"\n' "$dir" > "$dir/notify-send"
printf '#!/bin/sh\n' > "$dir/qs"
chmod +x "$dir/notify-send" "$dir/qs"
PATH="$dir:$PATH" RICE_TERMINAL=rice-no-such-terminal "$script" >/dev/null 2>&1
code=$?
if [ "$code" != 0 ] && grep -q "rice-no-such-terminal is not installed" "$dir/notified" 2>/dev/null; then
    echo "PASS missing terminal"
else
    echo "FAIL missing terminal (exit $code)"
    failures=1
fi
[ "$failures" = 0 ] && echo "ALL PASS"
exit "$failures"
