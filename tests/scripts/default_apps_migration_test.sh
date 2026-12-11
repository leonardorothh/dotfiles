#!/bin/sh
# Run: sh tests/scripts/default_apps_migration_test.sh
# The default-apps migration: sets the types of installed apps, keeps the
# user's own choices and skips apps that are not installed.
here=$(cd "$(dirname "$0")" && pwd)
migration=$(echo "$here"/../../atol/.config/atol/migrations/*-default-apps.sh)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/config" "$tmp/data/applications" "$tmp/data/mime"
printf '#!/bin/sh\necho "$@" >>"%s/calls"\n' "$tmp" >"$tmp/bin/xdg-mime"
chmod +x "$tmp/bin/xdg-mime"
printf '[Desktop Entry]\nMimeType=image/png;image/jpeg;\n' >"$tmp/data/applications/org.gnome.Loupe.desktop"
printf '[Desktop Entry]\n' >"$tmp/data/applications/org.xfce.mousepad.desktop"
printf 'text/plain\ntext/markdown\ntext/html\ntext/csv\napplication/json\napplication/pdf\n' >"$tmp/data/mime/types"
printf 'application/json application/javascript\napplication/javascript text/plain\n' >"$tmp/data/mime/subclasses"
printf '[Default Applications]\nimage/jpeg=gimp.desktop\ntext/markdown=obsidian.desktop\n' >"$tmp/config/mimeapps.list"

PATH="$tmp/bin:$PATH" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" \
    XDG_DATA_DIRS="$tmp/none" sh "$migration" || { echo "FAIL exit status"; exit 1; }

fail=0
check() { [ "$2" = "$3" ] && echo "PASS $1" || { echo "FAIL $1: expected '$3', got '$2'"; fail=1; }; }
check "image viewer, user choice kept" "$(grep Loupe "$tmp/calls")" "default org.gnome.Loupe.desktop image/png"
check "text editor" "$(grep mousepad "$tmp/calls")" "default org.xfce.mousepad.desktop application/javascript application/json text/plain"
check "missing apps skipped" "$(wc -l <"$tmp/calls" | tr -d ' ')" 2
exit $fail
