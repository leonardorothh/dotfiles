import QtQuick
import "../../quickshell/.config/quickshell/services/AppsLogic.js" as A

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/apps_logic_test.qml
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
        check("graphical app runs as is", A.launchCommand(["nautilus", "--new-window"], false, "kitty"), ["nautilus", "--new-window"]);
        check("terminal app runs in the terminal", A.launchCommand(["btop"], true, "kitty"), ["kitty", "-e", "btop"]);
        check("terminal command with options", A.launchCommand(["nvim"], true, " foot  -a editor "), ["foot", "-a", "editor", "-e", "nvim"]);
        check("empty setting falls back to kitty", A.launchCommand(["btop"], true, ""), ["kitty", "-e", "btop"]);
        check("unset setting falls back to kitty", A.launchCommand(["btop"], true, undefined), ["kitty", "-e", "btop"]);
        Qt.exit(failures ? 1 : 0);
    }
}
