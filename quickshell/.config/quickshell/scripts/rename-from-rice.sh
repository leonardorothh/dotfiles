#!/bin/sh
# The shell was called "rice" until 2026-12-11. Moves the user's folders of that
# name to "atol", once. Nothing is overwritten: what already exists under the
# new name stays, and the old copy is left where it is. Run by
# run-migrations.sh before anything reads the settings; does nothing on a
# system that never had the old name.
set -u
cfg=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}
data=${XDG_DATA_HOME:-$HOME/.local/share}
cache=${XDG_CACHE_HOME:-$HOME/.cache}

[ -d "$cfg/rice" ] || [ -d "$state/rice" ] || [ -d "$data/rice" ] || [ -d "$cache/rice" ] || exit 0

move() { # old new
    [ -e "$1" ] || return 0
    # An empty folder made a moment ago by someone else is not in the way.
    if [ -d "$2" ] && [ ! -L "$2" ]; then rmdir "$2" 2>/dev/null; fi
    [ -e "$2" ] || { mkdir -p "${2%/*}" && mv -- "$1" "$2"; }
}

# Like move, but a folder that already exists under the new name is filled:
# Hyprland may have reloaded and written its cache there first.
merge() { # old new
    if [ -d "$1" ] && [ ! -L "$1" ] && [ -d "$2" ]; then
        # One subshell per level, so the loop variables do not clash.
        for entry in "$1"/* "$1"/.[!.]*; do
            [ -e "$entry" ] && (merge "$entry" "$2/${entry##*/}")
        done
        rmdir "$1" 2>/dev/null
        return 0
    fi
    move "$1" "$2"
}

for item in settings user hooks settings.json settings.json.migrated; do
    move "$cfg/rice/$item" "$cfg/atol/$item"
done
unlink -- "$state/rice/migrations.lock" 2>/dev/null
merge "$state/rice" "$state/atol"
merge "$data/rice" "$data/atol"
merge "$cache/rice" "$cache/atol"

# Saved paths into the moved data folder (the profile picture).
for file in "$cfg/atol/settings"/*.json; do
    [ -f "$file" ] || continue
    grep -qF "$data/rice/" "$file" || continue
    text=$(sed "s|$data/rice/|$data/atol/|g" "$file") && printf '%s\n' "$text" >"$file"
done

# Links the old package left behind, and the folders when they are empty.
for link in "$cfg/rice"/*; do
    if [ -L "$link" ] && [ ! -e "$link" ]; then unlink -- "$link"; fi
done
rmdir "$cfg/rice" 2>/dev/null
exit 0
