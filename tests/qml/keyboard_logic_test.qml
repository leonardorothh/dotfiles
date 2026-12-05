import QtQuick
import "../../quickshell/.config/quickshell/services/KeyboardLogic.js" as K

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/keyboard_logic_test.qml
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
        const br = { layout: "br", variant: "" }, us = { layout: "us", variant: "" }, intl = { layout: "us", variant: "intl" };
        check("rotate two", K.rotate([br, us]), [us, br]);
        check("rotate three", K.rotate([br, us, intl]), [us, intl, br]);
        check("rotate one", K.rotate([br]), [br]);
        check("rotate empty", K.rotate([]), []);
        const list = [br, us];
        K.rotate(list);
        check("rotate keeps input", list, [br, us]);
        const available = [{ layout: "us", variant: "", description: "English (US)" }, { layout: "us", variant: "intl", description: "English (intl)" }];
        check("label", K.label(intl, available), "English (intl)");
        check("label no variant key", K.label({ layout: "us" }, available), "English (US)");
        check("label unknown", K.label({ layout: "xx", variant: "y" }, available), "xx (y)");
        check("label unknown plain", K.label(br, available), "br");
        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
