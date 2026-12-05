#!/bin/sh
# screenshot.sh <source.png|@output> <dest.png> <WxH+X+Y|full> <edit 0|1>
# Crops the frozen picture (or the whole of it; @output takes one now) into
# dest, numbered if it exists, copies it and
# either opens satty or offers it in a notification. Run detached by
# services/Capture.qml: the notification waits for its action.
src=$1 dest=$2 geometry=$3 edit=$4

# The frozen pictures of one capture share a folder: all of it goes.
discard() {
    case $src in
        "${XDG_RUNTIME_DIR:-/nonexistent}"/rice-capture/*/*) rm -rf -- "$(dirname "$src")" ;;
    esac
}
fail() {
    discard
    notify-send -a Capture -u critical "Screenshot failed" "$1"
    exit 1
}
need() {
    command -v "$1" > /dev/null 2>&1 || fail "Install the $2 package"
}

case $src in @*) need grim grim ;; esac
[ "$geometry" = full ] || need magick imagemagick
need wl-copy wl-clipboard

mkdir -p "$(dirname "$dest")" || fail "Cannot create the folder for $dest"
# Never over an earlier capture of the same second.
if [ -e "$dest" ] && ! [ "$src" -ef "$dest" ]; then
    stem=${dest%.*} n=2
    while [ -e "$stem-$n.${dest##*.}" ]; do n=$((n + 1)); done
    dest=$stem-$n.${dest##*.}
fi
case $src in
    @*) grim -o "${src#@}" "$dest" || fail "grim could not capture ${src#@}" ;;
    *)
        if [ "$geometry" = full ]; then
            [ "$src" -ef "$dest" ] || cp -- "$src" "$dest" || fail "No picture to save"
        else
            magick "$src" -crop "$geometry" +repage "$dest" || fail "Could not crop the picture"
        fi
        ;;
esac
discard
wl-copy -t image/png < "$dest"

if [ "$edit" = 1 ]; then
    exec satty --filename "$dest"
fi
action=$(notify-send -a Capture -i "$dest" -h "string:image-path:$dest" -A edit=Edit "Screenshot saved" "$(basename "$dest")")
[ "$action" = edit ] && exec satty --filename "$dest"
exit 0
