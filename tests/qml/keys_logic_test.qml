import QtQuick
import "../../quickshell/.config/quickshell/services/KeysLogic.js" as K

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/keys_logic_test.qml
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

    function bind(id, name, category, keys, extra) {
        return Object.assign({ id: id, name: name, category: category, keys: keys }, extra ?? {});
    }

    Component.onCompleted: {
        const arrows = ["left", "right", "up", "down"].map(d => bind("focus." + d, "Focus " + d, "Focus", "SUPER + " + d));
        check("four directions fold", K.rows(arrows).map(r => [r.name, r.combos]), [["Move focus", ["SUPER + ← → ↑ ↓"]]]);

        const moved = arrows.slice(0, 3).concat([bind("focus.down", "Focus down", "Focus", "SUPER + J")]);
        check("a remapped direction stays apart", K.rows(moved).map(r => r.combos[0]), ["SUPER + ← → ↑", "SUPER + J"]);

        check("disabled and unset are left out", K.rows([bind("a", "A", "Shell", "SUPER + A", { disabled: true }), bind("b", "B", "Shell", "")]), []);

        check("one action on two keys is one line", K.rows([bind("a", "Play", "Media", "XF86AudioPlay"), bind("b", "Play", "Media", "XF86AudioPause")]).map(r => r.combos), [["XF86AudioPlay", "XF86AudioPause"]]);

        const groups = K.groups([{ category: "Zed" }, { category: "Windows" }, { category: "Shell" }]);
        check("reading order, unknown last", groups.map(g => g.category), ["Shell", "Windows", "Zed"]);

        const sizes = [20, 5, 5, 5, 20].map((n, i) => ({ category: "c" + i, rows: new Array(n).fill(0) }));
        const cols = K.columns(sizes, 3);
        check("three columns", cols.length, 3);
        check("every group once, in order", [].concat(...cols).map(g => g.category), ["c0", "c1", "c2", "c3", "c4"]);
        check("fewer groups than columns", K.columns(sizes.slice(0, 1), 3).length, 1);
        check("one column takes all", K.columns(sizes, 1)[0].length, 5);

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
