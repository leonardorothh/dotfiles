pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification daemon (replaces mako/dunst). Every notification is kept
// (tracked) until the user dismisses it from the control center. New ones
// are announced through `popup` so the island can show them, unless Do Not
// Disturb is on (critical notifications still pop up).
Singleton {
    id: root

    // Tracked notifications, oldest first (server order).
    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length

    // Grouped by app, newest group first, newest notification first inside
    // a group: [{ app, icon, items: [Notification] }].
    readonly property var groups: {
        const byApp = new Map();
        for (let i = list.length - 1; i >= 0; i--) {
            const n = list[i];
            const key = n.appName || "Unknown";
            if (!byApp.has(key))
                byApp.set(key, {
                    app: key,
                    icon: n.appIcon,
                    items: []
                });
            byApp.get(key).items.push(n);
        }
        return Array.from(byApp.values());
    }

    // Arrival time per notification id, for "5m ago" labels.
    property var _arrived: ({})

    signal popup(Notification notification)

    function arrivedAt(n) {
        return _arrived[n.id] ?? null;
    }

    // "now", "5m", "2h", "3d" relative to `now`.
    function age(n, now) {
        const t = arrivedAt(n);
        if (!t)
            return "";
        const min = Math.floor((now - t) / 60000);
        if (min < 1)
            return "now";
        if (min < 60)
            return min + "m";
        const h = Math.floor(min / 60);
        return h < 24 ? h + "h" : Math.floor(h / 24) + "d";
    }

    function isCritical(n) {
        return n.urgency === NotificationUrgency.Critical;
    }

    function dismissGroup(app) {
        const g = groups.find(g => g.app === app);
        if (g)
            g.items.slice().forEach(n => n.dismiss());
    }

    function clearAll() {
        list.slice().forEach(n => n.dismiss());
    }

    // Name or path from the notification to a usable image source ("" if none).
    function iconSource(name) {
        if (!name)
            return "";
        if (name.startsWith("/"))
            return "file://" + name;
        if (name.includes("://"))
            return name;
        return Quickshell.iconPath(name, true);
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true

        onNotification: n => {
            n.tracked = true;
            const arrived = Object.assign({}, root._arrived);
            arrived[n.id] = new Date();
            root._arrived = arrived;
            // Battery alerts are shown by services/Alerts.qml already: they
            // only go into the history.
            if (n.hints["x-rice-announced"])
                return;
            if (!ShellState.dnd || root.isCritical(n))
                root.popup(n);
        }
    }

    // `qs ipc call notifs clear`, `qs ipc call notifs dnd`
    IpcHandler {
        target: "notifs"
        function clear(): void {
            root.clearAll();
        }
        function dnd(): void {
            ShellState.dnd = !ShellState.dnd;
        }
    }
}
