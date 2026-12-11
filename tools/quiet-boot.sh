#!/bin/sh
# Hides the two lines of console text around the login screen. Run with sudo.
#
#   sudo sh tools/quiet-boot.sh          apply
#   sudo sh tools/quiet-boot.sh --undo   put the previous files back
#
# - fsck: the initramfs hook always prints "clean". Without the hook, and with
#   the root mounted read-only first, systemd checks it and logs to the journal.
# - shutdown: "watchdog did not stop!" is critical level; loglevel=2 hides it.
set -eu
hooks=/etc/mkinitcpio.conf
cmdline=/etc/kernel/cmdline
uki=/boot/EFI/Linux/arch-linux.efi
backup=/boot/EFI/atol-backup/arch-linux.efi

die() { echo "$1" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "Run with sudo."
[ -f "$uki" ] || die "$uki not found: this script only knows the UKI setup."

restore() {
    cp "$hooks.atol-orig" "$hooks"
    cp "$cmdline.atol-orig" "$cmdline"
}

case ${1:-} in
--undo)
    [ -f "$hooks.atol-orig" ] && [ -f "$cmdline.atol-orig" ] || die "Nothing to undo."
    restore
    mkinitcpio -P
    exit 0
    ;;
"") ;;
*) die "Unknown option: $1" ;;
esac

# systemd only checks the root when fstab asks for it, and remounts it rw.
awk '$1 !~ /^#/ && $2 == "/" && $4 ~ /(^|,)rw(,|$)/ && $6 == 1 { found = 1 } END { exit !found }' /etc/fstab ||
    die "/etc/fstab: the / line needs the rw option and pass 1."

# The first run keeps the originals; later runs must not overwrite them.
[ -f "$hooks.atol-orig" ] || cp "$hooks" "$hooks.atol-orig"
[ -f "$cmdline.atol-orig" ] || cp "$cmdline" "$cmdline.atol-orig"
if [ ! -f "$backup" ]; then
    mkdir -p "${backup%/*}"
    cp "$uki" "$backup.part" # fails here, with nothing changed, if /boot is full
    mv "$backup.part" "$backup"
fi

sed -i -E '/^HOOKS=/ s/ fsck([ )])/\1/' "$hooks"
sed -i -E 's/(^| )rw( |$)/\1ro\2/; s/(^| )loglevel=[0-9]+/\1loglevel=2/' "$cmdline"

if ! mkinitcpio -P; then
    restore
    cp "$backup" "$uki"
    die "mkinitcpio failed: previous configuration and image restored."
fi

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

Done. Reboot to see it.
$rescue
then run: sudo sh $(cd "$(dirname "$0")" && pwd)/quiet-boot.sh --undo
EOF
