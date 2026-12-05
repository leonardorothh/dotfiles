pragma Singleton

import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Io
import "SystemParse.js" as P

// Machine info and a live monitor for Settings > System. Static facts come
// from fastfetch / hyprctl / qs once per activation; live values from
// /proc and hwmon every second, read through FileView (no process per
// sample); storage from `df` every 10 s. Nothing runs while no owner holds
// a request (see monitor()).
//
// qs ipc call system info | monitor <true|false>
Singleton {
    id: root

    // Owners (page instances, IPC) that want the monitor running. Same
    // pattern as Network.scan: a page destroyed after its replacement was
    // created does not stop the other's polling.
    property var _owners: []
    readonly property bool active: _owners.length > 0
    function monitor(on, owner) {
        const id = owner ?? "ipc";
        const rest = _owners.filter(o => o !== id);
        _owners = on ? rest.concat([id]) : rest;
    }

    // Static.
    property bool staticReady: false
    property string os: ""
    // os-release ID and ID_LIKE.
    property string osId: ""
    property string osIdLike: ""
    property string host: ""
    property string kernel: ""
    property string cpuName: ""
    property int cpuCores: 0
    property int cpuThreads: 0
    property real cpuMaxGhz: 0
    property var gpus: []
    property var bootTime: null
    property string qsVersion: ""
    property string hyprVersion: ""

    // Live.
    property real cpuUsage: 0
    property real memUsed: 0
    property real memTotal: 0
    property real rxRate: 0
    property real txRate: 0
    property var temps: ({
            cpu: null,
            gpu: null,
            nvme: null
        })
    property var cpuHistory: []
    property var rxHistory: []
    property var txHistory: []
    property var disks: []
    property real uptime: 0
    readonly property int historyLength: 60

    property var _prevCpu: null
    property var _prevNet: null
    property real _prevNetTime: 0
    property int _tick: 0
    // [{ name, label, path }] found under /sys/class/hwmon on activation.
    property var _sensors: []

    function _push(list, v) {
        const out = list.concat([v]);
        return out.length > historyLength ? out.slice(out.length - historyLength) : out;
    }

    onActiveChanged: {
        if (active) {
            _prevCpu = null;
            _prevNet = null;
            rxRate = 0;
            txRate = 0;
            cpuHistory = [];
            rxHistory = [];
            txHistory = [];
            _tick = 0;
            refreshStatic();
            hwmonProc.running = true;
            dfProc.running = true;
            _sample();
        } else {
            // Nothing keeps running once the last owner leaves.
            fastfetchProc.running = false;
            hyprProc.running = false;
            qsProc.running = false;
            hwmonProc.running = false;
            dfProc.running = false;
        }
    }

    function refreshStatic() {
        fastfetchProc.running = true;
        hyprProc.running = true;
        qsProc.running = true;
    }

    function _sample() {
        statFile.reload();
        memFile.reload();
        netFile.reload();
        for (let i = 0; i < sensorFiles.count; i++)
            sensorFiles.objectAt(i)?.reload();
        if (bootTime)
            uptime = (Date.now() - bootTime.getTime()) / 1000;
    }

    function _readTemps() {
        const list = [];
        for (let i = 0; i < sensorFiles.count; i++) {
            const f = sensorFiles.objectAt(i);
            const v = parseInt(f?.text() ?? "");
            if (!isNaN(v))
                list.push({
                    name: f.sensorName,
                    label: f.sensorLabel,
                    value: v / 1000
                });
        }
        temps = P.pickTemps(list);
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: {
            root._tick++;
            root._sample();
            root._readTemps();
            if (root._tick % 10 === 0)
                dfProc.running = true;
        }
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        blockLoading: true
        onLoaded: {
            const cur = P.parseCpuStat(text());
            if (!cur)
                return;
            if (root._prevCpu) {
                root.cpuUsage = P.cpuUsage(root._prevCpu, cur);
                root.cpuHistory = root._push(root.cpuHistory, root.cpuUsage);
            }
            root._prevCpu = cur;
        }
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        blockLoading: true
        onLoaded: {
            const m = P.parseMeminfo(text());
            root.memTotal = m.total;
            root.memUsed = m.used;
        }
    }

    FileView {
        id: netFile
        path: "/proc/net/dev"
        blockLoading: true
        onLoaded: {
            const cur = P.parseNetDev(text());
            const now = Date.now();
            if (root._prevNet) {
                const dt = (now - root._prevNetTime) / 1000;
                root.rxRate = P.rate(root._prevNet.rx, cur.rx, dt);
                root.txRate = P.rate(root._prevNet.tx, cur.tx, dt);
                root.rxHistory = root._push(root.rxHistory, root.rxRate);
                root.txHistory = root._push(root.txHistory, root.txRate);
            }
            root._prevNet = cur;
            root._prevNetTime = now;
        }
    }

    Instantiator {
        id: sensorFiles
        model: root.active ? root._sensors : []
        delegate: FileView {
            required property var modelData
            readonly property string sensorName: modelData.name
            readonly property string sensorLabel: modelData.label
            path: modelData.path
            blockLoading: true
        }
        onObjectAdded: root._readTemps()
    }

    // One line per temperature input: driver name, label (may be empty), path.
    Process {
        id: hwmonProc
        command: ["sh", "-c", 'for f in /sys/class/hwmon/hwmon*/temp*_input; do [ -r "$f" ] || continue; d=${f%/*}; l=${f%_input}_label; printf "%s\\t%s\\t%s\\n" "$(cat "$d/name")" "$(cat "$l" 2>/dev/null)" "$f"; done']
        stdout: StdioCollector {
            onStreamFinished: {
                root._sensors = text.split("\n").filter(l => l).map(l => {
                    const f = l.split("\t");
                    return {
                        name: f[0],
                        label: f[1],
                        path: f[2]
                    };
                });
            }
        }
    }

    Process {
        id: dfProc
        command: ["df", "-B1", "--output=source,fstype,size,used,target", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "overlay", "-x", "squashfs"]
        stdout: StdioCollector {
            onStreamFinished: root.disks = P.parseDf(text)
        }
    }

    Process {
        id: fastfetchProc
        command: ["fastfetch", "--format", "json", "-s", "os:host:kernel:uptime:cpu:gpu:memory"]
        stdout: StdioCollector {
            onStreamFinished: {
                let mods;
                try {
                    mods = JSON.parse(text);
                } catch (e) {
                    console.warn("SystemInfo: fastfetch output not JSON:", e);
                    return;
                }
                const r = type => mods.find(m => m.type === type)?.result;
                const os = r("OS"), host = r("Host"), kernel = r("Kernel");
                const uptime = r("Uptime"), cpu = r("CPU"), gpu = r("GPU");
                const mem = r("Memory");
                root.os = os?.prettyName ?? "";
                root.osId = os?.id ?? "";
                root.osIdLike = os?.idLike ?? "";
                root.host = host?.family || host?.name || "";
                root.kernel = kernel?.release ?? "";
                root.cpuName = cpu?.cpu ?? "";
                root.cpuCores = cpu?.cores?.physical ?? 0;
                root.cpuThreads = cpu?.cores?.logical ?? 0;
                root.cpuMaxGhz = (cpu?.frequency?.max ?? 0) / 1000;
                root.gpus = (gpu ?? []).map(g => g.name).filter(n => n);
                if (mem?.total)
                    root.memTotal = mem.total;
                if (uptime?.bootTime) {
                    root.bootTime = new Date(uptime.bootTime);
                    root.uptime = (Date.now() - root.bootTime.getTime()) / 1000;
                }
                root.staticReady = true;
            }
        }
    }

    Process {
        id: hyprProc
        command: ["hyprctl", "version", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.hyprVersion = JSON.parse(text).version ?? "";
                } catch (e) {
                    root.hyprVersion = "";
                }
            }
        }
    }

    // "Quickshell 0.3.2 (revision ...)" -> "0.3.2".
    Process {
        id: qsProc
        command: ["qs", "--version"]
        stdout: StdioCollector {
            onStreamFinished: root.qsVersion = (text.match(/Quickshell\s+(\S+)/) ?? [])[1] ?? ""
        }
    }

    IpcHandler {
        target: "system"

        function info(): string {
            return JSON.stringify({
                active: root.active,
                os: root.os,
                host: root.host,
                kernel: root.kernel,
                cpu: {
                    name: root.cpuName,
                    cores: root.cpuCores,
                    threads: root.cpuThreads,
                    maxGhz: root.cpuMaxGhz
                },
                gpus: root.gpus,
                qs: root.qsVersion,
                hyprland: root.hyprVersion,
                uptime: Math.round(root.uptime),
                cpuUsage: Math.round(root.cpuUsage * 10) / 10,
                memUsed: root.memUsed,
                memTotal: root.memTotal,
                rxRate: Math.round(root.rxRate),
                txRate: Math.round(root.txRate),
                temps: root.temps,
                cpuHistory: root.cpuHistory.length,
                disks: root.disks
            });
        }
        function monitor(on: string): void {
            root.monitor(on === "true", "ipc");
        }
    }
}
