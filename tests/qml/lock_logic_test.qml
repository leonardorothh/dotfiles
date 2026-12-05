import QtQuick
import "../../quickshell/.config/quickshell/modules/lock/LockLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/lock_logic_test.qml
Item {
    property int failures: 0

    function check(name, state, want) {
        const got = L.view(Object.assign({
            revealed: false,
            unlocking: false,
            latest: "alert",
            alert: false,
            preempts: false,
            osdActive: false
        }, state));
        if (got === want) {
            console.log("PASS " + name);
        } else {
            failures++;
            console.log("FAIL " + name + ": got " + got + " want " + want);
        }
    }

    function repeat(name, isRepeat, key, want) {
        const got = L.acceptsKey(isRepeat, key);
        if (got === want) {
            console.log("PASS " + name);
        } else {
            failures++;
            console.log("FAIL " + name + ": got " + got + " want " + want);
        }
    }

    Component.onCompleted: {
        check("idle", {}, "rest");
        check("typing", { revealed: true, latest: "password" }, "password");
        check("unlocking folds", { revealed: true, latest: "password", unlocking: true }, "rest");
        check("typing over countdown", { revealed: true, latest: "password", alert: true, preempts: true }, "password");
        check("new alert while typing", { revealed: true, latest: "alert", alert: true }, "alert");
        check("alert ended", { revealed: true, latest: "alert" }, "password");
        check("dismissed during countdown", { latest: "password", alert: true, preempts: true }, "alert");
        check("lingering alert at rest", { latest: "password", alert: true }, "alert");
        check("osd over typing", { revealed: true, latest: "osd", osdActive: true }, "osd");
        check("osd over plain alert", { latest: "osd", osdActive: true, alert: true }, "osd");
        check("countdown beats osd", { latest: "osd", osdActive: true, alert: true, preempts: true }, "alert");
        check("osd expired while typing", { revealed: true, latest: "osd" }, "password");
        check("alert after expired osd", { latest: "osd", alert: true }, "alert");
        repeat("typed key", false, Qt.Key_A, true);
        repeat("held key does not type", true, Qt.Key_A, false);
        repeat("held return does not submit", true, Qt.Key_Return, false);
        repeat("held backspace clears", true, Qt.Key_Backspace, true);
        repeat("held delete clears", true, Qt.Key_Delete, true);
        Qt.exit(failures);
    }
}
