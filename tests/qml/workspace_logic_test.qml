import QtQuick
import "../../quickshell/.config/quickshell/services/WorkspaceLogic.js" as W

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/workspace_logic_test.qml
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

    Component.onCompleted: {
        check("state file", W.parseBlocks("0\teDP-1\tLenovo 1\n1\t\tOld TV\n2\tHDMI-A-1\tAcme\n"), { "eDP-1": 0, "HDMI-A-1": 2 });
        check("empty file", W.parseBlocks(""), {});
        check("global", W.dots([1, 2, 7], 2, 5, -1), { base: 0, count: 7, active: 2 });
        check("first block", W.dots([1, 2, 11], 1, 5, 0), { base: 0, count: 5, active: 1 });
        check("second block", W.dots([1, 11, 17], 11, 5, 1), { base: 10, count: 7, active: 1 });
        check("a guest has no dot", W.dots([1, 23], 23, 5, 0), { base: 0, count: 5, active: 0 });
        check("never over ten", W.dots([20], 20, 12, 1), { base: 10, count: 10, active: 10 });

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
