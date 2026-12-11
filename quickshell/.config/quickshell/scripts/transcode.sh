#!/bin/bash
# Converts a picture or a video for sharing; the result goes next to the
# original (never over a file) and onto the clipboard.
#
#   transcode.sh <file> jpg|png [high|medium|low]      pictures
#   transcode.sh <file> mp4|gif [4k|1080p|720p]        videos
#   transcode.sh --latest picture|video <format> [size]
#       the newest screenshot or recording of the capture folders
#
# Sizes adapted from Omarchy (bin/omarchy-transcode, MIT license). Exit: 0
# done, 1 failed, 2 usage, 3 a missing program, 4 no such file.
. "${0%/*}/i18n.sh"

say() { notify-send -a Capture "$@"; }
usage() {
    echo "usage: transcode.sh <file>|--latest picture|video <jpg|png|mp4|gif> [size]" >&2
    exit 2
}

# The capture folder of Settings.capture, over its default.
folder() { # key
    local cfg=${XDG_CONFIG_HOME:-$HOME/.config}/rice file value=
    for file in "$cfg/settings/capture.json" "$cfg/defaults/capture.json"; do
        [[ -r $file ]] || continue
        value=$(jq -r --arg k "$1" '.[$k] // empty' "$file" 2>/dev/null)
        [[ -n $value ]] && break
    done
    printf '%s' "${value/#\~/$HOME}"
}

input=${1:-}
if [[ $input == --latest ]]; then
    case ${2:-} in
    picture) dir=$(folder screenshotDir) pattern='.*\.(png|jpe?g|webp)' ;;
    video) dir=$(folder recordingDir) pattern='.*\.(mp4|mkv|webm|mov)' ;;
    *) usage ;;
    esac
    input=$(find "${dir:-/nonexistent}" -maxdepth 1 -type f -regextype posix-extended -iregex "$pattern" -printf '%T@\t%p\n' 2>/dev/null | sort -rn | head -1 | cut -f2-)
    shift 2
else
    shift 1 2>/dev/null
fi
format=${1:-} size=${2:-}
[[ -n $format ]] || usage
if [[ -z $input || ! -f $input ]]; then
    say "$(_t "Nothing to convert")" "$(_t "No file was found")"
    exit 4
fi

case $format in
jpg | png)
    size=${size:-medium}
    case $size in high) width=3160 ;; medium) width=2160 ;; low) width=1080 ;; *) usage ;; esac
    command -v magick >/dev/null 2>&1 || exit 3
    ;;
mp4 | gif)
    size=${size:-1080p}
    case $size in 4k) height=2160 ;; 1080p) height=1080 ;; 720p) height=720 ;; *) usage ;; esac
    command -v ffmpeg >/dev/null 2>&1 || exit 3
    ;;
*) usage ;;
esac

stem=${input%.*}
output=$stem-$size.$format
n=2
while [[ -e $output ]]; do
    output=$stem-$size-$n.$format
    n=$((n + 1))
done

say "$(_t "Converting…")" "${input##*/}"
convert_file() {
    # min(): a smaller original is not blown up.
    local scale="scale=-2:'min($height,ih)'"
    case $format in
    jpg) magick "$input" -resize "$width>" -quality 85 -strip "$output" ;;
    png) magick "$input" -resize "$width>" -strip -define png:compression-level=9 "$output" ;;
    mp4) ffmpeg -nostdin -loglevel error -n -i "$input" -vf "$scale" -c:v libx264 -preset fast -crf 23 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$output" ;;
    gif) ffmpeg -nostdin -loglevel error -n -i "$input" -vf "fps=10,$scale:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse" "$output" ;;
    esac
}
if ! convert_file; then
    [[ ! -f $output ]] || unlink -- "$output"
    say -u critical "$(_t "The conversion failed")" "${input##*/}"
    exit 1
fi

if command -v wl-copy >/dev/null 2>&1; then
    uri=file://$(jq -rn --arg p "$(realpath -- "$output")" '$p | split("/") | map(@uri) | join("/")')
    printf '%s\n' "$uri" | wl-copy --type text/uri-list
fi
say "$(_t "Converted and copied")" "${output##*/}"
printf '%s\n' "$output"
