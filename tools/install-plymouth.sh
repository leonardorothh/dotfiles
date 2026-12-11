#!/bin/sh
# Turns on the Plymouth boot splash. Run with sudo.
#
#   sudo sh tools/install-plymouth.sh [theme]   enable, default theme: atol
#   sudo sh tools/install-plymouth.sh --undo    back to the quiet console
#
# Adds the plymouth initramfs hook and "splash" on the kernel command line,
# then rebuilds the UKI. Run --undo before removing the plymouth package.
# The atol theme is copied from assets/plymouth/ and also replaces the picture
# the UKI shows before Plymouth starts.
set -eu
hooks=/etc/mkinitcpio.conf
cmdline=/etc/kernel/cmdline
config=/etc/plymouth/plymouthd.conf
themes=/usr/share/plymouth/themes
uki=/boot/EFI/Linux/arch-linux.efi
preset=/etc/mkinitcpio.d/linux.preset
arch_splash=/usr/share/systemd/bootctl/splash-arch.bmp
atol_splash=$themes/atol/splash.bmp
source_theme=$(cd "$(dirname "$0")/.." && pwd)/assets/plymouth/atol
backup=/boot/EFI/atol-backup/arch-linux.efi

die() { echo "$1" >&2; exit 1; }
has_hook() { grep -qE '^HOOKS=.*[( ]plymouth[ )]' "$hooks"; }
has_splash() { grep -qE '(^| )splash( |$)' "$cmdline"; }

[ "$(id -u)" = 0 ] || die "Run with sudo."
[ -f "$uki" ] || die "$uki not found: this script only knows the UKI setup."

theme=atol
undo=
case ${1:-} in
--undo) undo=1 ;;
-*) die "Unknown option: $1" ;;
"") ;;
*) theme=$1 ;;
esac

if [ -z "$undo" ]; then
    command -v plymouth-set-default-theme >/dev/null ||
        die "Install plymouth first: sudo pacman -S plymouth"
    if [ "$theme" = atol ]; then
        [ -f "$source_theme/atol.plymouth" ] || die "Theme not found in $source_theme"
        install -d -m755 "$themes/atol"
        install -m644 "$source_theme"/* "$themes/atol/"
    fi
    [ -f "$themes/$theme/$theme.plymouth" ] || die "Theme not found: $theme"
    has_hook || grep -qE '^HOOKS=.*[( ]kms[ )]' "$hooks" ||
        die "No kms hook in $hooks: add the plymouth hook by hand."
fi

# Copies of the current state, to put back if the rebuild fails.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$hooks" "$work/hooks"
cp "$cmdline" "$work/cmdline"
cp "$uki" "$work/uki"
cp "$preset" "$work/preset"
[ ! -f "$config" ] || cp "$config" "$work/config"

if [ -n "$undo" ]; then
    sed -i -E '/^HOOKS=/ s/ plymouth([ )])/\1/' "$hooks"
    sed -i -E 's/(^| )splash( |$)/\1\2/; s/  +/ /g; s/ $//' "$cmdline"
    sed -i "s|$atol_splash|$arch_splash|" "$preset"
else
    # The rescue image is the last one without the splash.
    if ! has_splash; then
        mkdir -p "${backup%/*}"
        cp "$uki" "$backup.part" # fails here, with nothing changed, if /boot is full
        mv "$backup.part" "$backup"
    fi
    has_hook || sed -i -E '/^HOOKS=/ s/([( ])kms([ )])/\1kms plymouth\2/' "$hooks"
    has_splash || sed -i '1s/$/ splash/' "$cmdline"
    # Without these the kernel and systemd print over the splash. Anything
    # already set is left alone; --undo keeps them (they are harmless).
    for param in quiet loglevel=3 vt.global_cursor_default=0; do
        grep -qE "(^| )${param%%=*}(=| |$)" "$cmdline" || sed -i "1s/\$/ $param/" "$cmdline"
    done
    plymouth-set-default-theme "$theme"
    if [ "$theme" = atol ]; then
        sed -i -E "/^default_options=/ s|--splash [^ \"]+|--splash $atol_splash|" "$preset"
    else
        sed -i "s|$atol_splash|$arch_splash|" "$preset"
    fi
fi

if ! mkinitcpio -P; then
    cp "$work/hooks" "$hooks"
    cp "$work/cmdline" "$cmdline"
    cp "$work/preset" "$preset"
    [ ! -f "$work/config" ] || cp "$work/config" "$config"
    cp "$work/uki" "$uki"
    die "mkinitcpio failed: previous configuration and image restored."
fi

[ -z "$undo" ] || { echo "Done. The splash is off from the next boot."; exit 0; }

# How to get back in when the new image does not boot depends on the bootloader.
if [ -f /boot/loader/loader.conf ]; then
    rescue="If the system does not boot, pick the LTS entry in the boot menu (tools/backup-kernel.sh adds it),
or boot the Arch ISO, mount the EFI partition and copy EFI/atol-backup/arch-linux.efi
over EFI/Linux/arch-linux.efi."
else
    rescue="If the system does not boot, press c in the GRUB menu and type:
  search --file --set=root /EFI/atol-backup/arch-linux.efi
  chainloader /EFI/atol-backup/arch-linux.efi
  boot"
fi

cat <<EOF

Done, theme: $theme. Reboot to see it.
$rescue
then run: sudo sh $(cd "$(dirname "$0")" && pwd)/install-plymouth.sh --undo
EOF
