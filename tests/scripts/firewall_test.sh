#!/bin/sh
# Run: sh tests/scripts/firewall_test.sh
# services/Firewall.qml against stand-in ufw, systemctl and pkexec and a
# throwaway /etc/ufw: no root, the real firewall is never touched.
. "$(dirname "$0")/qs_harness.sh"

service Firewall.qml
service FirewallLogic.js
singleton_stub services/Settings.qml '    property QtObject network: QtObject {
        property var firewallExceptions: []
    }'

mkdir -p "$tmp/etc"
echo 'ENABLED=no' >"$tmp/etc/ufw.conf"
: >"$tmp/etc/user.rules"
printf 'DEFAULT_INPUT_POLICY="DROP"\nDEFAULT_OUTPUT_POLICY="ACCEPT"\n' >"$tmp/etc/default"
profile="$tmp/my profiles"
printf '[Dev server]\ntitle=Dev server\ndescription=Vite\nports=5173/tcp\n' >"$profile"
printf '[Bad]\nports=80/tcp; touch %s/pwned\n' "$tmp" >"$tmp/bad"

cat >"$tmp/bin/ufw" <<EOF
#!/bin/sh
echo "ufw \$*" >>"$tmp/calls"
rules="$tmp/etc/user.rules"
case "\$1" in
--force) echo ENABLED=yes >"$tmp/etc/ufw.conf" ;;
disable) echo ENABLED=no >"$tmp/etc/ufw.conf" ;;
allow)
    hex=\$(printf %s "\$9" | od -An -tx1 | tr -d ' \n')
    echo "### tuple ### allow \$3 \$7 0.0.0.0/0 any 0.0.0.0/0 in comment=\$hex" >>"\$rules" ;;
delete)
    grep -v "^### tuple ### allow \$4 \$8 " "\$rules" >"\$rules.new"
    mv "\$rules.new" "\$rules" ;;
esac
EOF
printf '#!/bin/sh\necho "systemctl $*" >>"%s/calls"\n' "$tmp" >"$tmp/bin/systemctl"
cat >"$tmp/bin/pkexec" <<EOF
#!/bin/sh
echo pkexec >>"$tmp/calls"
[ -e "$tmp/cancel" ] && exit 126
[ -e "$tmp/race" ] && cat "$tmp/race" >>"$tmp/etc/user.rules"
exec "\$@"
EOF
chmod +x "$tmp/bin/ufw" "$tmp/bin/systemctl" "$tmp/bin/pkexec"

cat >"$tmp/config/shell.qml" <<EOF
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

ShellRoot {
    id: root

    function dump(name) {
        const states = {};
        for (const e of Firewall.exceptions)
            states[e.id] = Firewall.stateOf(e.id);
        console.log("TEST " + name + " " + JSON.stringify({
            installed: Firewall.installed,
            enabled: Firewall.enabled,
            states: states,
            error: Firewall.lastError
        }));
    }

    function mark(text, extra) {
        marker.command = ["sh", "-c", 'echo "## \$1" >>"$tmp/calls"; ' + (extra ?? ":"), "sh", text];
        marker.running = true;
    }

    property var steps: [
        () => { dump("initial"); mark("enable"); },
        () => Firewall.setEnabled(true),
        () => { dump("enable"); mark("ssh on"); },
        () => Firewall.setException("ssh", true),
        () => { dump("ssh on"); mark("ssh off"); },
        () => Firewall.setException("ssh", false),
        () => { dump("ssh off"); mark("import"); },
        () => Firewall.importFile("$profile"),
        () => { dump("import"); mark("cancel", 'touch "$tmp/cancel"'); },
        () => Firewall.setException("imp-dev-server", true),
        () => { dump("cancelled on"); mark("real on", 'rm "$tmp/cancel"'); },
        () => Firewall.setException("imp-dev-server", true),
        () => { dump("real on"); mark("cancel remove", 'touch "$tmp/cancel"'); },
        () => Firewall.remove("imp-dev-server"),
        () => { dump("cancelled remove"); mark("remove", 'rm "$tmp/cancel"'); },
        () => Firewall.remove("imp-dev-server"),
        () => { dump("removed"); mark("bad import"); },
        () => Firewall.importFile("$tmp/bad"),
        () => { dump("bad import"); mark("missing file"); },
        () => Firewall.importFile("$tmp/nope"),
        () => { dump("missing file"); mark("import again"); },
        () => Firewall.importFile("$profile"),
        () => Firewall.setException("imp-dev-server", true),
        () => mark("replace"),
        () => Firewall.importFile("$profile"),
        () => { dump("replaced"); mark("disable"); },
        () => Firewall.setEnabled(false),
        () => { dump("disable"); mark("stale", "printf '### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in\\n' >\"$tmp/etc/user.rules\""); },
        () => Firewall.setException("ssh", true),
        () => { dump("stale"); mark("race on", ': >"$tmp/etc/user.rules"; printf "### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in\\\\n" >"$tmp/race"'); },
        () => Firewall.refresh(),
        () => Firewall.setException("ssh", true),
        () => { dump("race on"); mark("race off", 'rm "$tmp/race"; : >"$tmp/etc/user.rules"'); },
        () => Firewall.setException("ssh", true),
        () => mark("stale off", 'printf "### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in\\\\n" >"$tmp/etc/user.rules"'),
        () => Firewall.setException("ssh", false),
        () => { dump("stale off"); mark("end"); }
    ]

    Process { id: marker }

    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            if (!Firewall.ready || Firewall.busy || marker.running)
                return;
            if (root.steps.length === 0)
                return Qt.quit();
            root.steps.shift()();
        }
    }
}
EOF

export RICE_UFW_DIR="$tmp/etc" RICE_UFW_DEFAULTS="$tmp/etc/default"
run_config 30

# The calls logged between marker $1 and the next one.
between() { awk -v m="## $1" '$0 == m {on = 1; next} /^## / {on = 0} on' "$tmp/calls"; }
# calls <name> <marker> <expected calls>
calls() {
    if [ "$(between "$2")" = "$3" ]; then
        echo "PASS $1"
    else
        echo "FAIL $1: got '$(between "$2")' want '$3'"
        exit 1
    fi
}
off='"states":{"spotify":"off","localsend":"off","ssh":"off"}'

expect initial "TEST initial {\"installed\":true,\"enabled\":false,$off,\"error\":\"\"}"
if [ "$(head -n 1 "$tmp/calls")" = "## enable" ]; then echo "PASS no password to read"; else echo "FAIL read ran a command"; exit 1; fi
expect enable "TEST enable {\"installed\":true,\"enabled\":true,$off,\"error\":\"\"}"
calls "enable calls" enable "pkexec
ufw --force enable
systemctl enable ufw.service"
expect "ssh on" '"ssh":"on"},"error":""}'
calls "ssh on calls" "ssh on" "pkexec
ufw allow proto tcp to any port 22 comment rice:ssh"
expect "ssh off" "TEST ssh off {\"installed\":true,\"enabled\":true,$off,\"error\":\"\"}"
calls "ssh off calls" "ssh off" "pkexec
ufw delete allow proto tcp to any port 22"
expect import '"ssh":"off","imp-dev-server":"off"},"error":""}'
calls "import asks nothing" import ""
expect cancelled 'TEST cancelled on {"installed":true,"enabled":true,"states":{"spotify":"off","localsend":"off","ssh":"off","imp-dev-server":"off"},"error":"Cancelled"}'
expect "cancelled remove keeps it" 'TEST cancelled remove {"installed":true,"enabled":true,"states":{"spotify":"off","localsend":"off","ssh":"off","imp-dev-server":"on"},"error":"Cancelled"}'
expect removed "TEST removed {\"installed\":true,\"enabled\":true,$off,\"error\":\"\"}"
calls "remove closes first" remove "pkexec
ufw delete allow proto tcp to any port 5173"
expect "bad import" "TEST bad import {\"installed\":true,\"enabled\":true,$off,\"error\":\"[Bad]: invalid ports\"}"
[ ! -e "$tmp/pwned" ] && echo "PASS nothing executed" || { echo "FAIL pwned"; exit 1; }
expect "missing file" "TEST missing file {\"installed\":true,\"enabled\":true,$off,\"error\":\"The file cannot be read or is too large\"}"
calls "replace closes the old one" replace "pkexec
ufw delete allow proto tcp to any port 5173"
expect replaced '"imp-dev-server":"off"},"error":""}'
expect disable 'TEST disable {"installed":true,"enabled":false,'
calls "disable calls" disable "pkexec
ufw disable"
expect "stale click" 'TEST stale {"installed":true,"enabled":false,"states":{"spotify":"off","localsend":"off","ssh":"conflict","imp-dev-server":"off"},"error":"The rules changed outside this screen"}'
calls "stale click asks nothing" stale ""
calls "rule added during the prompt is kept" "race on" "pkexec"
expect "race reported" 'TEST race on {"installed":true,"enabled":false,"states":{"spotify":"off","localsend":"off","ssh":"conflict","imp-dev-server":"off"},"error":"The rules changed outside this screen"}'
calls "stale off deletes nothing" "stale off" ""
