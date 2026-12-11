#!/bin/sh
# Installs Atol on an Arch system that already boots, with a user in sudoers
# and a network connection (what archinstall leaves behind).
#
#   sh install.sh             asks before each optional piece
#   sh install.sh --dry-run   only shows what it would do
#
# Running it again is safe. Files it would replace are moved to
# ~/.local/state/atol/install-backup/<date>/, never deleted.
# Test hook: ATOL_ARCH_RELEASE (file that marks an Arch system).
set -eu
repo=$(cd "$(dirname "$0")" && pwd)
dry=
case ${1:-} in
'') ;;
--dry-run) dry=1 ;;
*)
    echo "Usage: sh install.sh [--dry-run]" >&2
    exit 2
    ;;
esac

die() { echo "$1" >&2; exit 1; }
step() { printf '\n== %s\n' "$1"; }
has() { command -v "$1" >/dev/null 2>&1; }
run() {
    if [ -n "$dry" ]; then
        echo "would run: $*"
    else
        "$@"
    fi
}
# ask <question> <default: y|n>. No answer to read (end of input) means no.
ask() {
    if [ "$2" = y ]; then hint='[Y/n]'; else hint='[y/N]'; fi
    printf '%s %s ' "$1" "$hint"
    read -r answer || { echo; return 1; }
    case ${answer:-$2} in [yY]*) return 0 ;; *) return 1 ;; esac
}
# Package names of a list, without comments.
names() { sed 's/#.*//' "$repo/packages/$1" | awk 'NF { print $1 }'; }

[ "$(id -u)" != 0 ] || die "Run it as your own user, not with sudo."
[ -f "${ATOL_ARCH_RELEASE:-/etc/arch-release}" ] || die "This installer is for Arch Linux."
has pacman && has sudo || die "pacman and sudo are required."
[ -n "$dry" ] || mkdir -p "$HOME/.config"

step "Packages"
# -Syu, never -Sy: a partial upgrade breaks libraries.
# shellcheck disable=SC2046
run sudo pacman -Syu --needed $(names core.txt) $(names cli.txt)

step "Optional features"
# AUR entries are left out, and the two that have their own question below.
optional=$(grep -v '(AUR\|from the AUR' "$repo/packages/optional.txt" |
    sed 's/#.*//' | awk 'NF && $1 != "greetd" && $1 != "plymouth" { print $1 }')
echo "$optional" | tr '\n' ' '
echo
if ask "Install them (screen recording, OCR, firewall, Neovim servers...)?" y; then
    # shellcheck disable=SC2086
    run sudo pacman -S --needed $optional
fi

# yay builds AUR packages. Its PKGBUILD is shown before it runs.
install_yay() {
    has yay && return 0
    run sudo pacman -S --needed base-devel git
    if [ -n "$dry" ]; then
        echo "would build yay from https://aur.archlinux.org/yay.git"
        return 0
    fi
    work=$(mktemp -d)
    if git clone --depth 1 https://aur.archlinux.org/yay.git "$work/yay"; then
        cat "$work/yay/PKGBUILD"
        if ask "Build and install yay from this PKGBUILD?" y; then
            (cd "$work/yay" && makepkg -si) || :
        fi
    fi
    rm -rf "$work"
    has yay
}

step "Apps"
vscode=
if ask "Install Obsidian and VS Code (with its settings and extensions)?" y; then
    run sudo pacman -S --needed obsidian
    if install_yay; then
        run yay -S --needed visual-studio-code-bin && vscode=1
    else
        echo "Without yay, VS Code was skipped."
    fi
fi

step "Settings files"
packages="bat btop cava fastfetch fd fish fontconfig fzf gtk hypr kitty matugen qt quickshell atol ripgrep tealdeer git lazygit tmux nvim"
[ -z "$vscode" ] || packages="$packages vscode"
# These folders also receive files that are not part of the repository, so
# they must be real folders: stow would otherwise link the whole folder.
for folder in .config/atol .config/btop .config/cava .config/kitty \
    .config/fish/conf.d .config/fish/functions .config/fish/completions \
    .config/Code/User .local/bin .local/share/icons .local/state; do
    [ -n "$dry" ] || mkdir -p "$HOME/$folder"
done
# Whatever is in the way (Hyprland, fish and kitty write defaults of their
# own) is moved aside.
backup=$HOME/.local/state/atol/install-backup/$(date +%Y-%m-%d_%H-%M-%S)
for package in $packages; do
    (cd "$repo/$package" && find . ! -type d) | while IFS= read -r file; do
        file=${file#./}
        target=$HOME/$file
        [ -e "$target" ] || [ -L "$target" ] || continue
        # Already ours, directly or through a linked folder.
        [ "$(readlink -f "$target")" != "$(readlink -f "$repo/$package/$file")" ] || continue
        echo "moving aside: ~/$file"
        [ -z "$dry" ] || continue
        mkdir -p "$backup/$(dirname "$file")"
        mv "$target" "$backup/$file"
    done
done
if has stow; then
    # shellcheck disable=SC2086
    run stow -d "$repo" -t "$HOME" -R $packages
else
    echo "would run: stow $packages"
fi
if [ -n "$vscode" ]; then
    names vscode-extensions.txt | while IFS= read -r extension; do
        run code --install-extension "$extension" </dev/null ||
            echo "Could not install the extension $extension"
    done
fi

step "Services"
# They start on the next boot: switching the network now would drop it.
run sudo systemctl enable NetworkManager.service bluetooth.service \
    power-profiles-daemon.service systemd-timesyncd.service docker.socket
for other in systemd-networkd.service iwd.service; do
    systemctl is-enabled --quiet "$other" 2>/dev/null || continue
    if ask "$other conflicts with NetworkManager. Disable it (Wi-Fi passwords must be typed again)?" y; then
        run sudo systemctl disable "$other"
        [ "$other" != systemd-networkd.service ] ||
            run sudo systemctl mask systemd-networkd-wait-online.service
    fi
done

step "Your account"
user=$(id -un)
if ask "Run docker without sudo? Members of the docker group have root access." n; then
    run sudo usermod -aG docker "$user"
fi
if getent group i2c >/dev/null 2>&1 && ask "Control the brightness of external screens (i2c group)?" y; then
    run sudo usermod -aG i2c "$user"
fi
if ask "Use fish as the login shell?" y; then
    run sudo chsh -s /usr/bin/fish "$user"
fi
current=$(cat /etc/hostname 2>/dev/null || :)
printf 'Machine name [atol] ("-" keeps "%s"): ' "$current"
if read -r name; then
    name=${name:-atol}
    case $name in
    - | "$current") ;;
    -* | *[!a-zA-Z0-9-]*) echo "Letters, digits and hyphens only: name unchanged." ;;
    *) run sudo hostnamectl set-hostname "$name" ;;
    esac
else
    echo
fi

step "System pieces (each one can be undone, see docs/manutencao.md)"
# A failure here leaves the shell installed: report it and go on.
failed() { echo "Failed: $1. The rest of the installation continues."; }

sh "$repo/tools/system-tweaks.sh" || :
if ask "Apply these changes under /etc?" y; then
    run sudo sh "$repo/tools/system-tweaks.sh" --apply || failed "system tweaks"
fi
if ask "Install the Atol login screen (greetd)?" y; then
    { run sudo pacman -S --needed greetd &&
        run sudo sh "$repo/tools/install-greeter.sh" --enable; } || failed "login screen"
fi
# The two below only know a boot through a unified kernel image.
if [ -n "$dry" ] || sudo test -f /boot/EFI/Linux/arch-linux.efi; then
    if ask "Show the Atol boot splash (Plymouth)?" y; then
        { run sudo pacman -S --needed plymouth &&
            run sudo sh "$repo/tools/install-plymouth.sh"; } || failed "boot splash"
    fi
    if ask "Add the LTS kernel as a backup entry in the boot menu?" y; then
        { run sudo pacman -S --needed linux-lts linux-lts-headers &&
            run sudo sh "$repo/tools/backup-kernel.sh"; } || failed "backup kernel"
    fi
else
    echo "No unified kernel image: boot splash and backup kernel skipped."
fi

step "Done"
cat <<'END'
Restart the computer. Without the login screen, log in on the console and run
start-hyprland. Then:
  - with the login screen: qs ipc call greeter sync
  - snapshots before updates: set up Timeshift once
  - keys: SUPER+K lists them
END
