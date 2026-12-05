import QtQuick
import "../../quickshell/.config/quickshell/services/FirewallLogic.js" as L

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/firewall_logic_test.qml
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

    function hex(s) { return Array.from(s).map(c => c.charCodeAt(0).toString(16).padStart(2, "0")).join(""); }
    function rule(proto, port, id, any) {
        return "### tuple ### allow " + proto + " " + port + " " + (any ?? "0.0.0.0/0") + " any " + (any ?? "0.0.0.0/0") + " in" + (id ? " comment=" + hex("rice:" + id) : "") + "\n";
    }

    Component.onCompleted: {
        const ssh = L.builtins().find(e => e.id === "ssh");
        check("builtins", L.builtins().map(e => e.id + " " + L.summary(e.specs)), ["spotify 57621/tcp, 57621/udp", "localsend 53317/tcp, 53317/udp", "ssh 22/tcp"]);
        check("ports groups", L.parsePorts("445,139/tcp|137,138/udp"), [{ proto: "tcp", ports: "139,445" }, { proto: "udp", ports: "137,138" }]);
        check("ports no proto", L.parsePorts("53"), [{ proto: "tcp", ports: "53" }, { proto: "udp", ports: "53" }]);
        check("range", L.parsePorts("6000:6007/tcp"), [{ proto: "tcp", ports: "6000:6007" }]);
        for (const bad of ["", "0/tcp", "65536/tcp", "7:7/tcp", "9:8/tcp", "80/sctp", "ssh", "80,/tcp", "1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16/tcp"])
            check("bad ports " + bad, L.parsePorts(bad), null);
        const ok = L.parseProfiles("# c\n[Dev server]\ntitle=Dev server\ndescription=Vite\nports=5173,8000/tcp\n");
        check("profile", ok, { error: "", profiles: [{ id: "imp-dev-server", name: "Dev server", title: "Dev server", description: "Vite", specs: [{ proto: "tcp", ports: "5173,8000" }] }] });
        const mixed = L.parseProfiles("[A]\nports=80/tcp\n[B]\nports=zz\n");
        check("one bad block rejects all", [mixed.profiles.length, mixed.error.includes("B")], [0, true]);
        for (const bad of ["", "ports=80/tcp", "[A]\ntitle=x", "[!!]\nports=80/tcp", "[A]\nports=80/tcp\n[a]\nports=81/tcp"])
            check("bad file " + bad, L.parseProfiles(bad).error !== "", true);
        check("injection", L.parseProfiles("[x]\nports=22/tcp; rm -rf ~\n").profiles, []);
        check("too big", L.parseProfiles("[A]\nports=80/tcp\n" + "#".repeat(70000)).profiles, []);
        check("enabled", [L.parseEnabled("# x\nENABLED=yes\n"), L.parseEnabled("ENABLED=no")], [true, false]);
        check("policy", L.parsePolicy('DEFAULT_INPUT_POLICY="DROP"\nDEFAULT_OUTPUT_POLICY="ACCEPT"\n'), { input: "DROP", output: "ACCEPT" });
        const mine = L.parseRules(rule("tcp", "22", "ssh") + rule("tcp", "22", "ssh", "::/0"));
        check("on", [L.state(ssh, mine), mine.other, L.owned("ssh", mine)], ["on", 0, ssh.specs]);
        const none = L.parseRules("*filter\n### RULES ###\nCOMMIT\n");
        check("off", [L.state(ssh, none), L.missing(ssh, none)], ["off", ssh.specs]);
        const theirs = L.parseRules(rule("tcp", "22", "") + rule("tcp", "22", "", "::/0"));
        check("conflict", [L.state(ssh, theirs), theirs.other, L.owned("ssh", theirs)], ["conflict", 1, []]);
        const limited = L.parseRules("### tuple ### allow tcp 22 0.0.0.0/0 any 10.0.0.2 in\n");
        check("restricted rule is no conflict", [L.state(ssh, limited), limited.other], ["off", 1]);
        check("shared port", L.state(ssh, L.parseRules(rule("tcp", "22", "imp-a"))), "conflict");
        const spotify = L.builtins().find(e => e.id === "spotify");
        const half = L.parseRules(rule("udp", "57621", "spotify"));
        check("partial", [L.state(spotify, half), L.missing(spotify, half)], ["partial", [{ proto: "tcp", ports: "57621" }]]);
        check("merge", L.merge([{ id: "a", title: "1" }, { id: "b" }], [{ id: "c" }, { id: "a", title: "2" }]), [{ id: "a", title: "2" }, { id: "b" }, { id: "c" }]);
        check("orphan rule counted", L.otherCount(L.parseRules(rule("tcp", "5173", "imp-gone") + rule("tcp", "5173", "imp-gone", "::/0") + rule("tcp", "22", "ssh") + rule("tcp", "80", "")), L.builtins()), 2);
        check("policy text", [L.policyText({ input: "DROP", output: "ACCEPT" }), L.policyText({ input: "REJECT", output: "DROP" })], ["Incoming connections blocked, outgoing allowed", "Incoming connections blocked, outgoing blocked"]);
        Qt.exit(failures);
    }
}
