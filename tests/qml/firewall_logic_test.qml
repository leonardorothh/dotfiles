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
        return "### tuple ### allow " + proto + " " + port + " " + (any ?? "0.0.0.0/0") + " any " + (any ?? "0.0.0.0/0") + " in" + (id ? " comment=" + hex("atol:" + id) : "") + "\n";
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
        const old = L.parseRules("### tuple ### allow tcp 22 0.0.0.0/0 any 0.0.0.0/0 in comment=" + hex("rice:ssh") + "\n", false);
        check("a rule tagged with the old name is ours", [L.state(ssh, old), L.deletions(["ssh"], old)[0].tag], ["on", "rice"]);
        const v6 = "::/0";
        const both = L.parseRules(rule("tcp", "22", "ssh") + rule("tcp", "22", "ssh", v6), true);
        check("both families on", [L.state(ssh, both), L.deletions(["ssh"], both)], ["on", [{ id: "ssh", tag: "atol", proto: "tcp", ports: "22", from: "any" }]]);
        const lone = L.parseRules(rule("tcp", "22", "ssh"), true);
        check("one family is partial", [L.state(ssh, lone), L.deletions(["ssh"], lone)[0].from], ["partial", "0.0.0.0/0"]);
        const split = L.parseRules(rule("tcp", "22", "ssh") + rule("tcp", "22", "", v6), true);
        check("their family is left alone", [L.state(ssh, split), L.deletions(["ssh"], split)[0].from], ["partial", "0.0.0.0/0"]);
        check("their v6 alone is conflict", L.state(ssh, L.parseRules(rule("tcp", "22", "", v6), true)), "conflict");
        const noV6 = L.parseRules(rule("tcp", "22", "ssh") + rule("udp", "9", "", v6), false);
        check("ipv6 off ignores v6 rules", [L.state(ssh, noV6), noV6.other, L.deletions(["ssh"], noV6)[0].from], ["on", 0, "any"]);
        check("ipv6 setting", [L.parseIpv6("IPV6=yes\n"), L.parseIpv6('IPV6="no"'), L.parseIpv6("")], [true, false, false]);
        check("repeated specs", L.parsePorts("53|53/udp|80/tcp|80/tcp"), [{ proto: "tcp", ports: "53" }, { proto: "udp", ports: "53" }, { proto: "tcp", ports: "80" }]);
        const many = [];
        for (let i = 1; i <= 21; i++)
            many.push(i + "/tcp");
        check("too many groups", L.parsePorts(many.join("|")), null);
        const accents = L.parseProfiles("[Mídia]\nports=1/tcp\n[Média]\nports=2/tcp\n[Midia]\nports=3/tcp\n[Игры]\nports=4/tcp\n");
        check("accented names", [accents.error, accents.profiles.slice(0, 3).map(p => p.id), /^imp-u[0-9a-f-]+$/.test(accents.profiles[3]?.id)], ["", ["imp-midia", "imp-media", "imp-midia-2"], true]);
        check("same id other name is kept", L.assignIds([{ id: "imp-midia", name: "Mídia" }], [{ id: "imp-midia", name: "Midia" }]).map(p => p.id), ["imp-midia-2"]);
        check("same name replaces", L.assignIds([{ id: "imp-midia", name: "Mídia" }, { id: "imp-midia-2", name: "Midia" }], [{ id: "imp-midia", name: "midia" }]).map(p => p.id), ["imp-midia-2"]);
        check("stored cleanup", L.cleanStored([{ id: "imp-a", specs: [{ proto: "tcp", ports: "80" }, { proto: "tcp", ports: "80" }] }, { id: "imp-b", specs: [{ proto: "x", ports: "1" }] }, { id: "imp-c", specs: [{ proto: "tcp", ports: "1;reboot" }] }, { id: "../x", specs: [] }, null]), [{ id: "imp-a", specs: [{ proto: "tcp", ports: "80" }] }]);
        const note = text => L.note(ssh, L.parseRules(text));
        check("note allow", note(rule("tcp", "22", "")), "already allowed by another rule");
        check("note deny", note("### tuple ### deny tcp 22 0.0.0.0/0 any 0.0.0.0/0 in\n"), "blocked by another rule");
        check("note shared", note(rule("tcp", "22", "imp-a")), "used by another exception");
        check("note any proto", note(rule("any", "22", "")), "also open through another rule");
        check("note any proto deny", note("### tuple ### reject any 22 0.0.0.0/0 any 0.0.0.0/0 in\n"), "another rule blocks this port");
        check("note none", [note(""), note(rule("tcp", "22", "ssh"))], ["", ""]);
        check("home path", [L.expandHome("~/a b", "/h/u"), L.expandHome("~", "/h/u"), L.expandHome(" /x/~ ", "/h/u"), L.expandHome("~other/x", "/h/u")], ["/h/u/a b", "/h/u", "/x/~", "~other/x"]);
        const addr = (name, ip, scope) => ({ ifname: name, addr_info: [{ family: "inet", local: ip, scope: scope ?? "global" }] });
        const all = JSON.stringify([addr("lo", "127.0.0.1", "host"), addr("docker0", "172.17.0.1"), addr("enp0", "172.20.10.2"), addr("wlp2s0", "192.168.100.10"), addr("tailscale0", "100.101.102.103")]);
        const routes = JSON.stringify([{ dst: "default", dev: "wlp2s0", metric: 600 }, { dst: "default", dev: "enp0", metric: 100 }, { dst: "default", dev: "tailscale0", metric: 1 }]);
        check("addresses", L.addresses(all, routes), { lan: "172.20.10.2", tailscale: "100.101.102.103" });
        check("vpn route is not the local network", L.addresses(JSON.stringify([addr("wg0", "10.8.0.2"), addr("wlp2s0", "192.168.1.5")]), JSON.stringify([{ dev: "wg0", metric: 50 }, { dev: "wlp2s0", metric: 600 }])).lan, "192.168.1.5");
        check("offline", L.addresses(JSON.stringify([addr("lo", "127.0.0.1", "host"), { ifname: "tailscale0", addr_info: [] }]), "[]"), { lan: "", tailscale: "" });
        check("no ip output", L.addresses("", "junk"), { lan: "", tailscale: "" });
        check("address lines", [L.addressLines({ lan: "192.168.1.5", tailscale: "100.1.2.3" }), L.addressLines({ lan: "", tailscale: "" })], ["Local network: 192.168.1.5\nTailscale: 100.1.2.3", "Local network: not connected\nTailscale: not connected"]);
        Qt.exit(failures);
    }
}
