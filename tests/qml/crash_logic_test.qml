import QtQuick
import "../../quickshell/.config/quickshell/services/CrashLogic.js" as C

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/crash_logic_test.qml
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

    function line(fields) {
        return JSON.stringify(fields);
    }

    Component.onCompleted: {
        const crash = { MESSAGE_ID: C.coredumpId, _UID: "1000", COREDUMP_UID: "1000", COREDUMP_EXE: "/usr/lib/firefox/firefox", COREDUMP_COMM: "GeckoMain" };
        check("crash", C.parse(line(crash), "1000"), { type: "crash", name: "firefox" });
        check("crash of another user", C.parse(line(crash), "1001"), null);
        check("crash without a path", C.parse(line(Object.assign({}, crash, { COREDUMP_EXE: "" })), "1000"), { type: "crash", name: "GeckoMain" });
        check("oom", C.parse(line({ MESSAGE_ID: C.oomKillId, _UID: "1000", USER_UNIT: "app-Hyprland-kitty-1234.scope" }), "1000"), { type: "oom", name: "kitty" });
        check("oomd", C.parse(line({ MESSAGE_ID: C.oomdKillId, _UID: "1000", USER_UNIT: "app-flatpak-org.mozilla.firefox-99.scope" }), "1000"), { type: "oom", name: "firefox" });
        check("escaped unit", C.unitName("app-brave\\x2dorigin@12.service"), "brave-origin");
        check("slice ignored", C.parse(line({ MESSAGE_ID: C.oomdKillId, _UID: "1000", USER_UNIT: "app.slice" }), "1000"), null);
        check("other message", C.parse(line({ MESSAGE_ID: "x", _UID: "1000" }), "1000"), null);
        check("not json", C.parse("hello", "1000"), null);

        const seen = {};
        const a = { type: "crash", name: "x" };
        check("first", C.accept(seen, a, 1000), true);
        check("repeat", C.accept(seen, a, 20000), false);
        check("later", C.accept(seen, a, 70000), true);
        check("oom", C.accept(seen, { type: "oom", name: "y" }, 100000), true);
        check("crash caused by the oom kill", C.accept(seen, { type: "crash", name: "y" }, 105000), false);
        check("unrelated crash later", C.accept(seen, { type: "crash", name: "y" }, 130000), true);

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
