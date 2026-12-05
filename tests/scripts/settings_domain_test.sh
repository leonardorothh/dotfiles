#!/bin/sh
# Run: sh tests/scripts/settings_domain_test.sh
# services/SettingsDomain.qml in a throwaway config: defaults merged with a
# sparse user file, writes that hold only changes, unknown keys kept, a live
# defaults edit, a broken user file left alone.
. "$(dirname "$0")/qs_harness.sh"

service SettingsDomain.qml
service SettingsLogic.js
mkdir -p "$tmp/defaults" "$tmp/user"
cat > "$tmp/defaults/t.json" <<'JSON'
{"size": 10, "name": "a", "list": [1], "proxy": {"mode": "none", "ignore": ["localhost"]}}
JSON
echo '{"size": 12, "old": true}' > "$tmp/user/t.json"

stub shell.qml <<QML
import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    SettingsDomain {
        id: d
        domain: "t"
        dir: "$tmp/user"
        defaultsDir: "$tmp/defaults"
        property int size
        property string name
        property var list
        property QtObject proxy: QtObject {
            property string mode
            property var ignore
        }
    }

    Process {
        id: sh
        function run(script) {
            command = ["sh", "-c", script];
            running = true;
        }
        stdout: SplitParser {
            onRead: line => console.log("TEST " + line)
        }
    }

    property int step: 0
    Timer {
        interval: 400
        repeat: true
        running: true
        onTriggered: {
            const dump = "printf 'file=%s\\\\n' \"\$(tr -d ' \\\\n' < $tmp/user/t.json)\"";
            switch (step++) {
            case 0:
                console.log("TEST start size=" + d.size + " name=" + d.name + " mode=" + d.proxy.mode + " ignore=" + JSON.stringify(d.proxy.ignore));
                d.name = "b";
                d.proxy.mode = "manual";
                break;
            case 1:
                sh.run(dump);
                break;
            case 2:
                d.size = 10;
                break;
            case 3:
                sh.run(dump + "; echo '{\"size\": 10, \"name\": \"z\", \"list\": [2], \"proxy\": {\"mode\": \"none\", \"ignore\": []}}' > $tmp/defaults/t.json");
                break;
            case 4:
                console.log("TEST live name=" + d.name + " list=" + JSON.stringify(d.list) + " ignore=" + JSON.stringify(d.proxy.ignore));
                sh.run("echo '{broken' > $tmp/user/t.json");
                break;
            case 5:
                d.name = "c";
                break;
            case 6:
                sh.run(dump);
                break;
            case 7:
                console.log("TEST end");
                Qt.quit();
            }
        }
    }
}
QML

run_config 10
expect "user value over default" "TEST start size=12 name=a mode=none ignore=[\"localhost\"]"
expect "only changes written, unknown kept" 'TEST file={"size":12,"name":"b","proxy":{"mode":"manual"},"old":true}'
expect "back to default drops the key" 'TEST file={"name":"b","proxy":{"mode":"manual"},"old":true}'
expect "defaults edit applies live" 'TEST live name=b list=[2] ignore=[]'
expect "broken file left alone" 'TEST file={broken'
expect "warned about broken file" "does not parse"
expect "ran to the end" "TEST end"
echo "PASS settings_domain"
