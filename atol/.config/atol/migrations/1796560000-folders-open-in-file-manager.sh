#!/bin/sh
# Folders open in the default file manager (2026-12-07). Some terminals
# register themselves for inode/directory (kitty-open.desktop), so
# xdg-open on a folder, like "Show folder" in the recording notification,
# opened a terminal. Sets Nautilus, the Atol default (apps.json), for that
# type only; the browser and the other handlers stay as they are. Nothing
# happens when Nautilus is not installed.
set -eu
desktop=org.gnome.Nautilus.desktop
found=
for dir in "${XDG_DATA_HOME:-$HOME/.local/share}" /usr/local/share /usr/share; do
    [ -f "$dir/applications/$desktop" ] && found=1 && break
done
[ -n "$found" ] || exit 0
command -v xdg-mime >/dev/null 2>&1 || exit 0
xdg-mime default "$desktop" inode/directory
