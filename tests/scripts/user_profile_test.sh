#!/bin/sh
# Run: sh tests/scripts/user_profile_test.sh
# scripts/user-profile.sh with a throwaway HOME and stand-in system tools.
set -eu
script="$(cd "$(dirname "$0")/../.." && pwd)/quickshell/.config/quickshell/scripts/user-profile.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home"
for tool in busctl hostnamectl; do
    printf '#!/bin/sh\necho "%s $*" >>"%s/calls"\n' "$tool" "$tmp" >"$tmp/bin/$tool"
    chmod +x "$tmp/bin/$tool"
done
run() { HOME="$tmp/home" XDG_DATA_HOME="$tmp/home/.local/share" PATH="$tmp/bin:$PATH" sh "$script" "$@"; }
fail() { echo "FAIL $1"; exit 1; }

magick -size 300x200 xc:red "$tmp/in put.png"
echo old >"$tmp/home/.face"
path=$(run avatar "$tmp/in put.png")
[ -f "$path" ] || fail "avatar copy"
[ "$(magick identify -format '%wx%h' "$path")" = 512x512 ] || fail "square 512"
cmp -s "$path" "$tmp/home/.face" || fail ".face updated"
[ "$(cat "$tmp/home/.face.bak")" = old ] || fail ".face backed up"
grep -q "SetIconFile s $tmp/home/.face" "$tmp/calls" || fail "SetIconFile"

second=$(run avatar "$tmp/in put.png")
[ "$second" != "$path" ] || fail "new path each time"
[ ! -e "$path" ] || fail "old copy removed"
[ "$(cat "$tmp/home/.face.bak")" = old ] || fail "backup kept"

echo junk >"$tmp/bad.png"
if run avatar "$tmp/bad.png" 2>/dev/null; then fail "bad image accepted"; fi
[ -f "$second" ] || fail "bad image removed the current one"

run remove-avatar
[ ! -e "$second" ] && [ ! -e "$tmp/home/.face" ] || fail "remove"

run name "Ana Souza"
grep -q "SetRealName s Ana Souza" "$tmp/calls" || fail "SetRealName"
run host my-pc
grep -q "hostnamectl set-hostname -- my-pc" "$tmp/calls" || fail "hostname"
echo "PASS user_profile"
