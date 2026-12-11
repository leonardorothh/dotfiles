#!/bin/sh
# Account changes behind Settings > User.
#   user-profile.sh avatar <image>   square 512 px copy; prints its path, also
#                                    written to ~/.face and AccountsService
#   user-profile.sh remove-avatar    ~/.face is kept as ~/.face.bak
#   user-profile.sh name <real name>
#   user-profile.sh host <hostname>  (polkit asks for the password)
set -eu

store="${XDG_DATA_HOME:-$HOME/.local/share}/atol"
face="$HOME/.face"

accounts() {
    busctl --system --allow-interactive-authorization=yes call -- \
        org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" \
        org.freedesktop.Accounts.User "$@"
}

# Keeps the picture that was there before the first change made here.
backup_face() {
    if [ -f "$face" ] && [ ! -e "$face.bak" ]; then
        cp -- "$face" "$face.bak"
    fi
}

remove_copies() {
    for f in "$store"/avatar-*.png; do
        [ "$f" = "${1:-}" ] || rm -f -- "$f"
    done
}

case "${1:-}" in
avatar)
    mkdir -p "$store"
    new="$store/avatar-$(date +%s%N).png"
    # A new file name each time, so the shell never shows a cached picture.
    magick "$2[0]" -auto-orient -resize '512x512^' -gravity center -extent 512x512 "png:$new" || {
        rm -f -- "$new"
        echo "Not a readable image" >&2
        exit 1
    }
    backup_face
    cp -- "$new" "$face"
    remove_copies "$new"
    # Greeters read the AccountsService copy; the shell works without it.
    accounts SetIconFile s "$face" >/dev/null || echo "AccountsService not updated" >&2
    echo "$new"
    ;;
remove-avatar)
    backup_face
    rm -f -- "$face"
    remove_copies
    accounts SetIconFile s "" >/dev/null || echo "AccountsService not updated" >&2
    ;;
name)
    accounts SetRealName s "$2"
    ;;
host)
    hostnamectl set-hostname -- "$2"
    ;;
*)
    echo "usage: user-profile.sh avatar|remove-avatar|name|host" >&2
    exit 2
    ;;
esac
