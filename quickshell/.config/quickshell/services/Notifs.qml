pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "NotifPolicy.js" as Policy

// Notification daemon (replaces mako/dunst). Every notification is kept
// (tracked) until the user dismisses it from the control center, unless its
// app is blocked. New ones are announced through `popup` so the island can
// show them; Do Not Disturb, games and the per-app rules decide that (see
// NotifPolicy.js). This singleton also owns the effective Do Not Disturb.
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

    signal popup(Notification notification, bool overFullscreen)

    readonly property var schedule: ({
            enabled: Settings.notifications.scheduleEnabled,
            start: Settings.notifications.scheduleStart,
            end: Settings.notifications.scheduleEnd,
            days: Settings.notifications.scheduleDays
        })
    // Whether the island may announce a new track right now.
    function allowsTrackPopup() {
        _tick();
        return Policy.showTrackPopup({
            trackPopups: Settings.notifications.trackPopups,
            hideInGames: Settings.notifications.hideInGames
        }, {
            dnd: dnd,
            gaming: gaming
        });
    }
    // Refreshed every minute (which also covers resume from suspend) and on
    // every change or incoming notification.
    readonly property bool dnd: Policy.effectiveDnd(Settings.notifications.dnd, Settings.notifications.dndUntil, schedule, _clock)
    readonly property bool gaming: Policy.isGame(ToplevelManager.activeToplevel?.appId, Settings.notifications.gameClasses)
    property date _clock: new Date()

    function _tick() {
        _clock = new Date();
    }

    function setDnd(on) {
        Settings.notifications.dndUntil = Policy.overrideUntil(schedule, new Date());
        Settings.notifications.dnd = on;
        _tick();
    }

    function toggleDnd() {
        setDnd(!dnd);
    }

    // key: enabled | start | end | days. Editing the schedule drops a manual
    // override; switching it on or off also clears the manual state.
    function setSchedule(key, value) {
        const n = Settings.notifications;
        n.dndUntil = 0;
        if (key === "enabled") {
            n.dnd = false;
            n.scheduleEnabled = value;
        } else if (key === "start") {
            n.scheduleStart = value;
        } else if (key === "end") {
            n.scheduleEnd = value;
        } else if (key === "days") {
            n.scheduleDays = value;
        }
        _tick();
    }

    function setApp(name, key, value) {
        const apps = Object.assign({}, Settings.notifications.apps);
        apps[name] = Object.assign({}, apps[name], {
            [key]: value
        });
        Settings.notifications.apps = apps;
    }

    function removeApp(name) {
        const apps = Object.assign({}, Settings.notifications.apps);
        delete apps[name];
        Settings.notifications.apps = apps;
    }

    // List an app in the settings page after its first notification. Not
    // before the saved file is read, which this would overwrite.
    function _remember(name, icon) {
        if (!Settings.loaded || Settings.notifications.apps?.[name])
            return;
        const apps = Object.assign({}, Settings.notifications.apps);
        apps[name] = {
            mode: "allow",
            priority: false,
            icon: icon
        };
        Settings.notifications.apps = apps;
    }

    function _receive(n) {
        const app = n.appName || "Unknown";
        // Battery alerts are shown by services/Alerts.qml already: they only
        // go into the history and are not listed as an app.
        const announced = !!n.hints["x-rice-announced"];
        _tick();
        const s = Settings.notifications;
        const d = Policy.decide({
            app: app,
            critical: isCritical(n),
            announced: announced
        }, {
            enabled: s.enabled,
            apps: s.apps,
            hideInGames: s.hideInGames,
            showOverFullscreen: s.showOverFullscreen
        }, {
            dnd: dnd,
            gaming: gaming
        });
        if (!announced)
            _remember(app, n.appIcon);
        // Left untracked, a blocked notification is dropped.
        if (d.action === "drop")
            return;
        n.tracked = true;
        const arrived = Object.assign({}, _arrived);
        arrived[n.id] = new Date();
        _arrived = arrived;
        if (d.action === "popup")
            popup(n, d.overFullscreen);
    }

    Connections {
        target: Time
        function onNowChanged() {
            root._tick();
        }
    }

    function arrivedAt(n) {
        return _arrived[n.id] ?? null;
    }

    // Group header of the shell's own senders. The app name itself stays in
    // English: the per-app rules key on it.
    function appLabel(app) {
        switch (app) {
        case "System update":
            return I18n.tr("System update");
        case "Capture":
            return I18n.tr("Capture");
        case "Network":
            return I18n.tr("Network");
        }
        return app;
    }

    // "now", "5m", "2h", "3d" relative to `now`.
    function age(n, now) {
        const t = arrivedAt(n);
        if (!t)
            return "";
        const min = Math.floor((now - t) / 60000);
        if (min < 1)
            return I18n.tr("now");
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

        onNotification: n => root._receive(n)
    }

    // `qs ipc call notifs clear`, `... dnd`, `... info`
    IpcHandler {
        target: "notifs"
        // clear and dnd are the keybinds: both say what happened in the island.
        function clear(): void {
            const n = root.count;
            root.clearAll();
            OsdMessage.show("\u{f039f}", n === 0 ? I18n.tr("No notifications") : (n === 1 ? I18n.tr("1 notification cleared") : I18n.tr("%1 notifications cleared").arg(n))); // notification-clear-all
        }
        function dnd(): void {
            root.toggleDnd();
            OsdMessage.show(root.dnd ? "\u{f00a0}" : "\u{f009a}", root.dnd ? I18n.tr("Do not disturb on") : I18n.tr("Do not disturb off")); // bell-sleep / bell
        }
        function info(): string {
            const s = Settings.notifications;
            return JSON.stringify({
                enabled: s.enabled,
                dnd: root.dnd,
                dndUntil: s.dndUntil,
                scheduleEnabled: s.scheduleEnabled,
                gaming: root.gaming,
                count: root.count,
                activeClass: ToplevelManager.activeToplevel?.appId ?? "",
                apps: s.apps
            });
        }
    }
}
