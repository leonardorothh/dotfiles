#!/bin/sh
# System settings taken from the Omarchy analysis (omarchy-analysis/04).
# They live in /etc, so this is the one script of Atol that needs root,
# and nothing runs it for you.
#
#   sh tools/system-tweaks.sh            shows what it would change
#   sudo sh tools/system-tweaks.sh --apply
#   sudo sh tools/system-tweaks.sh --revert
#
# Everything goes into files of its own (50-atol.conf), except faillock,
# which gets a marked block. A restart makes all of it take effect.
# Test hook: ROOT (a folder standing in for /; no systemctl, no root needed).
set -eu
root=${ROOT:-}
etc=$root/etc
mark_begin='# >>> atol system-tweaks'
mark_end='# <<< atol system-tweaks'

case ${1:-} in
'') mode=show ;;
--apply) mode=apply ;;
--revert) mode=revert ;;
*)
    echo "Usage: system-tweaks.sh [--apply|--revert]" >&2
    exit 2
    ;;
esac
if [ "$mode" != show ] && [ -z "$root" ] && [ "$(id -u)" != 0 ]; then
    echo "Run it with sudo." >&2
    exit 1
fi

# file <path under /etc> <mode> <why> ; contents on stdin
file() {
    path=$etc/$1
    content=$(cat)
    case $mode in
    show) printf '\n%s: %s\n%s\n' "/etc/$1" "$3" "$content" | sed '3,$s/^/    /' ;;
    apply)
        mkdir -p "${path%/*}"
        printf '%s\n' "$content" >"$path"
        chmod "$2" "$path"
        echo "wrote /etc/$1"
        ;;
    revert)
        [ -e "$path" ] || return 0
        rm -f "$path"
        echo "removed /etc/$1"
        ;;
    esac
}

file systemd/journald.conf.d/50-atol.conf 644 "keep at most 100 MB of logs" <<'CONF'
[Journal]
SystemMaxUse=100M
CONF

file systemd/system.conf.d/50-atol.conf 644 "a stuck service delays shutdown by 10 s, not 90" <<'CONF'
[Manager]
DefaultTimeoutStopSec=10s
CONF

file systemd/user.conf.d/50-atol.conf 644 "the same for the user's services" <<'CONF'
[Manager]
DefaultTimeoutStopSec=10s
CONF

file systemd/logind.conf.d/50-atol.conf 644 "the screen has up to 15 s to lock before suspending" <<'CONF'
[Login]
InhibitDelayMaxSec=15
CONF

file NetworkManager/conf.d/50-atol.conf 644 "Wi-Fi power saving off (latency spikes, dropped links)" <<'CONF'
[connection]
wifi.powersave = 2
CONF

file NetworkManager/dispatcher.d/50-atol-resync-time 755 "correct the clock as soon as the network is back" <<'CONF'
#!/bin/sh
# systemd-timesyncd does not hear about networks brought up by NetworkManager.
[ "$2" = up ] && [ -n "${IP4_GATEWAY:-}${IP6_GATEWAY:-}" ] &&
    systemctl --no-block try-restart systemd-timesyncd.service
exit 0
CONF

# Hardware fixes: each one first asks whether the hardware is here.
# Realtek 8822CE: "failed to write TX skb" and "failed to do dpk calibration"
# with its power saving on.
if [ "$mode" = revert ] || [ -d "${root:-}/sys/module/rtw88_8822ce" ]; then
    file modprobe.d/50-atol-rtw88.conf 644 "Realtek 8822CE Wi-Fi: no deep sleep (driver errors, dropped links)" <<'CONF'
options rtw88_core disable_lps_deep=Y
options rtw88_pci disable_aspm=Y
CONF
fi

# MediaTek MT7925 / AMD RZ717 (Wi-Fi 7 + Bluetooth): after a warm reboot its
# Bluetooth can stay missing until a full power off. Unloading the driver on
# the way down avoids it. Adapted from Omarchy (MIT license).
has_pci() { # vendor device
    for pci in "${root:-}"/sys/bus/pci/devices/*; do
        [ "$(cat "$pci/vendor" 2>/dev/null)" = "$1" ] && [ "$(cat "$pci/device" 2>/dev/null)" = "$2" ] && return 0
    done
    return 1
}
if [ "$mode" = revert ] || has_pci 0x14c3 0x7925 || has_pci 0x14c3 0x0717; then
    unit=atol-mt7925-bluetooth-shutdown.service
    # Disabled while the file is still there, and not stopped: stopping it now
    # would unload Bluetooth under the running session.
    if [ "$mode" = revert ] && [ -z "$root" ] && [ -e "$etc/systemd/system/$unit" ]; then
        systemctl disable "$unit"
    fi
    file "systemd/system/$unit" 644 "MediaTek MT7925: Bluetooth comes back after a reboot" <<'CONF'
[Unit]
Description=Unload MediaTek MT7925 Bluetooth before shutdown or reboot
Before=bluetooth.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/bin/true
ExecStop=-/usr/bin/modprobe -r btusb btmtk
TimeoutStopSec=3

[Install]
WantedBy=multi-user.target
CONF
    if [ "$mode" = apply ] && [ -z "$root" ]; then
        systemctl daemon-reload
        systemctl enable --now "$unit"
    fi
fi

# Wi-Fi channels and power allowed in the country of the time zone. The file
# comes with wireless-regdb; a country already set there is left alone.
regdom=$etc/conf.d/wireless-regdom
zonetab=${root:-}/usr/share/zoneinfo/zone.tab
zone=$(readlink -f "$etc/localtime" 2>/dev/null | sed 's|.*/zoneinfo/||')
country=
[ -r "$zonetab" ] && country=$(awk -v tz="$zone" '$1 !~ /^#/ && $3 == tz { print $1; exit }' "$zonetab")
case $mode in
show)
    if [ -n "$country" ]; then
        printf '\n/etc/conf.d/wireless-regdom: Wi-Fi rules of %s (from the time zone %s)\n' "$country" "$zone"
        [ -f "$regdom" ] || printf '    (needs the package wireless-regdb)\n'
    fi
    ;;
apply)
    if [ -n "$country" ] && [ -f "$regdom" ] && ! grep -q '^WIRELESS_REGDOM=' "$regdom"; then
        printf '%s\nWIRELESS_REGDOM="%s"\n%s\n' "$mark_begin" "$country" "$mark_end" >>"$regdom"
        echo "updated /etc/conf.d/wireless-regdom ($country)"
    fi
    ;;
revert)
    if [ -f "$regdom" ] && grep -q "^$mark_begin\$" "$regdom"; then
        rest=$(sed "/^$mark_begin\$/,/^$mark_end\$/d" "$regdom")
        printf '%s\n' "$rest" >"$regdom"
        echo "restored /etc/conf.d/wireless-regdom"
    fi
    ;;
esac

# faillock has no drop-in folder.
faillock=$etc/security/faillock.conf
strip_block() { sed "/^$mark_begin\$/,/^$mark_end\$/d" "$faillock"; }
case $mode in
show)
    printf '\n/etc/security/faillock.conf: 10 wrong passwords lock the account for 2 min (now 3 and 10 min)\n    deny = 10\n    unlock_time = 120\n'
    ;;
apply)
    if [ -f "$faillock" ]; then
        rest=$(strip_block)
        printf '%s\n%s\ndeny = 10\nunlock_time = 120\n%s\n' "$rest" "$mark_begin" "$mark_end" >"$faillock"
        echo "updated /etc/security/faillock.conf"
    fi
    ;;
revert)
    if [ -f "$faillock" ] && grep -q "^$mark_begin\$" "$faillock"; then
        rest=$(strip_block)
        printf '%s\n' "$rest" >"$faillock"
        echo "restored /etc/security/faillock.conf"
    fi
    ;;
esac

# Bluetooth LE privacy, so that controllers keep their pairing. main.conf has
# no drop-in folder either, and a value already chosen there is left alone.
bluez=$etc/bluetooth/main.conf
case $mode in
show)
    printf '\n/etc/bluetooth/main.conf: Privacy = device (BLE controllers keep their pairing; LE devices paired before may need pairing again)\n'
    ;;
apply)
    if [ -f "$bluez" ] && ! grep -q '^[[:space:]]*Privacy[[:space:]]*=' "$bluez"; then
        rest=$(awk -v begin="$mark_begin" -v end="$mark_end" '
            { print }
            /^\[General\][[:space:]]*$/ && !done { print begin; print "Privacy = device"; print end; done = 1 }
            END { if (!done) { print "[General]"; print begin; print "Privacy = device"; print end } }
        ' "$bluez")
        printf '%s\n' "$rest" >"$bluez"
        echo "updated /etc/bluetooth/main.conf"
    fi
    ;;
revert)
    if [ -f "$bluez" ] && grep -q "^$mark_begin\$" "$bluez"; then
        rest=$(sed "/^$mark_begin\$/,/^$mark_end\$/d" "$bluez")
        printf '%s\n' "$rest" >"$bluez"
        echo "restored /etc/bluetooth/main.conf"
    fi
    ;;
esac

# Weekly removal of old package versions (keeps the last three).
case $mode in
show) printf '\npaccache.timer: enabled, so the package cache stops growing\n' ;;
apply) [ -n "$root" ] || systemctl enable --now paccache.timer ;;
revert) [ -n "$root" ] || systemctl disable --now paccache.timer ;;
esac

case $mode in
show) printf '\nNothing was changed. Apply with: sudo sh tools/system-tweaks.sh --apply\n' ;;
*) echo "Done. Restart the computer for everything to take effect." ;;
esac
