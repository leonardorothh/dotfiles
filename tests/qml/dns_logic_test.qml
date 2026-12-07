import QtQuick
import "../../quickshell/.config/quickshell/services/DnsLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 20 qml6 tests/qml/dns_logic_test.qml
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
        check("status off", L.parseStatus("setup=no\ndns=\n"), { setup: false, servers: [] });
        const cf = L.parseStatus("setup=yes\ndns=1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com\n");
        check("status on", cf, { setup: true, servers: ["1.1.1.1#cloudflare-dns.com", "1.0.0.1#cloudflare-dns.com"] });
        check("preset", L.current(cf), { mode: "cloudflare", servers: "", name: "" });
        check("automatic", L.current({ setup: true, servers: [] }), { mode: "auto", servers: "", name: "" });
        check("custom", L.current({ setup: true, servers: ["10.0.0.2#my.dns", "10.0.0.3#my.dns"] }), { mode: "custom", servers: "10.0.0.2, 10.0.0.3", name: "my.dns" });
        check("custom plain", L.current({ setup: true, servers: ["10.0.0.2"] }), { mode: "custom", servers: "10.0.0.2", name: "" });

        check("servers", L.parseServers(" 10.0.0.2,  2606:4700::1111 "), ["10.0.0.2", "2606:4700::1111"]);
        for (const bad of ["", "10.0.0", "300.1.1.1", "dns.google", "1.1.1.1 2.2.2.2 3.3.3.3", "1.1.1.1;ls", ":::", ":", "1:2", "abcd:", ":abcd", "1::2::3", "12345::1", "1:2:3:4:5:6:7:8:9", "010.1.1.1"])
            check("bad servers " + bad, L.parseServers(bad), null);
        for (const good of ["::1", "fe80::", "2001:db8:0:0:0:0:0:1", "2620:fe::fe:9"])
            check("good server " + good, L.parseServers(good), [good]);
        check("names", ["", "dns.google", "a b", "x;y", "-"].map(L.validName), [true, true, false, false, false]);

        check("args preset", L.scriptArgs("quad9", "", ""), ["set", "dns.quad9.net", "9.9.9.9", "149.112.112.112"]);
        check("args custom", L.scriptArgs("custom", "10.0.0.2", ""), ["set", "-", "10.0.0.2"]);
        check("args custom name", L.scriptArgs("custom", "10.0.0.2", " my.dns "), ["set", "my.dns", "10.0.0.2"]);
        check("args auto", L.scriptArgs("auto", "", ""), ["auto"]);
        check("args bad", L.scriptArgs("custom", "nope", ""), null);

        check("errors", [0, 6, 3, 4, 5, 126, 127, 1].map(c => L.errorText(c)), ["", "Another DNS change is still running", "Names stopped resolving: the previous setup is back", "No network connection: nothing was changed", "The change failed and names still do not resolve", "Cancelled", "Not authorized", "The change failed"]);

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
