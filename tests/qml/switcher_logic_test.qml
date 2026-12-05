import QtQuick
import "../../quickshell/.config/quickshell/services/SwitcherLogic.js" as S

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/switcher_logic_test.qml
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
        check("step", S.step(1, 1, 3), 2);
        check("step stops at end", S.step(2, 1, 3), 2);
        check("step stops at start", S.step(0, -1, 3), 0);
        check("step empty", S.step(0, 1, 0), 0);

        const cat = [
            { variant: "frappe", mode: "dark", pair: "latte" },
            { variant: "latte", mode: "light", pair: "mocha" },
            { variant: "mocha", mode: "dark", pair: "latte" }
        ];
        check("variant keeps active", S.variantFor(cat, "dark", "frappe"), "frappe");
        check("variant main of mode", S.variantFor(cat, "dark", ""), "mocha");
        check("variant light", S.variantFor(cat, "light", ""), "latte");
        check("variant no such mode", S.variantFor([{ variant: "nord", mode: "dark", pair: "" }], "light", ""), "nord");
        check("variant unknown active", S.variantFor(cat, "light", "gone"), "latte");
        check("variant empty", S.variantFor([], "dark", ""), "");

        check("variant next", S.stepVariant(cat, "frappe", 1), "latte");
        check("variant stops", S.stepVariant(cat, "mocha", 1), "mocha");
        check("variant from unknown", S.stepVariant(cat, "gone", 1), "latte");
        check("variant step empty", S.stepVariant([], "x", 1), "");

        check("label strips family", S.shortLabel("Catppuccin", "Catppuccin Mocha", "mocha"), "Mocha");
        check("label same as family", S.shortLabel("Nord", "Nord", "nord"), "nord");
        check("label other", S.shortLabel("Nightfox", "Dayfox", "dayfox"), "Dayfox");

        check("wheel notch down moves on", S.wheelSteps(0, -120), { steps: 1, rest: 0 });
        check("wheel notch up moves back", S.wheelSteps(0, 120), { steps: -1, rest: 0 });
        check("wheel accumulates", S.wheelSteps(-80, -50), { steps: 1, rest: -10 });
        check("wheel small", S.wheelSteps(0, -30), { steps: 0, rest: -30 });

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
