#!/bin/bash
# Runs the user's own hooks for an event:
#   ~/.config/rice/hooks/<name> and ~/.config/rice/hooks/<name>.d/*
# (files ending in .sample are skipped). Each is run with bash and the
# arguments given here; a failing hook is reported and does not stop the rest.
#
#   hook.sh theme-set <theme> <variant>
#   hook.sh wallpaper-set <path>
#   hook.sh post-update <exit code>
#   hook.sh battery-low <percent>
#
# Idea and rules from Omarchy (bin/omarchy-hook, MIT license).
name=${1:-}
if [[ -z $name || $name == */* || $name == . || $name == .. ]]; then
    echo "usage: hook.sh <name> [args...]" >&2
    exit 2
fi
shift
base=${XDG_CONFIG_HOME:-$HOME/.config}/rice/hooks/$name

for hook in "$base" "$base.d"/*; do
    [[ -f $hook && $hook != *.sample ]] || continue
    bash "$hook" "$@" || echo "hook failed: $hook" >&2
done
exit 0
