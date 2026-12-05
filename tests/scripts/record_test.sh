#!/bin/sh
# Run: sh tests/scripts/record_test.sh
# scripts/record.sh with a fake recorder.
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/record.sh"
tmp=$(mktemp -d)
trap 'sh "$script" stop >/dev/null 2>&1; rm -rf "$tmp"' EXIT
cat > "$tmp/fake" <<'S'
#!/bin/sh
out=""
for a in "$@"; do [ "$prev" = -o ] && out=$a; prev=$a; done
[ -n "$FAKE_FAIL" ] && { echo "boom: bad region"; exit 1; }
trap 'echo video > "$out"; exit 0' INT
trap ':' USR2
while :; do sleep 0.1; done
S
chmod +x "$tmp/fake"
export XDG_RUNTIME_DIR="$tmp/run" RICE_RECORDER="$tmp/fake"
mkdir -p "$XDG_RUNTIME_DIR"
state="$XDG_RUNTIME_DIR/rice-recording/state"
out="$tmp/my videos/a.mp4"
failures=0
check() {
    if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: got '$2' want '$3'"; failures=1; fi
}
status() { sh "$script" status; }
wait_for() {
    i=0
    while [ "$(status)" != "$1" ] && [ $i -lt 30 ]; do sleep 0.1; i=$((i + 1)); done
    status
}
wait_result() {
    i=0
    while [ ! -e "$XDG_RUNTIME_DIR/rice-recording/result" ] && [ $i -lt 30 ]; do sleep 0.1; i=$((i + 1)); done
}

check "idle at first" "$(status)" idle
sh "$script" run "$out" -- -w screen -o "$out" &
check "recording" "$(wait_for recording)" recording
sh "$script" run "$tmp/b.mp4" -- -o "$tmp/b.mp4"
check "second run refused" $? 2
sh "$script" pause
check "paused" "$(status)" paused
check "poll while paused" "$(sh "$script" poll | head -1)" paused
sleep 1.1
sh "$script" pause
check "resumed" "$(status)" recording
check "pause time counted" "$([ "$(sed -n 4p "$state")" -ge 1 ] && echo yes)" yes
sh "$script" stop
wait_result
check "output written" "$(cat "$out" 2>/dev/null)" video
check "result code" "$(sed -n 1p "$XDG_RUNTIME_DIR/rice-recording/result")" 0
check "idle after stop" "$(status)" idle
check "poll reports the result" "$(sh "$script" poll | sed -n 2p)" "result 0 $out"
check "result reported once" "$(sh "$script" poll)" idle

FAKE_FAIL=1 sh "$script" run "$tmp/c.mp4" -- -o "$tmp/c.mp4"
check "failed result code" "$(sed -n 1p "$XDG_RUNTIME_DIR/rice-recording/result")" 1
check "idle after failure" "$(status)" idle
check "failure message" "$(sh "$script" poll | sed -n 3p)" "boom: bad region"

mkdir -p "$XDG_RUNTIME_DIR/rice-recording"
printf '999999\n100\n0\n0\n%s\n' "$out" > "$state"
check "dead pid is idle" "$(status)" idle
check "stale state removed" "$([ -e "$state" ] && echo there || echo gone)" gone
printf '%s\n100\n0\n0\n/not/mine.mp4\n' $$ > "$state"
check "reused pid is idle" "$(status)" idle
sh "$script" stop
check "stop when idle" $? 1
# While the supervisor holds the lock, an unreadable or not yet matching
# cmdline (the recorder mid-exec) never drops the recording.
printf '%s\n100\n0\n0\n%s\n' $$ "$out" > "$state"
flock "$XDG_RUNTIME_DIR/rice-recording/lock" sleep 3 &
sleep 0.3
check "supervised recording kept" "$(status)" recording
check "its state kept" "$([ -e "$state" ] && echo there || echo gone)" there
wait $!
check "idle once the supervisor is gone" "$(status)" idle

: > "$tmp/file"
sh "$script" run "$tmp/file/sub/d.mp4" -- -o "$tmp/file/sub/d.mp4" 2>/dev/null
r=$(sh "$script" poll)
check "folder failure reported" "$(echo "$r" | sed -n 2p)" "result 1 $tmp/file/sub/d.mp4"
check "folder failure says why" "$(echo "$r" | sed -n 3p)" "Cannot create the folder $tmp/file/sub"
rm -f "$XDG_RUNTIME_DIR/rice-recording/result"
echo old > "$tmp/same.mp4"
sh "$script" run "$tmp/same.mp4" -- -o "$tmp/same.mp4" &
wait_for recording > /dev/null
sh "$script" stop
wait_result
check "existing file kept" "$(cat "$tmp/same.mp4")" old
check "next recording numbered" "$(cat "$tmp/same-2.mp4" 2>/dev/null)" video
check "numbered path reported" "$(sh "$script" poll | sed -n 2p)" "result 0 $tmp/same-2.mp4"

RICE_RECORDER=no-such-recorder sh "$script" run "$tmp/e.mp4" -- -o "$tmp/e.mp4" 2>/dev/null
check "missing recorder is named" "$(sh "$script" poll | sed -n 3p)" "Install the no-such-recorder package"
exit $failures
