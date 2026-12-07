#!/bin/sh
# Run: sh tests/scripts/screenshot_test.sh
# scripts/screenshot.sh with stubbed clipboard, notifier and editor.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/screenshot.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/wl-copy" <<'S'
#!/bin/sh
cat > "$LOG_DIR/clipboard"
echo "$*" > "$LOG_DIR/wl-copy"
S
cat > "$tmp/bin/notify-send" <<'S'
#!/bin/sh
echo "$*" >> "$LOG_DIR/notify"
[ -n "$ANSWER" ] && echo "$ANSWER"
exit 0
S
cat > "$tmp/bin/satty" <<'S'
#!/bin/sh
echo "$*" >> "$LOG_DIR/satty"
S
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" LOG_DIR="$tmp" ANSWER="" XDG_CONFIG_HOME="$tmp/config" LANG=C LC_ALL=C
failures=0
check() {
    if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: got '$2' want '$3'"; failures=1; fi
}
size() { magick identify -format '%wx%h' "$1" 2>/dev/null; }

magick -size 200x100 xc:red "$tmp/src.png"
sh "$script" "$tmp/src.png" "$tmp/out/a dir/crop.png" 50x40+10+5 0
check "crop exit" $? 0
check "crop size" "$(size "$tmp/out/a dir/crop.png")" 50x40
check "copied to clipboard" "$(size "$tmp/clipboard")" 50x40
check "clipboard type" "$(cat "$tmp/wl-copy")" "-t image/png"
check "no editor without asking" "$([ -e "$tmp/satty" ] && echo ran || echo no)" no
check "notification offers Edit" "$(grep -c 'edit=Edit' "$tmp/notify")" 1

sh "$script" "$tmp/src.png" "$tmp/full.png" full 0
check "full size" "$(size "$tmp/full.png")" 200x100

ANSWER=edit sh "$script" "$tmp/src.png" "$tmp/pressed.png" full 0
check "Edit action opens satty" "$(grep -c -- "--filename $tmp/pressed.png" "$tmp/satty")" 1

sh "$script" "$tmp/src.png" "$tmp/direct.png" full 1
check "edit mode opens satty" "$(grep -c -- "--filename $tmp/direct.png" "$tmp/satty")" 1

cp "$tmp/src.png" "$tmp/same.png"
sh "$script" "$tmp/same.png" "$tmp/same.png" full 0
check "source is the destination" "$? $(size "$tmp/same.png")" "0 200x100"

: > "$tmp/notify"
sh "$script" "$tmp/missing.png" "$tmp/none.png" full 0 2>/dev/null
check "missing source exit" $? 1
check "missing source notifies" "$(grep -c 'Screenshot failed' "$tmp/notify")" 1
export XDG_RUNTIME_DIR="$tmp/run"
freeze() {
    mkdir -p "$XDG_RUNTIME_DIR/rice-capture/$1"
    cp "$tmp/src.png" "$XDG_RUNTIME_DIR/rice-capture/$1/A.png"
    cp "$tmp/src.png" "$XDG_RUNTIME_DIR/rice-capture/$1/B.png"
}
there() { [ -e "$1" ] && echo there || echo gone; }
freeze 1; freeze 2
sh "$script" "$XDG_RUNTIME_DIR/rice-capture/1/A.png" "$tmp/f.png" full 0
check "frozen pictures removed" "$(there "$XDG_RUNTIME_DIR/rice-capture/1")" gone
check "other freeze kept" "$(there "$XDG_RUNTIME_DIR/rice-capture/2")" there
echo junk > "$XDG_RUNTIME_DIR/rice-capture/2/A.png"
sh "$script" "$XDG_RUNTIME_DIR/rice-capture/2/A.png" "$tmp/g.png" 10x10+0+0 0 2>/dev/null
check "removed after a failed crop" "$(there "$XDG_RUNTIME_DIR/rice-capture/2")" gone

sh "$script" "$tmp/src.png" "$tmp/twice.png" 50x40+0+0 0
: > "$tmp/satty"
sh "$script" "$tmp/src.png" "$tmp/twice.png" full 1
check "first of the second kept" "$(size "$tmp/twice.png")" 50x40
check "next one numbered" "$(size "$tmp/twice-2.png")" 200x100
check "editor gets the numbered one" "$(grep -c -- "--filename $tmp/twice-2.png" "$tmp/satty")" 1

cat > "$tmp/bin/grim" <<'S'
#!/bin/sh
echo "$1 $2" > "$LOG_DIR/grim"
cp "$LOG_DIR/src.png" "$3"
S
chmod +x "$tmp/bin/grim"
sh "$script" @OUT-1 "$tmp/whole.png" full 0
check "whole output" "$(cat "$tmp/grim") $(size "$tmp/whole.png")" "-o OUT-1 200x100"

# A PATH with only what is listed, to miss packages.
mkdir "$tmp/min"
for c in sh dirname mkdir cp rm basename cat; do ln -s "$(command -v $c)" "$tmp/min/$c"; done
cp "$tmp/bin/notify-send" "$tmp/min/"
: > "$tmp/notify"
PATH="$tmp/min" sh "$script" @OUT-1 "$tmp/no.png" full 0
check "missing grim is named" "$(grep -c 'Install the grim package' "$tmp/notify")" 1
cp "$tmp/bin/grim" "$tmp/min/"
: > "$tmp/notify"
PATH="$tmp/min" sh "$script" @OUT-1 "$tmp/no.png" full 0
check "missing wl-copy is named" "$(grep -c 'Install the wl-clipboard package' "$tmp/notify")" 1
exit $failures
