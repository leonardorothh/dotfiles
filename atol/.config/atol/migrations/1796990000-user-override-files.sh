#!/bin/sh
# The user's own files, kept out of git and read last: created empty (with a
# word on what they are for) so that nothing complains about them.
set -eu
dir="${XDG_CONFIG_HOME:-$HOME/.config}/atol/user"
mkdir -p "$dir" "${XDG_CONFIG_HOME:-$HOME/.config}/atol/hooks"

[ -e "$dir/hyprland.lua" ] || cat >"$dir/hyprland.lua" <<'LUA'
-- Your own Hyprland additions. Read after everything else, so they win.
-- Example:
-- hl.bind("SUPER + Y", hl.dsp.exec_cmd("kitty -e yazi"))
LUA

[ -e "$dir/kitty.conf" ] || cat >"$dir/kitty.conf" <<'CONF'
# Your own kitty additions. Read after everything else, so they win.
# font_size 13
CONF
