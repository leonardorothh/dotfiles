import QtQuick
import "../../quickshell/.config/quickshell/services/DockLogic.js" as D

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/dock_logic_test.qml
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
        const resolve = c => ({ kitty: "kitty", firefox: "firefox" })[c] ?? "";
        const exists = id => ["kitty", "firefox", "code"].includes(id);
        const wins = [{ ref: "w1", appId: "firefox" }, { ref: "w2", appId: "odd" }, { ref: "w3", appId: "firefox" }, { ref: "w4", appId: "other" }];
        check("pinned first, missing skipped, classes apart",
            D.buildItems(["kitty", "gone"], wins, resolve, exists, ["class:odd", "firefox", "class:other"]).map(i => [i.key, i.id, i.pinned, i.windows]),
            [["kitty", "kitty", true, []], ["class:odd", "", false, ["w2"]], ["firefox", "firefox", false, ["w1", "w3"]], ["class:other", "", false, ["w4"]]]);
        check("apps missing from the order go last", D.buildItems([], wins, resolve, exists, ["class:other"]).map(i => i.key), ["class:other", "firefox", "class:odd"]);
        check("pinned running app appears once", D.buildItems(["firefox"], wins.slice(0, 1), resolve, exists, ["firefox"]).length, 1);
        check("empty class", D.buildItems([], [{ ref: "w", appId: "" }], resolve, exists, [])[0].id, "");
        check("keys of windows", D.windowKeys(wins, resolve), ["firefox", "class:odd", "class:other"]);
        check("order", D.mergeOrder(["a", "b", "c"], ["d", "c", "a"]), ["a", "c", "d"]);
        check("cycle", [D.nextWindow(["a", "b"], "a", "a"), D.nextWindow(["a", "b"], "b", "a"), D.nextWindow(["a", "b"], "x", "b"), D.nextWindow(["a", "b"], null, "gone"), D.nextWindow([], null, null)], ["b", "a", "b", "a", null]);
        check("clean pinned", [D.cleanPinned("kitty"), D.cleanPinned(["a", 3, "", "a", "b"])], [[], ["a", "b"]]);
        check("pin, move, unpin", [D.pinAt(["a", "b"], "c", 1), D.pinAt(["a", "b", "c"], "c", 0), D.pinAt(["a"], "b", 99), D.unpin(["a", "b"], "a")], [["a", "c", "b"], ["c", "a", "b"], ["a", "b"], ["b"]]);
        const here = id => id !== "gone";
        check("drop index counts visible pins only", [D.pinVisible(["gone", "a", "b"], "b", 0, here), D.pinVisible(["a", "gone", "b"], "c", 1, here), D.pinVisible(["a", "gone"], "c", 5, here)],
            [["gone", "b", "a"], ["a", "gone", "c", "b"], ["a", "gone", "c"]]);
        check("ranges", [D.sanitize("iconSize", 99), D.sanitize("magnification", 0.2), D.sanitize("mode", "x"), D.sanitize("position", 3), D.parse("position", "left"), D.parse("enabled", "false"), D.parse("iconSize", "")], [56, 1, "dynamic", "bottom", "left", false, 40]);
        check("no pointer", D.magnify([20, 68], null, 40, 48, 1.5), [40, 40]);
        check("peak, falloff, outside", D.magnify([0, 60, 120], 0, 40, 48, 1.5).map(Math.round), [60, 50, 40]);
        check("fit", [D.fitSize(40, 5, 700, 8, 8), D.fitSize(40, 20, 700, 8, 8), D.fitSize(40, 200, 700, 8, 8)], [40, 26, 16]);
        check("resting places", D.place([40, 40], [40, 40], 8, 100, null), [100, 148]);
        check("the point under the pointer stays put", [D.place([40, 40], [60, 40], 8, 100, 120), D.place([40, 40], [40, 60], 8, 100, 168)], [[90, 158], [90, 138]]);
        check("pointer past the ends", [D.place([40, 40], [40, 60], 8, 100, 500), D.place([40, 40], [60, 40], 8, 100, 0)], [[80, 128], [100, 168]]);
        check("drop in the pinned group", [D.dropIndex([100, 148], 60, 76, 172), D.dropIndex([100, 148], 90, 76, 172), D.dropIndex([100, 148], 120, 76, 172), D.dropIndex([100, 148], 160, 76, 172), D.dropIndex([100, 148], 173, 76, 172)], [-1, 0, 1, 2, -1]);
        check("drop with no other pin", [D.dropIndex([], 80, 76, 124), D.dropIndex([], 200, 76, 124)], [0, -1]);
        check("edge distance and full width", [D.defaults.edgeGap, D.defaults.fullWidth, D.sanitize("edgeGap", -4), D.sanitize("edgeGap", 999), D.parse("edgeGap", "0"), D.parse("fullWidth", "true")], [6, false, 0, 120, 0, true]);
        check("own opacity", [D.defaults.customOpacity, D.defaults.opacity, D.sanitize("opacity", 0), D.sanitize("opacity", 3), D.sanitize("opacity", "x"), D.parse("opacity", "0.5"), D.parse("customOpacity", "true")], [false, 0.72, 0.3, 1, 0.72, 0.5, true]);

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
