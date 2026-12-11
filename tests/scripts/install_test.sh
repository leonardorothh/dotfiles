#!/bin/sh
# Run: sh tests/scripts/install_test.sh
# install.sh in a throwaway home. Every tool that would change the system is a
# stand-in; stow is the real one and only writes inside that home.
repo=$(cd "$(dirname "$0")/../.." && pwd)
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
not() { ! "$@"; }
called() { grep -q -- "$1" "$dir/calls" 2>/dev/null; }

mkdir -p "$dir/bin"
stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n%s\n' "$1" "$dir" "$2" >"$dir/bin/$1"
    chmod +x "$dir/bin/$1"
}
for tool in sudo pacman yay code git makepkg; do stub "$tool" 'exit 0'; done
stub systemctl 'exit 1'
stub getent 'exit 0'
: >"$dir/arch"
setup() { rm -rf "$dir/home" "$dir/calls"; mkdir -p "$dir/home"; }
# install <answers> [args]: one answer per line.
install() {
    answers=$1
    shift
    printf "$answers" | env HOME="$dir/home" ATOL_ARCH_RELEASE="$dir/arch" PATH="$dir/bin:$PATH" \
        sh "$repo/install.sh" "$@" >"$dir/out" 2>&1
}
home=$dir/home
ours() { [ "$(readlink -f "$home/$1")" = "$(readlink -f "$repo/$2/$1")" ]; }

# Dry run: nothing is written or called through sudo.
setup
check "dry run succeeds" install 'y\ny\ny\ny\ny\n\ny\ny\ny\ny\n' --dry-run
check "dry run: no sudo" not called "^sudo"
check "dry run: home untouched" test -z "$(ls -A "$home")"
check "dry run: shows packages" grep -q "would run: sudo pacman -Syu --needed hyprland" "$dir/out"

# Every question refused.
setup
mkdir -p "$home/.config/kitty" "$home/.config/hypr"
echo mine >"$home/.config/kitty/kitty.conf"
echo theirs >"$home/.config/hypr/hyprland.lua"
check "install succeeds" install 'n\nn\nn\nn\nn\n-\nn\nn\nn\nn\n'
check "packages with a full upgrade" called "^sudo pacman -Syu --needed hyprland .*docker"
check "services enabled" called "^sudo systemctl enable NetworkManager.service"
check "shell linked" ours .config/quickshell/shell.qml quickshell
check "existing file replaced" ours .config/kitty/kitty.conf kitty
check "existing file kept in backup" sh -c "grep -qx mine '$home'/.local/state/atol/install-backup/*/.config/kitty/kitty.conf"
check "file inside a linked folder moved" sh -c "grep -qx theirs '$home'/.local/state/atol/install-backup/*/.config/hypr/hyprland.lua"
for folder in .config .config/atol .config/kitty .config/fish/conf.d .local .local/bin .local/state; do
    check "real folder: $folder" not test -L "$home/$folder"
done
check "refused: no VS Code settings" not test -e "$home/.config/Code/User/settings.json"
check "refused: no optional packages" not called "gpu-screen-recorder"
check "refused: no system changes" not called "usermod\|chsh\|hostnamectl\|greeter\|plymouth\|backup-kernel\|--apply"

# Running again changes nothing of ours.
check "second run succeeds" install 'n\nn\nn\nn\nn\n-\nn\nn\nn\nn\n'
check "second run moves nothing" not grep -q "moving aside" "$dir/out"

# Every question accepted.
setup
check "full install succeeds" install 'y\ny\ny\ny\ny\nbox\ny\ny\ny\ny\n'
check "VS Code from the AUR" called "^yay -S --needed visual-studio-code-bin"
check "VS Code settings linked" ours .config/Code/User/settings.json vscode
check "VS Code extensions" called "^code --install-extension haikalllp.matugen-theme"
check "optional packages" called "^sudo pacman -S --needed .*gpu-screen-recorder"
check "no AUR package through pacman" not called "pacman.*brave-origin\|pacman.* yay"
check "host name" called "^sudo hostnamectl set-hostname box$"
check "login screen" called "install-greeter.sh --enable"

[ "$failures" = 0 ] && echo "ALL PASS"
exit "$failures"
