import QtQuick
import "../../quickshell/.config/quickshell/services/SettingsLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/settings_logic_test.qml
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
        const d = {
            size: 10,
            on: true,
            name: "a",
            list: [1, 2],
            apps: {},
            proxy: { mode: "none", ignore: ["localhost"] }
        };
        const g = { proxy: {} };
        const warnings = [];
        const warn = (path, msg) => warnings.push(path + ": " + msg);

        check("equal numbers", L.equal(0.72, 0.72), true);
        check("equal lists", L.equal([1, { a: 2 }], [1, { a: 2 }]), true);
        check("list order matters", L.equal([1, 2], [2, 1]), false);
        check("objects any key order", L.equal({ a: 1, b: 2 }, { b: 2, a: 1 }), true);
        check("extra key differs", L.equal({ a: 1 }, { a: 1, b: 2 }), false);
        check("list is not object", L.equal([], {}), false);

        check("no user file", L.effective(d, {}, g, warn), d);
        check("user value wins", L.effective(d, { size: 12 }, g, warn).size, 12);
        check("group merges by key", L.effective(d, { proxy: { mode: "manual" } }, g, warn).proxy, { mode: "manual", ignore: ["localhost"] });
        check("free map replaced whole", L.effective({ apps: { x: 1 } }, { apps: { y: 2 } }, {}, warn).apps, { y: 2 });
        check("list replaced whole", L.effective(d, { list: [3] }, g, warn).list, [3]);
        check("unknown user key not applied", Object.keys(L.effective(d, { extra: 1 }, g, warn)).includes("extra"), false);
        check("wrong kind uses default", L.effective(d, { size: "big", list: {} }, g, warn).size, 10);
        check("wrong kind warned", warnings, ["size: expected number, got string, default used", "list: expected list, got object, default used"]);

        check("all default writes nothing", L.sparse(d, d, {}, g), {});
        check("only changed keys", L.sparse(Object.assign({}, d, { size: 12, name: "b" }), d, {}, g), { size: 12, name: "b" });
        check("back to default drops key", L.sparse(d, d, { size: 12 }, g), {});
        check("group writes changed keys only", L.sparse(Object.assign({}, d, { proxy: { mode: "manual", ignore: ["localhost"] } }), d, {}, g), { proxy: { mode: "manual" } });
        check("free map whole", L.sparse(Object.assign({}, d, { apps: { s: { mode: "block" } } }), d, {}, g), { apps: { s: { mode: "block" } } });
        check("unknown user keys kept", L.sparse(d, d, { old: 1, proxy: { extra: 2 } }, g), { proxy: { extra: 2 }, old: 1 });
        check("text form", L.text({ a: 1 }), "{\n    \"a\": 1\n}\n");

        check("untouched draft follows", L.follow({ a: 1 }, { a: 1 }, { a: 2 }), { a: 2 });
        check("edited key stays, others follow", L.follow({ a: 1, b: 1 }, { a: 5, b: 1 }, { a: 2, b: 3 }), { a: 5, b: 3 });
        check("nested groups follow key by key", L.follow({ g: { x: 1, y: 1 } }, { g: { x: 9, y: 1 } }, { g: { x: 1, y: 2 } }), { g: { x: 9, y: 2 } });
        check("a key added by the draft stays", L.follow({}, { a: 1 }, {}), { a: 1 });
        check("a key removed from the file goes", L.follow({ a: 1, b: 1 }, { a: 1, b: 1 }, { a: 1 }), { a: 1 });
        check("an edited list stays", L.follow([1], [1, 2], [3]), [1, 2]);
        check("a flat value follows", L.follow("a", "a", "b"), "b");
        check("a flat edit stays", L.follow("a", "c", "b"), "c");

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
