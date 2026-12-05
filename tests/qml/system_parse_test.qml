import QtQuick
import "../../quickshell/.config/quickshell/services/SystemParse.js" as P

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/system_parse_test.qml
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
        check("cpuUsage no prev", P.cpuUsage(null, { total: 100, idle: 50 }), 0);
        check("cpuUsage 25", P.cpuUsage({ total: 100, idle: 50 }, { total: 200, idle: 125 }), 25);
        check("cpuUsage same total", P.cpuUsage({ total: 100, idle: 50 }, { total: 100, idle: 50 }), 0);
        check("parseCpuStat", P.parseCpuStat("cpu  10 0 10 70 10 0 0 0 0 0\ncpu0 1 2 3 4 5"), { total: 100, idle: 80 });
        check("parseMeminfo", P.parseMeminfo("MemTotal: 1000 kB\nMemFree: 10 kB\nMemAvailable: 400 kB\n"), { total: 1024000, available: 409600, used: 614400 });
        const net = "Inter-|   Receive                                                |  Transmit\n"
            + " face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed\n"
            + "    lo:     999       1    0    0    0     0          0         0      999       1    0    0    0     0       0          0\n"
            + " wlan0:     100       1    0    0    0     0          0         0       50       1    0    0    0     0       0          0\n"
            + " veth1:       7       1    0    0    0     0          0         0        7       1    0    0    0     0       0          0\n";
        check("parseNetDev", P.parseNetDev(net), { rx: 100, tx: 50 });
        check("rate no prev", P.rate(null, 100, 1), 0);
        check("rate backwards", P.rate(200, 100, 1), 0);
        check("rate 500", P.rate(100, 1100, 2), 500);
        check("pickTemps amd", P.pickTemps([
            { name: "k10temp", label: "Tctl", value: 52 },
            { name: "amdgpu", label: "edge", value: 45 },
            { name: "nvme", label: "Sensor 1", value: 30 },
            { name: "nvme", label: "Composite", value: 33 }
        ]), { cpu: 52, gpu: 45, nvme: 33 });
        check("pickTemps acpitz", P.pickTemps([{ name: "acpitz", label: "", value: 40 }]), { cpu: 40, gpu: null, nvme: null });
        check("pickTemps coretemp", P.pickTemps([
            { name: "coretemp", label: "Core 0", value: 50 },
            { name: "coretemp", label: "Package id 0", value: 55 }
        ]).cpu, 55);
        const df = "Filesystem     Type       1B-blocks        Used Mounted on\n"
            + "/dev/nvme0n1p2 ext4 500 100 /var/lib/docker\n"
            + "/dev/nvme0n1p2 ext4 500 100 /\n";
        check("parseDf dedupe", P.parseDf(df), [{ source: "/dev/nvme0n1p2", fstype: "ext4", size: 500, used: 100, target: "/" }]);
        check("formatBytes GiB", P.formatBytes(6549825126, true), "6.1 GiB");
        check("formatBytes GB", P.formatBytes(128000000000, false), "128 GB");
        check("formatRate 0", P.formatRate(0), "0 B/s");
        check("formatRate kB", P.formatRate(80000), "80 kB/s");
        check("formatRate MB", P.formatRate(1234567), "1.2 MB/s");
        check("formatUptime h", P.formatUptime(11520), "3h 12m");
        check("formatUptime d", P.formatUptime(187200), "2d 4h");
        check("formatUptime m", P.formatUptime(720), "12m");
        check("root disk", P.rootDisk([{ target: "/boot" }, { target: "/", size: 2 }]), { target: "/", size: 2 });
        check("root disk missing", P.rootDisk([{ target: "/boot" }]), null);
        check("root disk empty", P.rootDisk([]), null);
        check("distroIcon arch", P.distroIcon("arch", ""), "\u{f303}");
        check("distroIcon ubuntu over idLike", P.distroIcon("ubuntu", "debian"), "\u{f31b}");
        check("distroIcon opensuse variant", P.distroIcon("opensuse-tumbleweed", "opensuse suse"), "\u{f314}");
        check("distroIcon unknown uses idLike", P.distroIcon("mydistro", "foo arch"), "\u{f303}");
        check("distroIcon unknown", P.distroIcon("mydistro", ""), "\u{f31a}");
        check("distroIcon empty", P.distroIcon(undefined, undefined), "\u{f31a}");
        check("distroIcon inherited key", P.distroIcon("constructor", ""), "\u{f31a}");
        console.log(failures ? failures + " FAILED" : "ALL PASS");
        Qt.exit(failures ? 1 : 0);
    }
}
