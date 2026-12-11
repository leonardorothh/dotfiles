#!/bin/bash
# Run: bash tests/scripts/extras_test.sh
# reminder.sh, webapp.sh, restore-defaults.sh, hook.sh, transcode.sh and
# capture-extract.sh against a throwaway HOME, with the desktop stubbed.
scripts="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts"
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
failures=0
check() { local name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
not() { ! "$@"; }

mkdir -p "$tmp/bin" "$tmp/home" "$tmp/run"
export HOME=$tmp/home XDG_CONFIG_HOME=$tmp/home/.config XDG_DATA_HOME=$tmp/home/.local/share
export XDG_STATE_HOME=$tmp/home/.local/state XDG_RUNTIME_DIR=$tmp/run XDG_CACHE_HOME=$tmp/home/.cache LANG=C LC_ALL=C.UTF-8
export LOG=$tmp/log PATH=$tmp/bin:$PATH
stub() { printf '#!/bin/sh\n%s\n' "$2" >"$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
stub notify-send 'echo "notify $*" >>"$LOG"'
stub systemd-run 'echo "systemd-run $*" >>"$LOG"'
stub systemctl 'echo "systemctl $*" >>"$LOG"'

# ---- reminders ----
r=$scripts/reminder.sh
bash "$r" 5 "Check the oven" >/dev/null
check "reminder: timer asked for" grep -q -- '--on-active=5m' "$LOG"
check "reminder: listed with its message" test "$(bash "$r" list | jq -r '.[0].message')" = "Check the oven"
bash "$r" 1 >/dev/null
check "reminder: soonest first" test "$(bash "$r" list | jq -r '.[0].message')" = "1 minutes are up"
bash "$r" 0 >/dev/null 2>&1
check "reminder: zero is refused" test $? -eq 2
bash "$r" "5; rm" >/dev/null 2>&1
check "reminder: only digits" test $? -eq 2
bash "$r" clear
check "reminder: cleared" test "$(bash "$r" list)" = "[]"
check "reminder: timers stopped" grep -q 'systemctl --user stop atol-reminder-.*timer' "$LOG"

# ---- web apps ----
w=$scripts/webapp.sh
stub curl 'exit 22'
bash "$w" add "My Chat" 'example.com/a?x=1&y=%20' >/dev/null
entry=$XDG_DATA_HOME/applications/atol-webapp-my-chat.desktop
check "webapp: entry written" test -f "$entry"
check "webapp: https added" grep -q '^X-Atol-URL=https://example.com/a?x=1&y=%20$' "$entry"
check "webapp: percent doubled in Exec" grep -q '^Exec=.*webapp.sh" open "https://example.com/a?x=1&y=%%20"$' "$entry"
check "webapp: listed" test "$(bash "$w" list | jq -r '.[0].name')" = "My Chat"
bash "$w" add "x/y" example.com >/dev/null 2>&1
check "webapp: no slash in a name" test $? -eq 2
bash "$w" add evil 'javascript:alert(1)' >/dev/null 2>&1
check "webapp: http only" test $? -eq 2
bash "$w" remove "My Chat" >/dev/null
check "webapp: removed" not test -e "$entry"
bash "$w" remove "My Chat" >/dev/null 2>&1
check "webapp: removing twice fails" test $? -eq 1

# ---- restore defaults ----
d=$scripts/restore-defaults.sh
mkdir -p "$XDG_CONFIG_HOME/rice/settings"
bar=$XDG_CONFIG_HOME/rice/settings/bar.json
printf '{"height": 40}\n' >"$bar"
bash "$d" bar
check "restore: emptied" test "$(cat "$bar")" = "{}"
check "restore: copy listed" test "$(bash "$d" list)" = bar
bash "$d" bar
check "restore: nothing left to restore" test $? -eq 3
bash "$d" undo bar
check "restore: undone" grep -q '"height": 40' "$bar"
check "restore: copy used up" test -z "$(bash "$d" list)"
bash "$d" ../../etc >/dev/null 2>&1
check "restore: unknown area refused" test $? -eq 2

# ---- hooks ----
h=$scripts/hook.sh
mkdir -p "$XDG_CONFIG_HOME/rice/hooks/theme-set.d"
echo 'echo "one $1" >>"$LOG"' >"$XDG_CONFIG_HOME/rice/hooks/theme-set"
echo 'exit 1' >"$XDG_CONFIG_HOME/rice/hooks/theme-set.d/10-fails"
echo 'echo "two $1" >>"$LOG"' >"$XDG_CONFIG_HOME/rice/hooks/theme-set.d/20-ok"
echo 'echo sample >>"$LOG"' >"$XDG_CONFIG_HOME/rice/hooks/theme-set.d/x.sample"
bash "$h" theme-set mocha 2>/dev/null
check "hook: exits 0 when one fails" test $? -eq 0
check "hook: the file and the folder run" test "$(grep -cE '^(one|two) mocha$' "$LOG")" = 2
check "hook: samples are skipped" not grep -q '^sample$' "$LOG"
bash "$h" .. >/dev/null 2>&1
check "hook: no path as a name" test $? -eq 2
bash "$h" nothing-here
check "hook: none is fine" test $? -eq 0

# ---- transcode ----
t=$scripts/transcode.sh
stub wl-copy 'cat >>"$LOG"'
magick -size 1600x900 gradient:red-blue "$tmp/shot.png"
out=$(bash "$t" "$tmp/shot.png" jpg low)
check "transcode: jpg written" test -s "$tmp/shot-low.jpg"
check "transcode: resized" test "$(magick identify -format %w "$tmp/shot-low.jpg")" = 1080
bash "$t" "$tmp/shot.png" jpg low >/dev/null
check "transcode: never over a file" test -s "$tmp/shot-low-2.jpg"
ffmpeg -loglevel error -f lavfi -i testsrc=size=320x240:rate=10 -t 1 -pix_fmt yuv420p "$tmp/clip.mp4"
bash "$t" "$tmp/clip.mp4" gif 720p >/dev/null
check "transcode: gif written" test -s "$tmp/clip-720p.gif"
check "transcode: small video not blown up" test "$(magick identify -format '%h\n' "$tmp/clip-720p.gif" | head -1)" = 240
mkdir -p "$XDG_CONFIG_HOME/rice/settings"
printf '{"screenshotDir": "%s"}\n' "$tmp" >"$XDG_CONFIG_HOME/rice/settings/capture.json"
bash "$t" --latest picture jpg high >/dev/null
check "transcode: latest picture found" test $? -eq 0
bash "$t" "$tmp/missing.png" jpg >/dev/null 2>&1
check "transcode: missing file" test $? -eq 4

# ---- reading the screen ----
c=$scripts/capture-extract.sh
stub hyprpicker 'exit 0'
stub slurp 'echo "0,0 10x10"'
stub grim 'cat "$PICTURE"'
stub wl-copy 'cat >"$LOG.clip"'
if command -v qrencode >/dev/null 2>&1; then
    qrencode -o "$tmp/qr.png" -s 8 "https://example.com/atol"
    PICTURE=$tmp/qr.png bash "$c" qr
    check "qr: decoded to the clipboard" test "$(cat "$LOG.clip")" = "https://example.com/atol"
    check "qr: content not in a notification" not grep -q 'notify.*example.com/atol' "$LOG"
fi
magick -size 700x120 xc:white -fill black -font /usr/share/fonts/inter/InterVariable.ttf -pointsize 56 -gravity center -annotate 0 "Atol reads this" "$tmp/text.png" 2>/dev/null ||
    magick -size 700x120 xc:white -fill black -pointsize 56 -gravity center -annotate 0 "Atol reads this" "$tmp/text.png"
PICTURE=$tmp/text.png bash "$c" text
check "ocr: text copied" grep -qi 'atol reads this' "$LOG.clip"
magick -size 100x100 xc:white "$tmp/blank.png"
PICTURE=$tmp/blank.png bash "$c" text
check "ocr: nothing found" test $? -eq 1
bash "$c" nope >/dev/null 2>&1
check "extract: usage" test $? -eq 2

exit $failures
