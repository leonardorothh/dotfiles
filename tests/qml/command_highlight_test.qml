import QtQuick
import "../../quickshell/.config/quickshell/services/CommandHighlight.js" as H

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/command_highlight_test.qml
Item {
    property int failures: 0

    function check(name, got, want) {
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g === w) {
            console.log("PASS " + name);
        } else {
            failures++;
            console.log("FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function kinds(command) {
        return H.tokens(command).filter(t => t.kind !== "space").map(t => t.kind + " " + t.text);
    }

    function plain(markup) {
        return markup.replace(/ ⏎ /g, "\n").replace(/<[^>]*>/g, "").replace(/&nbsp;/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&amp;/g, "&");
    }

    Component.onCompleted: {
        check("simple", kinds("pacman -Syu --noconfirm"), ["command pacman", "option -Syu", "option --noconfirm"]);
        check("pipe starts a command", kinds("cat /etc/x | tee -a y"), ["command cat", "path /etc/x", "operator |", "command tee", "option -a", "word y"]);
        check("redirect does not", kinds("echo a > /etc/y"), ["command echo", "word a", "operator >", "path /etc/y"]);
        check("after env and assignment", kinds("env LANG=C pacman -Q"), ["command env", "word LANG=C", "command pacman", "option -Q"]);
        check("quotes", kinds("sh -c 'rm -rf x; y'"), ["command sh", "option -c", "string 'rm -rf x; y'"]);
        check("open quote", kinds("echo \"abc"), ["command echo", "string \"abc"]);

        const samples = ["pacman -Syu", "sh -c 'a  &&  b' > /tmp/x", "echo \"<b>&amp;</b>\" 'q", "x\ny\tz", "\\ \" ' | ; & < > ( ) $HOME `id`", "  leading and trailing  ", "ünïcode — ok"];
        for (let i = 0; i < samples.length; i++) {
            const s = samples[i];
            check("nothing lost " + i, H.tokens(s).map(t => t.text).join(""), s);
            check("shown as typed " + i, plain(H.markup(s, { command: "#ff0000", string: "#00ff00" })), s.replace(/\t/g, "    "));
        }
        check("markup in the command is text", H.markup("<font color=x>hidden</font>", {}).indexOf("<font"), -1);
        check("long command says it is cut", H.markup("a".repeat(450), {}).endsWith("… (+50)"), true);
        check("empty", H.markup("", {}), "");

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
