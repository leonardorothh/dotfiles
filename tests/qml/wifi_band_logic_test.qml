import QtQuick
import "../../quickshell/.config/quickshell/services/WifiBandLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/wifi_band_logic_test.qml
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
        check("bands", [2412, 2484, 5180, 5885, 5955, 7115, 900].map(L.bandOf), ["bg", "bg", "a", "a", "6GHz", "6GHz", ""]);
        const text = "*:2427 MHz:My\\:Net\n :5765 MHz:My\\:Net\n :5955 MHz:Other\n :2412 MHz:\n";
        check("scan", L.parseScan(text, "My:Net"), { current: "bg", available: ["bg", "a"] });
        check("scan other", L.parseScan(text, "Other"), { current: "", available: ["6GHz"] });
        const two = { current: "bg", available: ["bg", "a"] };
        check("choices", L.choices(two, "").map(c => c.label), ["Automatic", "2.4 GHz", "5 GHz"]);
        check("one band hides", L.choices({ current: "bg", available: ["bg"] }, ""), []);
        check("lock keeps it", L.choices({ current: "a", available: ["a"] }, "a").map(c => c.value), ["auto", "a"]);
        check("locked band missing from scan", L.choices({ current: "", available: [] }, "6GHz").map(c => c.value), ["auto", "6GHz"]);
        check("labels", ["bg", "a", "6GHz", ""].map(L.label), ["2.4 GHz", "5 GHz", "6 GHz", ""]);
        check("locks", L.parseLocks("u1 a\nu2 \nu3 bg\n"), { u1: "a", u3: "bg" });
        check("errors", [0, 7, 3, 5, 6, 1].map(c => L.errorText(c)), ["", "The band lock could not be removed: set it back to Automatic", "That band did not work: the previous setting is back", "The change failed and the network did not reconnect", "Another band change is still running", "The change failed"]);

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
