.pragma library

// Pure parsers and formatters for services/SystemInfo.qml. No QML types,
// so tests/qml/system_parse_test.qml can run them offscreen.

// Aggregate "cpu " line of /proc/stat. idle counts iowait too.
function parseCpuStat(text) {
    const line = text.split("\n").find(l => l.startsWith("cpu "));
    if (!line)
        return null;
    const n = line.trim().split(/\s+/).slice(1).map(Number);
    // user nice system idle iowait irq softirq steal guest guest_nice:
    // guest time is already counted in user/nice, so leave it out.
    const total = n.slice(0, 8).reduce((a, b) => a + b, 0);
    return {
        total: total,
        idle: (n[3] ?? 0) + (n[4] ?? 0)
    };
}

// Percent busy between two parseCpuStat samples (0 without a usable pair).
function cpuUsage(prev, cur) {
    if (!prev || !cur)
        return 0;
    const dt = cur.total - prev.total;
    if (dt <= 0)
        return 0;
    const busy = dt - (cur.idle - prev.idle);
    return Math.max(0, Math.min(100, busy / dt * 100));
}

// /proc/meminfo in bytes. used = total - available (what `free` calls used
// minus reclaimable cache).
function parseMeminfo(text) {
    const kb = key => {
        const m = text.match(new RegExp("^" + key + ":\\s+(\\d+)", "m"));
        return m ? Number(m[1]) * 1024 : 0;
    };
    const total = kb("MemTotal");
    const available = kb("MemAvailable");
    return {
        total: total,
        available: available,
        used: Math.max(0, total - available)
    };
}

// Interfaces that only mirror traffic already counted on a real one.
function isVirtualIface(name) {
    return name === "lo" || /^(docker|veth|br-|virbr)/.test(name);
}

// Bytes received / sent, summed over real interfaces of /proc/net/dev.
function parseNetDev(text) {
    let rx = 0, tx = 0;
    for (const line of text.split("\n")) {
        const i = line.indexOf(":");
        if (i < 0)
            continue;
        const name = line.slice(0, i).trim();
        if (!name || name.includes("|") || isVirtualIface(name))
            continue;
        const f = line.slice(i + 1).trim().split(/\s+/).map(Number);
        rx += f[0] || 0;
        tx += f[8] || 0;
    }
    return {
        rx: rx,
        tx: tx
    };
}

// Bytes per second between two counter readings. A missing previous reading
// or a counter that went backwards (interface gone, reset) gives 0.
function rate(prevBytes, curBytes, seconds) {
    if (prevBytes === null || prevBytes === undefined || seconds <= 0)
        return 0;
    const d = curBytes - prevBytes;
    return d > 0 ? d / seconds : 0;
}

// sensors: [{ name, label, value }] from hwmon (value in degrees C).
function pickTemps(sensors) {
    const of = name => sensors.filter(s => s.name === name);
    const pick = (list, label) => {
        if (!list.length)
            return null;
        const hit = label ? list.find(s => s.label === label) : null;
        return (hit ?? list[0]).value;
    };
    let cpu = pick(of("k10temp"), "Tctl");
    if (cpu === null)
        cpu = pick(of("coretemp"), "Package id 0");
    if (cpu === null)
        cpu = pick(of("acpitz"), "");
    const gpu = pick(sensors.filter(s => ["amdgpu", "i915", "xe"].includes(s.name)), "");
    const nvme = pick(of("nvme"), "Composite");
    return {
        cpu: cpu,
        gpu: gpu,
        nvme: nvme
    };
}

// `df -B1 --output=source,fstype,size,used,target`. One row per device: bind
// mounts and subvolumes repeat a source, keep its shortest mount point.
function parseDf(text) {
    const bySource = {};
    const order = [];
    for (const line of text.split("\n").slice(1)) {
        const f = line.trim().split(/\s+/);
        if (f.length < 5)
            continue;
        const row = {
            source: f[0],
            fstype: f[1],
            size: Number(f[2]),
            used: Number(f[3]),
            target: f.slice(4).join(" ")
        };
        const old = bySource[row.source];
        if (!old)
            order.push(row.source);
        if (!old || row.target.length < old.target.length)
            bySource[row.source] = row;
    }
    return order.map(s => bySource[s]);
}

// The root filesystem row of parseDf, or null.
function rootDisk(disks) {
    return (disks ?? []).find(d => d.target === "/") ?? null;
}

function _scaled(n, base, units) {
    let i = 0;
    while (n >= base && i < units.length - 1) {
        n /= base;
        i++;
    }
    const text = i === 0 ? String(Math.round(n)) : (n < 100 ? n.toFixed(1) : String(Math.round(n)));
    return text + " " + units[i];
}

// binary: KiB/MiB/GiB (memory); otherwise kB/MB/GB (disks, like df -H).
function formatBytes(n, binary) {
    return binary ? _scaled(n, 1024, ["B", "KiB", "MiB", "GiB", "TiB"]) : _scaled(n, 1000, ["B", "kB", "MB", "GB", "TB"]);
}

function formatRate(bps) {
    const s = _scaled(bps, 1000, ["B/s", "kB/s", "MB/s", "GB/s"]);
    // Whole kB/s: "80 kB/s", not "80.0 kB/s".
    return s.replace(/\.0 /, " ");
}

function formatUptime(seconds) {
    const d = Math.floor(seconds / 86400);
    const h = Math.floor(seconds % 86400 / 3600);
    const m = Math.floor(seconds % 3600 / 60);
    if (d > 0)
        return d + "d " + h + "h";
    if (h > 0)
        return h + "h " + m + "m";
    return m + "m";
}

// Nerd Font logo for an os-release ID, else the first known one in ID_LIKE,
// else Tux.
const DISTRO_ICONS = {
    "alpine": "\u{f300}", "arch": "\u{f303}", "centos": "\u{f304}", "debian": "\u{f306}",
    "devuan": "\u{f307}", "elementary": "\u{f309}", "fedora": "\u{f30a}", "gentoo": "\u{f30d}",
    "linuxmint": "\u{f30e}", "mageia": "\u{f310}", "manjaro": "\u{f312}", "nixos": "\u{f313}",
    "opensuse": "\u{f314}", "opensuse-leap": "\u{f314}", "opensuse-tumbleweed": "\u{f314}",
    "raspbian": "\u{f315}", "rhel": "\u{f316}", "slackware": "\u{f318}", "ubuntu": "\u{f31b}",
    "almalinux": "\u{f31d}", "artix": "\u{f31f}", "endeavouros": "\u{f322}", "kali": "\u{f327}",
    "pop": "\u{f32a}", "rocky": "\u{f32b}", "void": "\u{f32e}", "zorin": "\u{f32f}"
};

function distroIcon(id, idLike) {
    const known = [id].concat(String(idLike || "").split(" ")).find(k => Object.prototype.hasOwnProperty.call(DISTRO_ICONS, k));
    return known ? DISTRO_ICONS[known] : "\u{f31a}";
}
