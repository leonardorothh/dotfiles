#!/bin/sh
# Puts linux-lts in the boot menu as a backup kernel. Run with sudo.
#
#   sudo sh tools/backup-kernel.sh          apply
#   sudo sh tools/backup-kernel.sh --undo   put the previous preset back
#
# GRUB and systemd-boot both list the unified images (UKI) in /boot/EFI/Linux.
# GRUB boots the highest file name first, so the name below must sort after
# arch-linux.efi, or the backup kernel becomes the default. systemd-boot picks
# the newest version, which is the main kernel.
# The image is built without autodetect, so it also works as a fallback when
# the hardware or the main image's module selection is the problem.
set -eu
preset=/etc/mkinitcpio.d/linux-lts.preset
uki=/boot/EFI/Linux/arch-backup-lts.efi

die() { echo "$1" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "Run with sudo."
[ -f /boot/EFI/Linux/arch-linux.efi ] || die "Main UKI not found: this script only knows the UKI setup."
[ -f "$preset" ] || die "$preset not found: install linux-lts first."

case ${1:-} in
--undo)
    [ -f "$preset.atol-orig" ] || die "Nothing to undo."
    cp "$preset.atol-orig" "$preset"
    rm -f "$uki"
    mkinitcpio -p linux-lts
    exit 0
    ;;
"") ;;
*) die "Unknown option: $1" ;;
esac

# The first run keeps the original; later runs must not overwrite it.
[ -f "$preset.atol-orig" ] || cp "$preset" "$preset.atol-orig"

cat >"$preset" <<EOF
# mkinitcpio preset for linux-lts, written by tools/backup-kernel.sh
ALL_kver="/boot/vmlinuz-linux-lts"
PRESETS=('default')
default_uki="$uki"
default_options="-S autodetect"
EOF

if ! mkinitcpio -p linux-lts; then
    cp "$preset.atol-orig" "$preset"
    rm -f "$uki" # a partial image must not show up in the menu
    die "mkinitcpio failed: previous preset restored."
fi

echo
ls -lh /boot/EFI/Linux
cat <<EOF

Done. Reboot and pick the second entry in the boot menu once, to check it
boots. "uname -r" must end in -lts. The first entry stays the default.
EOF
