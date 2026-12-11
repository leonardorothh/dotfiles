#!/bin/sh
# Run: sh tests/scripts/greeter_auth_test.sh
# The real modules/greeter/GreeterAuth.qml against tools/greeter/fake-greetd.py:
# a wrong password is rejected, a second question from PAM is shown, and the
# right answers start the chosen session.
. "$(dirname "$0")/qs_harness.sh"
mkdir -p "$tmp/config/modules/greeter"
cp "$shell_dir/modules/greeter/GreeterAuth.qml" "$tmp/config/modules/greeter/"
singleton_stub config/Appearance.qml '    property var anim: ({ slow: 10, unlock: 10 })
    property var lock: ({ hideFieldMs: 1000 })'
stub shell.qml <<'QML'
import QtQuick
import Quickshell
import qs.modules.greeter

ShellRoot {
    id: shell
    property int step: 0

    GreeterAuth {
        id: auth
        user: "ana"
        command: ["/bin/fish", "-l", "-c", "exec start-hyprland"]
        environment: ["XDG_SESSION_TYPE=wayland"]
        onAccepted: console.log("TEST accepted")
    }
    function type(text) {
        auth.password = text;
        auth.submit();
    }
    // Each step runs once the previous answer is in.
    Timer {
        interval: 700
        repeat: true
        running: true
        onTriggered: {
            console.log("TEST step " + shell.step + " failures=" + auth.failures + " busy=" + auth.busy + " error=[" + auth.error + "] prompt=[" + auth.prompt + "]");
            switch (shell.step++) {
            case 0:
                shell.type("wrong");
                break;
            case 1:
                shell.type("atol");
                break;
            case 2:
                shell.type("123456");
                break;
            default:
                Qt.quit();
            }
        }
    }
}
QML
python3 -I "$repo/tools/greeter/fake-greetd.py" "$tmp/greetd.sock" atol 123456 >"$tmp/greetd.log" &
server=$!
trap 'kill "$server" 2>/dev/null; rm -rf "$tmp"' EXIT
sleep 0.5
GREETD_SOCK=$tmp/greetd.sock run_config
expect "wrong password" "TEST step 1 failures=1 busy=false error=[Wrong password] prompt=[]"
expect "second question" "TEST step 2 failures=1 busy=false error=[] prompt=[Code:]"
expect "accepted" "TEST accepted"
cat "$tmp/greetd.log" >>"$tmp/qs.log"
expect "starts the session" '"cmd": ["/bin/fish", "-l", "-c", "exec start-hyprland"], "env": ["XDG_SESSION_TYPE=wayland"]'
