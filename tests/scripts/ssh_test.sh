#!/bin/sh
# Run: sh tests/scripts/ssh_test.sh
# services/Ssh.qml against stand-in systemctl and pkexec: no root, the real
# SSH server is never touched.
. "$(dirname "$0")/qs_harness.sh"
service Ssh.qml

state="$tmp/state"
printf 'LoadState=loaded\nActiveState=inactive\nUnitFileState=disabled\n' >"$state"
cat >"$tmp/bin/systemctl" <<EOF
#!/bin/sh
case \$1 in
show) cat "$state" ;;
enable) echo "systemctl \$*" >>"$tmp/calls"; printf 'LoadState=loaded\nActiveState=active\nUnitFileState=enabled\n' >"$state" ;;
disable) echo "systemctl \$*" >>"$tmp/calls"; printf 'LoadState=loaded\nActiveState=inactive\nUnitFileState=disabled\n' >"$state" ;;
esac
EOF
cat >"$tmp/bin/pkexec" <<EOF
#!/bin/sh
echo pkexec >>"$tmp/calls"
[ -e "$tmp/cancel" ] && exit 126
exec "\$@"
EOF
chmod +x "$tmp/bin/systemctl" "$tmp/bin/pkexec"

cat >"$tmp/config/shell.qml" <<EOF
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

ShellRoot {
    id: root

    function dump(name) {
        console.log("TEST " + name + " " + JSON.stringify({
            installed: Ssh.installed,
            on: Ssh.on,
            status: Ssh.status,
            error: Ssh.lastError
        }));
    }

    function run(script) {
        marker.command = ["sh", "-c", script];
        marker.running = true;
    }

    property var steps: [
        () => { dump("initial"); run('echo "## enable" >>"$tmp/calls"'); },
        () => Ssh.setEnabled(true),
        () => { dump("enabled"); run('touch "$tmp/cancel"; echo "## cancel" >>"$tmp/calls"'); },
        () => Ssh.setEnabled(false),
        () => { dump("cancelled"); run('rm "$tmp/cancel"; echo "## disable" >>"$tmp/calls"'); },
        () => Ssh.setEnabled(false),
        () => { dump("disabled"); run('printf "LoadState=loaded\\\\nActiveState=active\\\\nUnitFileState=disabled\\\\n" >"$state"'); },
        () => Ssh.refresh(),
        () => { dump("only running"); run('printf "LoadState=loaded\\\\nActiveState=inactive\\\\nUnitFileState=enabled\\\\n" >"$state"'); },
        () => Ssh.refresh(),
        () => { dump("only at boot"); run('printf "LoadState=not-found\\\\nActiveState=inactive\\\\nUnitFileState=\\\\n" >"$state"'); },
        () => Ssh.refresh(),
        () => { dump("missing"); run('echo "## missing" >>"$tmp/calls"'); },
        () => Ssh.setEnabled(true),
        () => run('echo "## end" >>"$tmp/calls"')
    ]

    Process { id: marker }

    Timer {
        interval: 150
        running: true
        repeat: true
        onTriggered: {
            if (!Ssh.ready || Ssh.busy || marker.running)
                return;
            if (root.steps.length === 0)
                return Qt.quit();
            root.steps.shift()();
        }
    }
}
EOF
run_config 30

state_is() { expect "$1" "TEST $1 {\"installed\":$2,\"on\":$3,\"status\":\"$4\",\"error\":\"$5\"}"; }
between() { awk -v m="## $1" '$0 == m {on = 1; next} /^## / {on = 0} on' "$tmp/calls"; }
calls() {
    if [ "$(between "$2")" = "$3" ]; then
        echo "PASS $1"
    else
        echo "FAIL $1: got '$(between "$2")' want '$3'"
        exit 1
    fi
}
state_is initial true false "Off" ""
if [ "$(head -n 1 "$tmp/calls")" = "## enable" ]; then echo "PASS no password to read"; else echo "FAIL reading ran a command"; exit 1; fi
state_is enabled true true "Running, also after a restart" ""
calls "enable calls" enable "pkexec
systemctl enable --now sshd.service"
state_is cancelled true true "Running, also after a restart" "Cancelled"
state_is disabled true false "Off" ""
calls "disable calls" disable "pkexec
systemctl disable --now sshd.service"
state_is "only running" true true "Running until the next restart" ""
state_is "only at boot" true true "Stopped now, starts at the next restart" ""
state_is missing false false "Install the openssh package to use it" ""
calls "nothing without openssh" missing ""
