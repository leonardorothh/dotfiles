#!/bin/sh
# Run: sh tests/scripts/wifi_secret_test.sh
# Joining a network: the password reaches nmcli on stdin and never as an
# argument; a profile that fails is removed, one that works autoconnects.
# nmcli is a stand-in: the network is not touched.
. "$(dirname "$0")/qs_harness.sh"
service Network.qml
service NetworkLogic.js
uuid=11111111-2222-3333-4444-555555555555
cat >"$tmp/bin/nmcli" <<EOF2
#!/bin/sh
echo "\$*" >>"$tmp/calls"
case "\$*" in
monitor) sleep 5 ;;
*"connection add"*) echo "Connection 'x' ($uuid) successfully added." ;;
*"connection edit"*) cat >>"$tmp/stdin"; [ -e "$tmp/refuse" ] && echo "Error: Failed to save: property is invalid"; exit 0 ;;
*"connection up"*) [ ! -e "$tmp/noup" ] || { echo "Error: Secrets were required, but not provided." >&2; exit 4; } ;;
esac
exit 0
EOF2
chmod +x "$tmp/bin/nmcli"
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Timer {
        interval: 300
        running: true
        onTriggered: Network.connectWithPassword("Home", "s3cret pa$$word")
    }
    Timer {
        interval: 2500
        running: true
        onTriggered: {
            console.log("TEST needs=" + Network.needsPassword + " error=" + Network.lastError.text);
            Qt.quit();
        }
    }
}
QML
failures=0
check() { name=$1; shift; if "$@"; then echo "PASS $name"; else echo "FAIL $name"; failures=1; fi; }
called() { grep -q -- "$1" "$tmp/calls"; }
not_called() { ! called "$1"; }
log() { grep -aq -- "$1" "$tmp/qs.log"; }
reset() { rm -f "$tmp/calls" "$tmp/stdin" "$tmp/refuse" "$tmp/noup"; }

reset
run_config
check "works: password on stdin" grep -qF 'set wifi-sec.psk s3cret pa$$word' "$tmp/stdin"
check "works: password never an argument" not_called s3cret
check "works: added without autoconnect" called "connection add .* connection.autoconnect no"
check "works: brought up" called "connection up uuid $uuid"
check "works: autoconnects afterwards" called "connection modify uuid $uuid connection.autoconnect yes"
check "works: profile kept" not_called "connection delete"
check "works: no error" log "TEST needs= error=$"

reset
: >"$tmp/noup"
run_config
check "wrong password: profile removed" called "connection delete uuid $uuid"
check "wrong password: asked again" log "TEST needs=Home error=Wrong password"
check "wrong password: no autoconnect" not_called "autoconnect yes"

reset
: >"$tmp/refuse"
run_config
check "refused secret: profile removed" called "connection delete uuid $uuid"
check "refused secret: not brought up" not_called "connection up"
check "refused secret: password not logged" sh -c "! grep -aq s3cret '$tmp/qs.log'"

[ $failures = 0 ] || tail -n 20 "$tmp/qs.log"
exit $failures
