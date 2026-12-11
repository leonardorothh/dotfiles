#!/bin/bash
# Puts one settings area back to its defaults, keeping a copy to undo it.
#
#   restore-defaults.sh <domain>         backup, then empty the user's file
#   restore-defaults.sh undo <domain>    put the copy back
#   restore-defaults.sh list             domains that have a copy
#
# A domain is a file of ~/.config/rice/settings (it holds only what differs
# from the defaults, so an empty one is the default). The files are written in
# place: the shell watches them. Exit: 0 ok, 1 failed, 2 usage, 3 nothing to do.
domains="appearance bar dock hyprland input shortcuts displays idle power notifications capture wallpaper"

settings=${XDG_CONFIG_HOME:-$HOME/.config}/rice/settings
backups=${XDG_STATE_HOME:-$HOME/.local/state}/rice/backup/restore

known() { [[ " $domains " == *" $1 "* ]]; }
usage() {
    echo "usage: restore-defaults.sh <domain>|undo <domain>|list  (domains: $domains)" >&2
    exit 2
}

case ${1:-} in
list)
    for domain in $domains; do
        [[ -f $backups/$domain.json ]] && echo "$domain"
    done
    exit 0
    ;;
undo)
    known "${2:-}" || usage
    copy=$backups/$2.json
    [[ -f $copy ]] || exit 3
    mkdir -p "$settings" && cat "$copy" >"$settings/$2.json" && unlink -- "$copy"
    ;;
*)
    known "${1:-}" || usage
    file=$settings/$1.json
    [[ -s $file && $(tr -d '[:space:]' <"$file") != '{}' ]] || exit 3
    mkdir -p "$backups" && cat "$file" >"$backups/$1.json" || exit 1
    printf '{}\n' >"$file"
    ;;
esac
