pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "NetShareLogic.js" as Logic
import "NetworkLogic.js" as NetLogic

// Live quality of the active connection (Settings > Network): router and
// internet latency, loss over the last 30 probes and transfer rates. Nothing
// runs unless `active` is true.
Singleton {
    id: root

    property bool active: false

    // The interface of the default route, falling back to Wi-Fi.
    readonly property string ifname: Network.primaryIfname || (Network.activeWifi ? Network.wifiIfname : "")
    property string gateway: ""
    readonly property string internetHost: "1.1.1.1"

    readonly property var router: Logic.stats(routerPing.samples)
    readonly property var internet: Logic.stats(internetPing.samples)
    property var down: null // bytes per second
    property var up: null

    property var _prev: null // {rx, tx, at}

    function _reset() {
        _prev = null;
        down = null;
        up = null;
        routerPing.samples = [];
        internetPing.samples = [];
    }

    onActiveChanged: {
        _reset();
        if (active) {
            Network.refreshWired();
            _findGateway();
        }
    }
    onIfnameChanged: {
        _reset();
        gateway = "";
        if (active)
            _findGateway();
    }

    function _findGateway() {
        if (!routes.running)
            routes.running = true;
    }

    Process {
        id: routes
        command: ["ip", "-j", "route", "show", "default"]
        stdout: StdioCollector {
            onStreamFinished: root.gateway = Logic.gatewayOf(NetLogic.parseJson(text) ?? [], root.ifname)
        }
    }

    component Ping: Item {
        id: ping

        property string host: ""
        property bool live: false
        property var samples: []

        readonly property bool wanted: live && host !== ""

        function add(sample) {
            samples = Logic.addSample(samples, sample, 30);
            silence.restart();
        }

        function apply() {
            samples = [];
            // A host change restarts the process: `exited` starts it again.
            proc.running = false;
            retry.interval = 50;
            if (wanted)
                retry.restart();
            else
                retry.stop();
        }
        onHostChanged: apply()
        // `wanted` may still be stale inside onHostChanged.
        onWantedChanged: apply()

        Process {
            id: proc
            environment: ({ LC_ALL: "C" })
            // setpriv: ends with the shell, even when it is killed.
            command: ["setpriv", "--pdeathsig", "TERM", "--", "ping", "-n", "-O", "-i", "1", "-W", "1", ping.host]
            stdout: SplitParser {
                onRead: line => {
                    const sample = Logic.parsePing(line);
                    if (sample && ping.wanted)
                        ping.add(sample);
                }
            }
            onRunningChanged: if (!running && ping.wanted && !retry.running) {
                retry.interval = 2000;
                retry.restart();
            }
        }
        Timer {
            id: retry
            onTriggered: if (ping.wanted)
                proc.running = true
        }
        // ping goes quiet when the link drops: count the silence as loss.
        Timer {
            id: silence
            interval: 2500
            running: ping.wanted
            repeat: true
            onTriggered: ping.add({ seq: -1, ms: null })
        }
    }

    Ping {
        id: routerPing
        host: root.gateway
        live: root.active
    }
    Ping {
        id: internetPing
        host: root.internetHost
        live: root.active && root.ifname !== ""
    }

    FileView {
        id: rxFile
        path: root.ifname ? "/sys/class/net/" + root.ifname + "/statistics/rx_bytes" : ""
        blockAllReads: true
        printErrors: false
    }
    FileView {
        id: txFile
        path: root.ifname ? "/sys/class/net/" + root.ifname + "/statistics/tx_bytes" : ""
        blockAllReads: true
        printErrors: false
    }

    Timer {
        running: root.active && root.ifname !== ""
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            rxFile.reload();
            txFile.reload();
            const cur = {
                rx: Number(rxFile.text()),
                tx: Number(txFile.text()),
                at: Date.now()
            };
            const prev = root._prev;
            const seconds = prev ? (cur.at - prev.at) / 1000 : 0;
            root.down = Logic.byteRate(prev?.rx ?? null, cur.rx, seconds);
            root.up = Logic.byteRate(prev?.tx ?? null, cur.tx, seconds);
            root._prev = cur;
        }
    }
    // The route can change while the page stays open (roaming, cable).
    Timer {
        running: root.active
        // Sooner while there is none: DHCP may finish after the link is up.
        interval: root.gateway === "" ? 1000 : 5000
        repeat: true
        onTriggered: {
            Network.refreshWired();
            root._findGateway();
        }
    }
}
