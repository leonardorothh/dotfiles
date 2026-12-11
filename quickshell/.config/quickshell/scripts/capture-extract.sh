#!/bin/bash
# Reads something off the screen: pick a region, get its content copied.
#
#   capture-extract.sh text    OCR (tesseract)
#   capture-extract.sh qr      a QR code (zbarimg)
#
# Adapted from Omarchy (bin/omarchy-capture-text and -qr, MIT license, (c)
# David Heinemeier Hansson). Exit: 0 copied or cancelled, 1 nothing found,
# 2 usage, 3 a missing program.
. "${0%/*}/i18n.sh"

say() { notify-send -a Capture "$@"; }
need() {
    for program in "$@"; do
        command -v "$program" >/dev/null 2>&1 || {
            say -u critical "$(_t "%1 is not installed" "$program")"
            exit 3
        }
    done
}

case ${1:-} in
text) need slurp grim wl-copy tesseract ;;
qr) need slurp grim wl-copy zbarimg ;;
*)
    echo "usage: capture-extract.sh text|qr" >&2
    exit 2
    ;;
esac

# The screen stands still while the region is picked.
frozen=
if command -v hyprpicker >/dev/null 2>&1; then
    hyprpicker -r -z >/dev/null 2>&1 &
    frozen=$!
    sleep 0.1
fi
trap '[ -n "$frozen" ] && kill "$frozen" 2>/dev/null' EXIT

colors=${XDG_CACHE_HOME:-$HOME/.cache}/matugen/colors.json
accent=$(jq -r '.primary // empty' "$colors" 2>/dev/null)
region=$(slurp -b '#00000066' -c "${accent:-#ff8866}" -w 2 2>/dev/null) || exit 0
[[ -n $region ]] || exit 0

if [[ $1 == text ]]; then
    # Every installed language of the three the shell speaks.
    langs=$(tesseract --list-langs 2>/dev/null | grep -xE 'eng|por|spa' | paste -sd+)
    result=$(grim -g "$region" - | tesseract stdin stdout -l "${langs:-eng}" --oem 1 --psm 6 --dpi 300 -c preserve_interword_spaces=1 2>/dev/null)
    result=$(sed 's/[[:space:]]*$//' <<<"$result")
    if [[ -z ${result//[[:space:]]/} ]]; then
        say "$(_t "No text found")" "$(_t "Pick a region with larger text")"
        exit 1
    fi
    printf '%s' "$result" | wl-copy
    say "$(_t "Text copied")" "$(head -c 120 <<<"$result")"
else
    # QR only: other symbologies give false hits on dense screen content.
    result=$(grim -g "$region" - | zbarimg -q --raw -Sdisable -Sqrcode.enable - 2>/dev/null)
    if [[ -z $result ]]; then
        say "$(_t "No QR code found")" "$(_t "Pick a region with the whole code")"
        exit 1
    fi
    # QR codes often carry secrets (2FA setup): never in a notification, and
    # kept out of the clipboard history.
    printf '%s' "$result" | wl-copy --sensitive
    say "$(_t "QR code copied")" "$(_t "Paste it where you need it")"
fi
