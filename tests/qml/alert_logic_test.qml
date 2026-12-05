import QtQuick
import "../../quickshell/.config/quickshell/services/AlertLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/alert_logic_test.qml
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
        check("above low", L.batteryStep("none", 50, true, 20, 5), { fired: "none", alert: "" });
        check("hits low", L.batteryStep("none", 20, true, 20, 5), { fired: "low", alert: "low" });
        check("low once", L.batteryStep("low", 18, true, 20, 5), { fired: "low", alert: "" });
        check("hits critical", L.batteryStep("low", 5, true, 20, 5), { fired: "critical", alert: "critical" });
        check("start below both", L.batteryStep("none", 3, true, 20, 5), { fired: "critical", alert: "critical" });
        check("critical once", L.batteryStep("critical", 2, true, 20, 5), { fired: "critical", alert: "" });
        check("charger rearms", L.batteryStep("critical", 3, false, 20, 5), { fired: "none", alert: "" });
        check("recovered rearms", L.batteryStep("low", 25, true, 20, 5), { fired: "none", alert: "" });
        check("above critical rearms critical", L.batteryStep("critical", 10, true, 20, 5), { fired: "low", alert: "" });
        check("not ready", L.batteryStep("none", 0, true, 20, 5), { fired: "none", alert: "" });
        check("not ready keeps state", L.batteryStep("low", 0, true, 20, 5), { fired: "low", alert: "" });
        check("low disabled", L.batteryStep("none", 15, true, 0, 5), { fired: "none", alert: "" });
        check("critical disabled", L.batteryStep("none", 3, true, 20, 0), { fired: "low", alert: "low" });
        check("warn both", L.warnTimeouts(5, 15, 30), { lock: 270, screen: 870 });
        check("warn no lock", L.warnTimeouts(0, 15, 30), { lock: 0, screen: 870 });
        check("warn equal", L.warnTimeouts(5, 5, 30), { lock: 270, screen: 0 });
        check("warn off", L.warnTimeouts(5, 15, 0), { lock: 0, screen: 0 });
        check("warn lead too long", L.warnTimeouts(1, 15, 60), { lock: 0, screen: 840 });
        check("plug", L.plugEvent(true, false), "plug");
        check("unplug", L.plugEvent(false, true), "unplug");
        check("bounced", L.plugEvent(true, true), "");
        Qt.exit(failures);
    }
}
