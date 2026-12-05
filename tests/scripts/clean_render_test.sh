#!/bin/sh
# A clean clone has no generated file: rendering the default theme into an
# empty HOME must create every output of matugen/config.toml.
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
home=$tmp/home
theme=$repo/rice/.config/rice/themes/default/dark.json
mkdir -p "$home/.config/matugen"
cp -r "$repo/matugen/.config/matugen/templates" "$home/.config/matugen/"
# Post hooks would reload the real desktop.
grep -v '^post_hook' "$repo/matugen/.config/matugen/config.toml" >"$tmp/config.toml"
jq '{colors: (.accents | with_entries(.value = {default: {color: .value}, dark: {color: .value}, light: {color: .value}}))}' "$theme" >"$tmp/accents.json"
HOME=$home XDG_CONFIG_HOME=$home/.config matugen -c "$tmp/config.toml" json "$tmp/accents.json" --mode dark --import-json "$theme" >"$tmp/log" 2>&1 || { cat "$tmp/log"; echo "FAIL: matugen"; exit 1; }
fail=0
for out in $(sed -n 's/^output_path = "~\/\(.*\)"$/\1/p' "$tmp/config.toml"); do
    [ -s "$home/$out" ] || { echo "FAIL: missing $out"; fail=1; }
done
[ $fail -eq 0 ] && echo "clean render: all outputs created"
exit $fail
