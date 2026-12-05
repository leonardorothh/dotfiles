import QtQuick
import "../../quickshell/.config/quickshell/services/NetworkLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/net_list_test.qml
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
        // Strongest last, to prove the list is sorted here.
        const list = [];
        for (let i = 1; i <= 13; i++)
            list.push({ name: "n" + i, signalStrength: i / 20 });
        const names = r => r.rows.map(n => n.name);

        const top = L.listedNetworks(list, "", false, 10);
        check("strongest ten", names(top), ["n13", "n12", "n11", "n10", "n9", "n8", "n7", "n6", "n5", "n4"]);
        check("total", top.total, 13);
        check("all", L.listedNetworks(list, "", true, 10).rows.length, 13);
        const connected = L.listedNetworks(list, "n13", false, 10);
        check("connected left out", [connected.rows[0].name, connected.rows.length, connected.total], ["n12", 10, 12]);
        check("fewer than ten", names(L.listedNetworks(list.slice(0, 2), "", false, 10)), ["n2", "n1"]);
        check("empty", L.listedNetworks([], "", false, 10), { rows: [], total: 0 });

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
