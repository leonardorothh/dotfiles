#!/usr/bin/env bash
# apply-fonts.sh against a temporary config dir, with gsettings stubbed.
# Run: bash tests/apply_fonts_test.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
script=$root/quickshell/.config/quickshell/scripts/apply-fonts.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if "${@:2}"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
has() { grep -qxF -- "$2" "$1"; }

mkdir -p "$tmp/bin" "$tmp/gs" "$tmp/repo" "$tmp/cfg"/{gtk-3.0,gtk-4.0,qt5ct,qt6ct,kitty}
: >"$tmp/cfg/kitty/kitty.conf"
cat >"$tmp/bin/gsettings" <<'SH'
#!/usr/bin/env bash
if [[ $1 == get ]]; then cat "$GS_DIR/$3" 2>/dev/null || echo "''"
else printf '%s\n' "$4" >"$GS_DIR/$3"; echo "$3" >>"$GS_DIR/log"; fi
SH
chmod +x "$tmp/bin/gsettings"
export PATH="$tmp/bin:$PATH" GS_DIR="$tmp/gs" XDG_CONFIG_HOME="$tmp/cfg"

printf '[Settings]\ngtk-font-name=Sans 10\ngtk-theme-name=x\n' >"$tmp/repo/gtk3.ini"
ln -s "$tmp/repo/gtk3.ini" "$tmp/cfg/gtk-3.0/settings.ini"
printf '[Settings]\n' >"$tmp/cfg/gtk-4.0/settings.ini"
for v in 5 6; do
    printf '[Appearance]\nstyle=Fusion\n\n[Fonts]\nfixed="Sans Serif,9"\ngeneral="Sans Serif,9"\n\n[Other]\ngeneral=keep\n' >"$tmp/cfg/qt${v}ct/qt${v}ct.conf"
done

bash "$script" "SF Pro Text" 13
check "exit 0" test $? -eq 0
check "gtk3 font" has "$tmp/cfg/gtk-3.0/settings.ini" "gtk-font-name=SF Pro Text 10"
check "gtk3 keeps other keys" has "$tmp/cfg/gtk-3.0/settings.ini" "gtk-theme-name=x"
check "gtk3 symlink kept" test -L "$tmp/cfg/gtk-3.0/settings.ini"
check "gtk4 key appended" has "$tmp/cfg/gtk-4.0/settings.ini" "gtk-font-name=SF Pro Text 10"
check "gs font" has "$tmp/gs/font-name" "'SF Pro Text 10'"
check "gs document" has "$tmp/gs/document-font-name" "'SF Pro Text 10'"
check "gs monospace" has "$tmp/gs/monospace-font-name" "'JetBrainsMono Nerd Font Mono 10'"
check "qt5 general" has "$tmp/cfg/qt5ct/qt5ct.conf" 'general="SF Pro Text,10,-1,5,50,0,0,0,0,0"'
check "qt5 fixed" has "$tmp/cfg/qt5ct/qt5ct.conf" 'fixed="JetBrainsMono Nerd Font Mono,10,-1,5,50,0,0,0,0,0"'
check "qt6 general" has "$tmp/cfg/qt6ct/qt6ct.conf" 'general="SF Pro Text,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"'
check "qt6 fixed" has "$tmp/cfg/qt6ct/qt6ct.conf" 'fixed="JetBrainsMono Nerd Font Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"'
check "other section untouched" has "$tmp/cfg/qt6ct/qt6ct.conf" "general=keep"
check "kitty size follows" has "$tmp/cfg/kitty/font-size.conf" "font_size 12.0"

snapshot() { cat "$tmp/cfg"/*/*.{ini,conf} "$tmp/gs/log"; stat -L -c %y "$tmp/cfg"/*/*.{ini,conf}; }
before=$(snapshot)
bash "$script" "SF Pro Text" 13
check "second run changes nothing" test "$before" = "$(snapshot)"

for pair in "11 8" "15 11" "17 13"; do
    read -r px pt <<<"$pair"
    bash "$script" "SF Pro Text" "$px"
    check "$px px is $pt pt" has "$tmp/cfg/gtk-3.0/settings.ini" "gtk-font-name=SF Pro Text $pt"
done

odd='A&B|C\D'
bash "$script" "$odd" 13
check "special characters in gtk" has "$tmp/cfg/gtk-3.0/settings.ini" "gtk-font-name=$odd 10"
check "special characters in qt" has "$tmp/cfg/qt6ct/qt6ct.conf" "general=\"$odd,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0\""

before=$(snapshot)
bash "$script" "" 13 2>/dev/null
check "empty family exits 2" test $? -eq 2
bash "$script" "SF Pro Text" abc 2>/dev/null
check "bad size exits 2" test $? -eq 2
check "bad usage changes nothing" test "$before" = "$(snapshot)"

rm "$tmp/cfg/qt5ct/qt5ct.conf"
bash "$script" "SF Pro Text" 13
check "missing file skipped" test $? -eq 0 -a ! -e "$tmp/cfg/qt5ct/qt5ct.conf"

exit $fail
