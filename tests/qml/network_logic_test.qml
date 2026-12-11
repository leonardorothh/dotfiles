import QtQuick
import "../../quickshell/.config/quickshell/services/NetworkLogic.js" as N

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/network_logic_test.qml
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
        const phys = ["wlp2s0", "enp0"];
        const both = [{ dev: "enp0", metric: 100 }, { dev: "wlp2s0", metric: 600 }];
        check("cable wins", N.primaryIfname(both, phys), "enp0");
        check("order independent", N.primaryIfname([both[1], both[0]], phys), "enp0");
        check("vpn ignored", N.primaryIfname([{ dev: "wg0", metric: 50 }].concat(both), phys), "enp0");
        check("no metric is zero", N.primaryIfname([{ dev: "wlp2s0" }, both[0]], phys), "wlp2s0");
        check("no route", N.primaryIfname([], phys), "");

        check("wired", N.tile({ wifiEnabled: true, ssid: "Home", wiredRoute: true, vpn: false }),
              { wired: true, title: "Ethernet", status: "Connected" });
        check("wired wifi off vpn", N.tile({ wifiEnabled: false, ssid: "", wiredRoute: true, vpn: true }),
              { wired: true, title: "Ethernet", status: "Connected · Wi-Fi off · VPN" });
        check("wifi", N.tile({ wifiEnabled: true, ssid: "Home", wiredRoute: false, vpn: false }),
              { wired: false, title: "Wi-Fi", status: "Home" });
        check("off", N.tile({ wifiEnabled: false, ssid: "", wiredRoute: false, vpn: false }),
              { wired: false, title: "Wi-Fi", status: "Off" });
        check("idle vpn", N.tile({ wifiEnabled: true, ssid: "", wiredRoute: false, vpn: true }),
              { wired: false, title: "Wi-Fi", status: "Not connected · VPN" });

        const wired = [{ ifname: "enp1", connected: false }, { ifname: "usb0", connected: true }];
        check("connected first", N.connectedFirst(wired).map(d => d.ifname), ["usb0", "enp1"]);

        check("psk too short", N.validPsk("1234567"), false);
        check("psk shortest", N.validPsk("12345678"), true);
        check("psk longest", N.validPsk("a".repeat(63)), true);
        check("psk 64 not hex", N.validPsk("z".repeat(64)), false);
        check("psk 64 hex", N.validPsk("0aF9".repeat(16)), true);
        check("psk empty", N.validPsk(undefined), false);

        const rows = [["Home", "WPA2 WPA3"], ["New", "WPA3"], ["Old", "WPA1 WPA2"], ["Mix", "WPA3"], ["Mix", "WPA2"]];
        check("key mix", N.pskKeyMgmt(rows, "Home"), "wpa-psk");
        check("key wpa3 only", N.pskKeyMgmt(rows, "New"), "sae");
        check("key one old access point", N.pskKeyMgmt(rows, "Mix"), "wpa-psk");
        check("key unseen", N.pskKeyMgmt(rows, "Hidden"), "wpa-psk");

        const act = "Wired connection 1:aaa:802-3-ethernet:usb0\nHome:bbb:802-11-wireless:wlp2s0\nMy\\:Lan:ccc:802-3-ethernet:enp1";
        check("active profiles", N.wiredProfiles(act),
              { usb0: { name: "Wired connection 1", uuid: "aaa" }, enp1: { name: "My:Lan", uuid: "ccc" } });

        // Reactivating (IP change, revert) drops `connected` for a moment.
        check("up while reactivating", N.wiredUp([{ hasLink: true, connected: false, uuid: "aaa" }]), true);
        check("down unplugged", N.wiredUp([{ hasLink: false, connected: false, uuid: "aaa" }]), false);
        check("down disconnected", N.wiredUp([{ hasLink: true, connected: false, uuid: "" }]), false);

        check("revert running", N.revertExpired(1000, 999), false);
        check("revert at zero", N.revertExpired(1000, 1000), true);

        check("addresses", N.firstAddresses([{ ifname: "usb0", addr_info: [{ local: "172.20.10.2" }, { local: "172.20.10.3" }] }, { ifname: "enp1", addr_info: [] }]),
              { usb0: "172.20.10.2" });
        check("parse json", N.parseJson("[1]"), [1]);
        check("parse junk", N.parseJson("nope"), []);

        check("not found: scan", N.notFound("Error: No network with SSID 'x' found."), true);
        check("not found: activation", N.notFound("Error: Connection activation failed: The Wi-Fi network could not be found."), true);
        check("a wrong password is not 'not found'", N.notFound("Error: Secrets were required, but not provided."), false);

        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
