import QtQuick
import "../../quickshell/.config/quickshell/services/BatteryLogic.js" as B

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/battery_logic_test.qml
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
        const text = '{"type":"a(udu)","data":[[[300,80.0,2],[200,0.0,0],[100,79.0,1]]]}';
        check("oldest first, gaps dropped", B.parse(text), [{ t: 100, level: 79, charging: true }, { t: 300, level: 80, charging: false }]);
        check("garbage", B.parse("nope"), []);
        check("a long hole splits the line", B.segments([{ t: 0 }, { t: 60 }, { t: 5000 }], 1800).map(s => s.length), [2, 1]);
        check("nothing", B.segments([], 1800), []);

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
