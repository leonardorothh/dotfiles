#!/bin/sh
# Run: sh tests/scripts/system_tweaks_test.sh
# tools/system-tweaks.sh against a throwaway folder standing in for /.
script="$(cd "$(dirname "$0")/../.." && pwd)/tools/system-tweaks.sh"
dir=$(mktemp -d) || exit 1
trap 'rm -rf "$dir"' EXIT
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
not() { ! "$@"; }
faillock=$dir/etc/security/faillock.conf
mkdir -p "$dir/etc/security"
printf '# deny = 3\nsilent\n' >"$faillock"
cp "$faillock" "$dir/original"

realtek=$dir/etc/modprobe.d/50-atol-rtw88.conf
ROOT=$dir sh "$script" --apply >/dev/null
check "no Realtek card: no driver options" not test -e "$realtek"
mkdir -p "$dir/sys/module/rtw88_8822ce"
ROOT=$dir sh "$script" --apply >/dev/null
check "Realtek card: driver options" grep -q disable_lps_deep=Y "$realtek"
rm -r "$dir/sys"
ROOT=$dir sh "$script" --revert >/dev/null
check "revert removes them without the card" not test -e "$realtek"
rm -rf "$dir/etc/systemd" "$dir/etc/NetworkManager" "$dir/etc/modprobe.d"
cp "$dir/original" "$faillock"

mkdir -p "$dir/etc/conf.d" "$dir/usr/share/zoneinfo/America"
: >"$dir/usr/share/zoneinfo/America/Sao_Paulo"
printf '#comment\nBR\t-2332-04637\tAmerica/Sao_Paulo\tBrazil\n' >"$dir/usr/share/zoneinfo/zone.tab"
ln -s "$dir/usr/share/zoneinfo/America/Sao_Paulo" "$dir/etc/localtime"
regdom=$dir/etc/conf.d/wireless-regdom
printf '#WIRELESS_REGDOM="US"\n' >"$regdom"
ROOT=$dir sh "$script" --apply >/dev/null
check "regdom: country of the time zone" grep -q '^WIRELESS_REGDOM="BR"$' "$regdom"
ROOT=$dir sh "$script" --revert >/dev/null
check "regdom: reverted" not grep -q '^WIRELESS_REGDOM=' "$regdom"
echo 'WIRELESS_REGDOM="PT"' >>"$regdom"
ROOT=$dir sh "$script" --apply >/dev/null
check "regdom: a chosen country stays" not grep -q '"BR"' "$regdom"
ROOT=$dir sh "$script" --revert >/dev/null
rm -rf "$dir/etc/systemd" "$dir/etc/NetworkManager" "$dir/etc/modprobe.d" "$dir/etc/conf.d"
cp "$dir/original" "$faillock"

check "show succeeds" sh -c "ROOT=$dir sh '$script' >'$dir/out'"
check "show changes nothing" cmp -s "$faillock" "$dir/original"
check "show writes no files" not test -e "$dir/etc/systemd"

ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "apply: drop-in" grep -q '^SystemMaxUse=100M$' "$dir/etc/systemd/journald.conf.d/50-atol.conf"
check "apply: dispatcher runs" test -x "$dir/etc/NetworkManager/dispatcher.d/50-atol-resync-time"
check "apply: dispatcher is valid sh" sh -n "$dir/etc/NetworkManager/dispatcher.d/50-atol-resync-time"
check "apply: faillock" grep -q '^deny = 10$' "$faillock"
check "apply: faillock keeps what was there" grep -q '^silent$' "$faillock"

ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "apply twice: one block" test "$(grep -c '^deny = 10$' "$faillock")" = 1

ROOT=$dir sh "$script" --revert >/dev/null || failures=1
check "revert: faillock as before" cmp -s "$faillock" "$dir/original"
check "revert: drop-ins gone" not test -e "$dir/etc/systemd/journald.conf.d/50-atol.conf"
mkdir -p "$dir/etc/bluetooth"
bluez=$dir/etc/bluetooth/main.conf
printf '[General]\n#Privacy = off\n\n[BR]\n' >"$bluez"
cp "$bluez" "$dir/bluez-original"
ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "bluetooth: privacy under [General]" test "$(sed -n 3p "$bluez")" = "Privacy = device"
ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "bluetooth: apply twice, one line" test "$(grep -c '^Privacy = device$' "$bluez")" = 1
ROOT=$dir sh "$script" --revert >/dev/null || failures=1
check "bluetooth: reverted" cmp -s "$bluez" "$dir/bluez-original"
printf '[General]\nPrivacy = off\n' >"$bluez"
ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "bluetooth: a chosen value stays" not grep -q '^Privacy = device$' "$bluez"
ROOT=$dir sh "$script" --revert >/dev/null || failures=1

unit=$dir/etc/systemd/system/atol-mt7925-bluetooth-shutdown.service
ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "no MT7925: no service" not test -e "$unit"
mkdir -p "$dir/sys/bus/pci/devices/0000:01:00.0"
echo 0x14c3 >"$dir/sys/bus/pci/devices/0000:01:00.0/vendor"
echo 0x7925 >"$dir/sys/bus/pci/devices/0000:01:00.0/device"
ROOT=$dir sh "$script" --apply >/dev/null || failures=1
check "MT7925: service written" grep -q '^ExecStop=-/usr/bin/modprobe -r btusb btmtk$' "$unit"
rm -r "$dir/sys"
ROOT=$dir sh "$script" --revert >/dev/null || failures=1
check "MT7925: revert removes it without the card" not test -e "$unit"

check "bad option" not sh -c "ROOT=$dir sh '$script' --nope 2>/dev/null"

exit $failures
