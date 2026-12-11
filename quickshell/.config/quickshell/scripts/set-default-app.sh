#!/bin/bash
# Makes an app the system's default for its kind of file (Settings > Apps).
# The shell's own binds read the choice from settings/apps.json; this sets the
# XDG side, so other programs open the same one.
#
#   set-default-app.sh <kind> <desktop file id>
#   kind: terminal fileManager browser imageViewer pdfViewer videoPlayer textEditor
#
# Exit: 0 done, 2 usage, 4 the desktop file was not found.
kind=${1:-} id=${2:-}
[[ -n $kind && -n $id && $id != */* ]] || { echo "usage: set-default-app.sh <kind> <id>" >&2; exit 2; }
[[ $id == *.desktop ]] || id=$id.desktop

file=
IFS=:
for base in ${XDG_DATA_HOME:-$HOME/.local/share} ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
    [[ -f $base/applications/$id ]] && { file=$base/applications/$id; break; }
done
unset IFS
[[ -n $file ]] || { echo "no desktop file: $id" >&2; exit 4; }

# The types the app declares that match a pattern.
declared() {
    sed -n 's/^MimeType=//p' "$file" | head -1 | tr ';' '\n' | grep -E "$1"
}
assign() { # types...
    [[ $# -eq 0 ]] || xdg-mime default "$id" "$@"
}

case $kind in
terminal) ;; # no XDG type: the binds are enough
fileManager) assign inode/directory ;;
browser)
    command -v xdg-settings >/dev/null 2>&1 && xdg-settings set default-web-browser "$id"
    assign x-scheme-handler/http x-scheme-handler/https text/html
    ;;
imageViewer) mapfile -t types < <(declared '^image/'); assign "${types[@]}" ;;
pdfViewer) assign application/pdf ;;
videoPlayer) mapfile -t types < <(declared '^(video|audio)/'); assign "${types[@]}" ;;
textEditor) mapfile -t types < <(declared '^text/'); assign "${types[@]:-text/plain}" ;;
*) echo "unknown kind: $kind" >&2; exit 2 ;;
esac
