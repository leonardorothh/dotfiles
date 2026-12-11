import QtQuick
import "../../quickshell/.config/quickshell/services/BluetoothLogic.js" as B

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/bluetooth_logic_test.qml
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
        check("named", B.hasHumanName({ name: "WH-1000XM4" }), true);
        check("device name only", B.hasHumanName({ name: "", deviceName: "Mouse" }), true);
        check("unnamed", B.hasHumanName({ name: "" }), false);
        check("address as name", B.hasHumanName({ name: "AA-BB-CC-11-22-33" }), false);
        check("uuid as name", B.hasHumanName({ name: "0000180f-0000-1000-8000-00805f9b34fb" }), false);
        check("hex id as name", B.hasHumanName({ name: "0xFEED" }), false);

        check("headphones are audio", B.isAudio({ icon: "audio-headset" }), true);
        check("a mouse is not", B.isAudio({ icon: "input-mouse" }), false);

        const nodes = [
            { name: "alsa_output.pci-0000_00_1f.3", isSink: true, isStream: false },
            { name: "bluez_input.AA_BB_CC_11_22_33", isSink: false, isStream: false },
            { name: "bluez_output.AA_BB_CC_11_22_33.1", isSink: true, isStream: false }
        ];
        check("its sink", B.sinkFor(nodes, "AA:BB:CC:11:22:33")?.name, "bluez_output.AA_BB_CC_11_22_33.1");
        check("another device", B.sinkFor(nodes, "AA:BB:CC:11:22:44"), null);
        check("no address", B.sinkFor(nodes, ""), null);

        check("new ones", B.arrived(["a"], ["a", "b"]), ["b"]);
        check("one left", B.arrived(["a", "b"], ["b"]), []);

        const dev = (address, name, pairing) => ({ address: address, name: name, pairing: !!pairing });
        const buds = [dev("01", "Buds"), dev("02", "Buds"), dev("03", "Mouse")];
        check("same name folds", B.discoveryRows(buds, {}, "").map(r => r.key), ["group:Buds", "03"]);
        check("group count", B.discoveryRows(buds, {}, "")[0].count, 2);
        check("open group lists members", B.discoveryRows(buds, { Buds: true }, "").map(r => r.key), ["group:Buds", "01", "02", "03"]);
        check("members are nested", B.discoveryRows(buds, { Buds: true }, "")[1].nested, true);
        check("pairing opens the group", B.discoveryRows([dev("01", "Buds"), dev("02", "Buds", true)], {}, "").length, 3);
        check("an error opens the group", B.discoveryRows(buds, {}, "02")[0].expanded, true);

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
