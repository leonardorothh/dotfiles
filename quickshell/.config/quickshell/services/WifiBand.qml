pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "WifiBandLogic.js" as Logic

// Wi-Fi band lock (Settings > Network). The change itself is
// scripts/wifi-band.sh in a transient user service, which reverts on its own.
//
// qs ipc call wifiband get
Singleton {
    id: root

    // The connected profile the state below belongs to.
    property string uuid: ""
    property string selected: "" // locked band, "" = automatic
    property var scan: ({ current: "", available: [] })
    readonly property var choices: Logic.choices(scan, selected, I18n.tr)
    property var locks: ({}) // uuid -> band, of saved profiles
    property bool busy: false
    property string lastError: ""
    property string errorUuid: "" // the profile `lastError` is about

    readonly property string _unit: "rice-wifi-band"

    function refresh(uuid, ssid) {
        if (!uuid || !Network.wifiIfname)
            return;
        if (uuid !== root.uuid) {
            root.uuid = uuid;
            selected = "";
            scan = { current: "", available: [] };
        }
        Network.run(["nmcli", "-g", "802-11-wireless.band", "connection", "show", "uuid", uuid], (ok, text) => {
            if (ok && uuid === root.uuid)
                root.selected = text.trim();
        });
        Network.run(["nmcli", "-t", "-f", "IN-USE,FREQ,SSID", "device", "wifi", "list", "ifname", Network.wifiIfname, "--rescan", "auto"], (ok, text) => {
            if (ok && uuid === root.uuid)
                root.scan = Logic.parseScan(text, ssid);
        });
    }

    function refreshLocks(uuids) {
        if (uuids.length === 0) {
            locks = {};
            return;
        }
        Network.run(["sh", "-c", 'for u; do echo "$u $(nmcli -g 802-11-wireless.band connection show uuid "$u")"; done', "sh"].concat(uuids), (ok, text) => {
            if (ok)
                root.locks = Logic.parseLocks(text);
        });
    }

    // band: auto | bg | a | 6GHz, for the connected profile.
    function apply(uuid, band) {
        if (busy || !Network.wifiIfname)
            return;
        busy = true;
        lastError = "";
        errorUuid = uuid;
        change.command = ["systemd-run", "--user", "--wait", "--collect", "--quiet", "--unit=" + _unit, "sh", Quickshell.shellDir + "/scripts/wifi-band.sh", uuid, Network.wifiIfname, band];
        change.running = true;
    }

    // Back to automatic on a profile that is not connected: nothing to test.
    function unlock(uuid) {
        Network.run(["nmcli", "connection", "modify", "uuid", uuid, "802-11-wireless.band", ""], ok => {
            if (!ok) {
                root.errorUuid = uuid;
                root.lastError = Logic.errorText(1, I18n.tr);
                return;
            }
            if (root.errorUuid === uuid)
                root.lastError = "";
            const rest = Object.assign({}, root.locks);
            delete rest[uuid];
            root.locks = rest;
        });
    }

    Process {
        id: change
        onExited: code => {
            root.lastError = Logic.errorText(code, I18n.tr);
            root.busy = false;
        }
    }

    // A change started before a shell reload is still running.
    function _checkRunning() {
        // Printed rather than the exit code: "not running" is the normal case.
        Network.run(["sh", "-c", 'systemctl --user is-active --quiet "$1" && echo yes; true', "sh", _unit + ".service"], (ok, text) => {
            if (change.running)
                return;
            root.busy = text.trim() === "yes";
            if (root.busy)
                recheck.start();
        });
    }
    Timer {
        id: recheck
        interval: 2000
        onTriggered: root._checkRunning()
    }
    Component.onCompleted: _checkRunning()

    IpcHandler {
        target: "wifiband"
        function get(): string {
            return JSON.stringify({
                uuid: root.uuid,
                selected: root.selected,
                scan: root.scan,
                locks: root.locks,
                busy: root.busy,
                error: root.lastError
            });
        }
    }
}
