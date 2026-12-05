#!/bin/sh
# Run: sh tests/scripts/setting_row_text_test.sh
# SettingRow shows its texts as written: names from imported files, networks
# or devices are never read as markup.
. "$(dirname "$0")/qs_harness.sh"
rm -rf "$tmp/config"
cp -r "$shell_dir" "$tmp/config"
cat >"$tmp/config/shell.qml" <<'EOF'
import QtQuick
import Quickshell
import qs.components

ShellRoot {
    SettingRow {
        id: row
        label: "<b>LABEL</b>"
        description: "<img src=x>DESC"
        descriptionColor: "#ff0000"
    }
    function walk(item) {
        if (item.text === row.label || item.text === row.description)
            console.log("TEST " + (item.text === row.label ? "label " : "description ") + (item.textFormat === Text.PlainText ? "plain" : "markup"));
        if (item.text === row.description)
            console.log("TEST description " + item.color + " " + (item.wrapMode === Text.Wrap ? "wraps anywhere" : "words only"));
        for (const child of item.children)
            walk(child);
    }
    Timer {
        interval: 300
        running: true
        onTriggered: {
            walk(row);
            Qt.quit();
        }
    }
}
EOF
HOME="$tmp/home" run_config 15
expect "label is plain text" "TEST label plain"
expect "description is plain text" "TEST description plain"
expect "description color" "TEST description #ff0000"
expect "long port lists wrap" "wraps anywhere"
