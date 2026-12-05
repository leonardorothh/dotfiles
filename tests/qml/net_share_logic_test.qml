import QtQuick
import "../../quickshell/.config/quickshell/services/NetShareLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/net_share_logic_test.qml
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

    function net(o) {
        return Object.assign({ ssid: "Home", keyMgmt: "wpa-psk", password: "secret123", hidden: false }, o);
    }

    Component.onCompleted: {
        check("wpa", L.wifiPayload(net()).payload, "WIFI:T:WPA;S:Home;P:secret123;H:false;;");
        check("sae", L.wifiPayload(net({ keyMgmt: "sae" })).payload, "WIFI:T:SAE;S:Home;P:secret123;H:false;;");
        check("open", L.wifiPayload(net({ keyMgmt: "", password: "" })).payload, "WIFI:T:nopass;S:Home;H:false;;");
        check("owe", L.wifiPayload(net({ keyMgmt: "owe", password: "" })).payload, "WIFI:T:nopass;S:Home;H:false;;");
        check("escape", L.wifiPayload(net({ ssid: 'a;b,c:d"e\\f', password: "p; q", hidden: true })).payload,
              'WIFI:T:WPA;S:a\\;b\\,c\\:d\\"e\\\\f;P:p\\; q;H:true;;');
        check("no password", L.wifiPayload(net({ password: "" })), { error: "The saved password could not be read" });
        check("wep", L.wifiPayload(net({ keyMgmt: "none" })), { error: "This security type cannot be shared" });
        check("enterprise", L.wifiPayload(net({ keyMgmt: "wpa-eap" })), { error: "This security type cannot be shared" });
        check("no ssid", L.wifiPayload(net({ ssid: "" })), { error: "The network name could not be read" });

        check("parse share", L.parseShare("802-11-wireless.ssid:My:Net\n802-11-wireless.hidden:yes\n802-11-wireless-security.key-mgmt:wpa-psk\n802-11-wireless-security.psk: a:b \n"),
              { ssid: "My:Net", keyMgmt: "wpa-psk", password: " a:b ", hidden: true });
        check("parse open", L.parseShare("802-11-wireless.ssid:Cafe\n802-11-wireless.hidden:no\n"),
              { ssid: "Cafe", keyMgmt: "", password: "", hidden: false });

        check("qr runs", L.qrRuns("####  ##\n  ####  \n##    ##\n        \n"),
              { size: 4, runs: [{ x: 0, y: 0, w: 2 }, { x: 3, y: 0, w: 1 }, { x: 1, y: 1, w: 2 }, { x: 0, y: 2, w: 1 }, { x: 3, y: 2, w: 1 }] });
        check("qr empty", L.qrRuns(""), null);

        check("reply", L.parsePing("64 bytes from 1.1.1.1: icmp_seq=7 ttl=57 time=20.3 ms"), { seq: 7, ms: 20.3 });
        check("no answer", L.parsePing("no answer yet for icmp_seq=8"), { seq: 8, ms: null });
        check("unreachable", L.parsePing("From 192.168.0.5 icmp_seq=9 Destination Host Unreachable"), { seq: 9, ms: null });
        check("header", L.parsePing("PING 1.1.1.1 (1.1.1.1) 56(84) bytes of data."), null);

        let s = L.addSample([], { seq: 1, ms: 10 }, 3);
        s = L.addSample(s, { seq: 2, ms: null }, 3);
        s = L.addSample(s, { seq: 2, ms: 900 }, 3);
        check("late reply replaces", s, [{ seq: 1, ms: 10 }, { seq: 2, ms: 900 }]);
        s = L.addSample(s, { seq: -1, ms: null }, 3);
        s = L.addSample(s, { seq: -1, ms: null }, 3);
        check("window and silence", s, [{ seq: 2, ms: 900 }, { seq: -1, ms: null }, { seq: -1, ms: null }]);

        check("stats empty", L.stats([]), { ms: null, loss: null });
        check("stats", L.stats([{ seq: 1, ms: 10 }, { seq: 2, ms: null }, { seq: 3, ms: 30 }, { seq: 4, ms: 22 }]), { ms: 22, loss: 25 });
        check("stats last lost", L.stats([{ seq: 1, ms: 10 }, { seq: 2, ms: null }]), { ms: null, loss: 50 });

        check("levels", [null, 12, 80, 400].map(L.level), ["none", "good", "fair", "bad"]);
        check("rate", L.byteRate(1000, 3000, 2), 1000);
        check("rate reset", L.byteRate(3000, 100, 1), null);
        check("rate first", L.byteRate(null, 100, 1), null);
        check("format", [null, 0, 12500, 1250000, 31250000].map(L.formatRate), ["—", "0 kbps", "100 kbps", "10.0 Mbps", "250 Mbps"]);

        const routes = [{ dst: "default", gateway: "10.0.0.1", dev: "tun0" }, { dst: "default", gateway: "192.168.0.1", dev: "wlan0" }];
        check("gateway", L.gatewayOf(routes, "wlan0"), "192.168.0.1");
        check("no gateway", L.gatewayOf(routes, "eth0"), "");

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
