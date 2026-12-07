pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "DateTimeLogic.js" as Logic

// System date and time for Settings > Date & Time: time zone, automatic
// time (NTP) and the regional formats other apps use. Reading needs no root.
// timedatectl changes go through polkit (this shell is the session's agent,
// services/Auth.qml); generating a locale is one `pkexec` run of
// scripts/locale-region.sh. The shell's own look (12/24 hours, bar date) is
// in Settings.datetime, not here.
//
// qs ipc call datetime get
Singleton {
    id: root

    property bool ready: false
    property string zone: ""
    property string offset: ""
    property int revision: 0           // +1 after every read of the system state
    property bool ntp: false
    property bool ntpAvailable: true
    property bool synced: false

    // Zones and locales load when the page asks (refreshLists).
    property var zones: []
    property var supported: []
    property var generated: []
    // ~/.config/locale.conf and the region it sets ("" = same as language).
    property string confText: ""
    readonly property string region: Logic.regionOf(confText)

    property bool busy: false
    property string lastError: ""

    readonly property string _script: Quickshell.shellDir + "/scripts/locale-region.sh"
    readonly property string _confPath: Quickshell.env("HOME") + "/.config/locale.conf"
    // The region waiting for its locale to be generated.
    property string _pendingRegion: ""

    function refresh() {
        reader.running = true;
    }

    function refreshLists() {
        if (zones.length === 0)
            zoneList.running = true;
        supportedFile.reload();
        generatedList.running = true;
    }

    function setZone(zone) {
        if (!Logic.validZone(zone, zones))
            return;
        _run(["timedatectl", "set-timezone", zone]);
    }

    function setNtp(on) {
        _run(["timedatectl", "set-ntp", on ? "true" : "false"]);
    }

    // dateText "2026-12-06", timeText "23:08" or "23:08:30".
    function setTime(dateText, timeText) {
        const text = Logic.dateTimeText(dateText, timeText);
        if (text === "") {
            lastError = I18n.tr("Use a date like 2026-12-06 and a time like 23:08");
            return false;
        }
        _run(["timedatectl", "set-time", text]);
        return true;
    }

    // locale: "pt_BR.UTF-8", or "" for the same region as the language.
    function setRegion(locale) {
        if (busy)
            return;
        if (locale !== "" && !Logic.validLocale(locale))
            return;
        lastError = "";
        if (locale === "" || Logic.isGenerated(locale, generated)) {
            _writeRegion(locale);
            return;
        }
        _pendingRegion = locale;
        _run(["pkexec", "sh", _script, "generate", locale]);
    }

    function _writeRegion(locale) {
        confFile.setText(Logic.rewriteConf(confText, locale));
        confText = Logic.rewriteConf(confText, locale);
    }

    function _run(command) {
        if (busy)
            return;
        busy = true;
        lastError = "";
        action.command = command;
        action.running = true;
    }

    Component.onCompleted: refresh()

    // With NTP on, timesyncd needs a few seconds to say "synchronized" after
    // a switch or a manual set. Re-read every 2 s, at most 8 times, only
    // while that answer is still pending.
    property int _syncTries: 0
    Timer {
        interval: 2000
        repeat: true
        running: root.ntp && !root.synced && root._syncTries < 8
        onTriggered: {
            root._syncTries++;
            root.refresh();
        }
    }
    onSyncedChanged: _syncTries = 0
    onNtpChanged: _syncTries = 0

    Process {
        id: reader
        command: ["sh", "-c", "timedatectl show; echo Offset=$(date +%z)"]
        stdout: StdioCollector {
            onStreamFinished: {
                const s = Logic.parseShow(text);
                root.zone = s.zone;
                root.offset = s.offset;
                root.ntp = s.ntp;
                root.ntpAvailable = s.ntpAvailable;
                root.synced = s.synced;
                root.ready = true;
                root.revision++;
            }
        }
    }

    Process {
        id: zoneList
        command: ["timedatectl", "list-timezones"]
        stdout: StdioCollector {
            onStreamFinished: root.zones = Logic.parseList(text)
        }
    }

    Process {
        id: generatedList
        command: ["locale", "-a"]
        stdout: StdioCollector {
            onStreamFinished: root.generated = Logic.parseList(text)
        }
    }

    FileView {
        id: supportedFile
        path: "/usr/share/i18n/SUPPORTED"
        printErrors: false
        onLoaded: root.supported = Logic.supportedLocales(text())
    }

    FileView {
        id: confFile
        path: root._confPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.confText = text()
        onLoadFailed: root.confText = ""
    }

    Process {
        id: action
        stderr: StdioCollector {
            id: err
        }
        onExited: code => {
            const pending = root._pendingRegion;
            root._pendingRegion = "";
            if (code !== 0) {
                // pkexec: 126 the prompt was dismissed, 127 not authorized.
                root.lastError = code === 126 ? I18n.tr("Cancelled") : (code === 127 ? I18n.tr("Not authorized") : (err.text.trim().split("\n").pop() || I18n.tr("Could not change the setting")));
                if (code !== 126 && code !== 127)
                    console.warn("DateTime:", action.command.join(" "), "exited with", code, "-", err.text.trim());
            } else if (pending !== "") {
                root.generated = root.generated.concat([pending.replace(/\.UTF-8$/, ".utf8")]);
                root._writeRegion(pending);
            }
            root.busy = false;
            root.refresh();
            if (pending !== "")
                generatedList.running = true;
        }
    }

    IpcHandler {
        target: "datetime"
        function get(): string {
            return JSON.stringify({
                zone: root.zone,
                offset: root.offset,
                ntp: root.ntp,
                synced: root.synced,
                region: root.region,
                error: root.lastError
            });
        }
        function setRegion(locale: string): void {
            root.setRegion(locale);
        }
    }
}
