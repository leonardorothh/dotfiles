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

export ATOL_UFW_DIR="$tmp/etc" ATOL_UFW_DEFAULTS="$tmp/etc/default"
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
ufw allow proto tcp to any port 22 comment atol:ssh"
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
expect "missing file" "TEST missing file {\"installed\":true,\"enabled\":true,$off,\"error\":\"File not found\"}"
calls "replace closes the old one" replace "pkexec
ufw delete allow proto tcp to any port 5173"
expect replaced '"imp-dev-server":"off"},"error":""}'
expect disable 'TEST disable {"installed":true,"enabled":false,'
calls "disable calls" disable "pkexec
ufw disable
systemctl disable ufw.service"
expect "stale click" 'TEST stale {"installed":true,"enabled":false,"states":{"spotify":"off","localsend":"off","ssh":"conflict","imp-dev-server":"off"},"error":"The rules changed outside this screen"}'
calls "stale click asks nothing" stale ""
calls "rule added during the prompt is kept" "race on" "pkexec"
expect "race reported" 'TEST race on {"installed":true,"enabled":false,"states":{"spotify":"off","localsend":"off","ssh":"conflict","imp-dev-server":"off"},"error":"The rules changed outside this screen"}'
calls "stale off deletes nothing" "stale off" ""

# ---- Second run: partial failure, authorization, ~, root-only files ----
rm -f "$tmp/calls" "$tmp/cancel" "$tmp/race"
mkdir -p "$tmp/home"
printf '[Home]\nports=7000/tcp\n' >"$tmp/home/mine"
head -c 70000 /dev/zero >"$tmp/big"
: >"$tmp/etc/user.rules"
echo 'ENABLED=yes' >"$tmp/etc/ufw.conf"
mv "$tmp/bin/ufw" "$tmp/bin/ufw.real"
cat >"$tmp/bin/ufw" <<END
#!/bin/sh
if [ -e "$tmp/fail-udp" ] && [ "\$1 \$3" = "allow udp" ]; then
    echo "ufw \$*" >>"$tmp/calls"; echo "ERROR: boom" >&2; exit 1
fi
exec "$tmp/bin/ufw.real" "\$@"
END
cat >"$tmp/bin/pkexec" <<END
#!/bin/sh
echo pkexec >>"$tmp/calls"
[ -e "$tmp/deny" ] && exit 127
# "root" can read the file the test locked
if [ -e "$tmp/locked" ]; then chmod 644 "$tmp/etc/user.rules"; "\$@"; r=\$?; chmod 000 "$tmp/etc/user.rules"; exit \$r; fi
exec "\$@"
END
chmod +x "$tmp/bin/ufw" "$tmp/bin/pkexec"

cat >"$tmp/config/shell.qml" <<END
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

ShellRoot {
    id: root

    function dump(name) {
        console.log("TEST " + name + " " + JSON.stringify({
            locked: Firewall.locked,
            known: Firewall.known,
            ssh: Firewall.stateOf("ssh"),
            spotify: Firewall.stateOf("spotify"),
            home: Firewall.stateOf("imp-home"),
            error: Firewall.lastError
        }));
    }

    function mark(text, extra) {
        marker.command = ["sh", "-c", 'echo "## \$1" >>"$tmp/calls"; ' + (extra ?? ":"), "sh", text];
        marker.running = true;
    }

    property var steps: [
        () => mark("rollback", 'touch "$tmp/fail-udp"'),
        () => Firewall.setException("spotify", true),
        () => { dump("rollback"); mark("denied", 'rm "$tmp/fail-udp"; touch "$tmp/deny"'); },
        () => Firewall.setException("ssh", true),
        () => { dump("denied"); mark("home", 'rm "$tmp/deny"'); },
        () => Firewall.importFile("~/mine"),
        () => { dump("home"); mark("big"); },
        () => Firewall.importFile("$tmp/big"),
        () => { dump("big"); mark("gone"); },
        () => Firewall.importFile("$tmp/nope"),
        () => { dump("gone"); mark("lock", 'chmod 000 "$tmp/etc/user.rules"; touch "$tmp/locked"'); },
        () => Firewall.refresh(),
        () => { dump("locked"); mark("unlock"); },
        () => Firewall.unlock(),
        () => { dump("unlocked"); mark("locked on"); },
        () => Firewall.setException("ssh", true),
        () => { dump("locked on"); mark("locked off"); },
        () => Firewall.setException("ssh", false),
        () => { dump("locked off"); mark("end"); }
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
END
HOME="$tmp/home" run_config 30
chmod 644 "$tmp/etc/user.rules"

# state <name> <locked> <known> <ssh> <imp-home> <error>
state() { expect "$1" "TEST $1 {\"locked\":$2,\"known\":$3,\"ssh\":\"$4\",\"spotify\":\"off\",\"home\":\"$5\",\"error\":\"$6\"}"; }
state rollback false true off off "ERROR: boom"
calls "rollback removes what was added" rollback "pkexec
ufw allow proto tcp to any port 57621 comment atol:spotify
ufw allow proto udp to any port 57621 comment atol:spotify
ufw delete allow proto tcp to any port 57621"
state denied false true off off "Not authorized"
state home false true off off ""
state big false true off off "The file is larger than 64 KiB"
state gone false true off off "File not found"
# a refresh is not an action: the last error stays on screen
state locked true false off off "File not found"
calls "locked asks nothing by itself" lock ""
state unlocked true true off off ""
state "locked on" true true on off ""
calls "locked on asks once" "locked on" "pkexec
ufw allow proto tcp to any port 22 comment atol:ssh"
state "locked off" true true off off ""
calls "locked off asks once" "locked off" "pkexec
ufw delete allow proto tcp to any port 22"
