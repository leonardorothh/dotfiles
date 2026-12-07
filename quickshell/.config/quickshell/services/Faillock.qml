pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// pam_faillock state of the current user. After `deny` failed passwords
// within `fail_interval`, every password is refused until `unlock_time`
// after the last failure. The tally is shared by every PAM service using
// system-auth (sudo, polkit, the lockscreen), so a lockout from sudo also
// blocks the lockscreen. The password prompts show `message` instead of
// "wrong password" while it lasts.
//
// `faillock --user <me>` works without root. Call `refresh()` when a prompt
// opens and after each failed attempt.
Singleton {
    id: root

    // Epoch ms when the lockout ends; 0 when not locked.
    property real lockedUntil: 0
    readonly property bool locked: lockedUntil > _now
    // "Too many failed attempts. Try again in 9:41" ("" when not locked).
    readonly property string message: locked ? I18n.tr("Too many failed attempts. Try again in %1").arg(_remaining()) : ""

    property real _now: Date.now()

    function refresh() {
        if (!query.running)
            query.running = true;
    }

    function _remaining() {
        const s = Math.max(0, Math.ceil((lockedUntil - _now) / 1000));
        return Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + s % 60;
    }

    // Defaults of pam_faillock; overridden by /etc/security/faillock.conf.
    property int _deny: 3
    property int _interval: 900
    property int _unlock: 600

    FileView {
        path: "/etc/security/faillock.conf"
        onLoaded: {
            const get = (key, fallback) => {
                const m = text().match(new RegExp("^\\s*" + key + "\\s*=\\s*(\\d+)", "m"));
                return m ? parseInt(m[1]) : fallback;
            };
            root._deny = get("deny", 3);
            root._interval = get("fail_interval", 900);
            root._unlock = get("unlock_time", 600);
        }
    }

    Process {
        id: query
        command: ["faillock", "--user", Quickshell.env("USER") ?? ""]
        stdout: StdioCollector {
            onStreamFinished: root._parse(text)
        }
    }

    // Lines: "2026-12-01 04:38:59 SVC   sudo   V" (after a 2-line header).
    function _parse(out) {
        const now = Date.now();
        let count = 0, last = 0;
        for (const line of out.split("\n")) {
            const f = line.trim().split(/\s+/);
            if (f.length < 4 || f[f.length - 1] !== "V" || !/^\d{4}-\d\d-\d\d$/.test(f[0]))
                continue;
            const t = new Date(f[0] + "T" + f[1]).getTime(); // local time
            if (isNaN(t) || now - t > _interval * 1000)
                continue;
            count++;
            last = Math.max(last, t);
        }
        const until = last + _unlock * 1000;
        lockedUntil = _deny > 0 && _unlock > 0 && count >= _deny && until > now ? until : 0;
        _now = now;
    }

    // Ticks the countdown while locked; clears the state when it ends.
    Timer {
        interval: 1000
        repeat: true
        running: root.lockedUntil > 0
        onTriggered: {
            root._now = Date.now();
            if (root._now >= root.lockedUntil)
                root.lockedUntil = 0;
        }
    }

    Component.onCompleted: refresh()
}
