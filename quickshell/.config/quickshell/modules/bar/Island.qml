import QtQuick
import qs.config
import qs.services
import qs.modules.auth
import qs.modules.launcher

// The dynamic island: one shape that morphs between states.
//
//   pill      resting: weather | date, time
//   media     temporary: a new track started        (Config.island.mediaTimeout)
//   osd       temporary: volume/brightness changed  (Config.island.osdTimeout)
//   notification temporary: a notification arrived (Config.island.notificationTimeout)
//   expanded  click: control center with tabs (until closed)
//   launcher  SUPER+R: app launcher, calculator, emoji, clipboard (until closed)
//   auth      a password prompt (polkit / sudo): takes over any state and
//             blocks the others until it ends
//
// Temporary events never interrupt the expanded state. Every view is laid
// out at its own target size and only fades, so nothing reflows while the
// shape animates.
Item {
    id: root

    // Starts on a pending password prompt (it survives config reloads).
    property string mode: Auth.active ? "auth" : "pill"
    property string osdKind: "volume"
    property var notification: null

    readonly property bool expanded: mode === "expanded"
    readonly property bool launcherOpen: mode === "launcher"
    readonly property bool authOpen: mode === "auth"
    // States that stay until closed and take the keyboard.
    readonly property bool interactive: expanded || launcherOpen || authOpen

    function expand() {
        if (Auth.active)
            return;
        eventTimer.stop();
        mode = "expanded";
    }
    function collapse() {
        // A password prompt only ends through Auth (submit/cancel).
        if (Auth.active)
            return;
        eventTimer.stop();
        ShellState.trayMenuItem = null;
        mode = "pill";
    }
    function toggle() {
        interactive ? collapse() : expand();
    }
    function openLauncher(tab) {
        if (Auth.active)
            return;
        eventTimer.stop();
        launcher.open(tab ?? 0);
        mode = "launcher";
    }
    function toggleLauncher() {
        launcherOpen ? collapse() : openLauncher(0);
    }
    // Open the control center on a tab by name ("Overview", "General", ...).
    function openTab(name) {
        const i = controlCenter.tabs.findIndex(t => t.name.toLowerCase() === name.toLowerCase());
        if (i >= 0 && controlCenter.tabs[i].ready)
            controlCenter.current = i;
        expand();
    }
    function showEvent(kind, timeout) {
        if (interactive)
            return;
        mode = kind;
        eventTimer.interval = timeout;
        eventTimer.restart();
    }

    Timer {
        id: eventTimer
        onTriggered: root.mode = "pill"
    }

    Connections {
        target: Auth
        function onActiveChanged() {
            eventTimer.stop();
            ShellState.trayMenuItem = null;
            root.mode = Auth.active ? "auth" : "pill";
        }
    }
    Connections {
        target: Media
        function onTrackChanged() {
            root.showEvent("media", Config.island.mediaTimeout);
        }
    }
    Connections {
        target: Notifs
        function onPopup(n) {
            root.notification = n;
            const t = n.expireTimeout > 0 ? n.expireTimeout : Config.island.notificationTimeout;
            root.showEvent("notification", Notifs.isCritical(n) ? Config.island.criticalTimeout : Math.min(t, Config.island.notificationTimeout));
        }
    }
    Connections {
        target: Audio
        function onChanged() {
            root.osdKind = "volume";
            root.showEvent("osd", Config.island.osdTimeout);
        }
    }
    Connections {
        target: Brightness
        function onChanged() {
            root.osdKind = "brightness";
            root.showEvent("osd", Config.island.osdTimeout);
        }
    }

    // Target geometry per state.
    readonly property var current: {
        switch (mode) {
        case "auth":
            return {
                w: authView.implicitWidth,
                h: authView.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "launcher":
            return {
                w: launcher.implicitWidth,
                h: launcher.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "expanded":
            return {
                w: controlCenter.implicitWidth,
                h: controlCenter.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "media":
            return {
                w: mediaView.implicitWidth,
                h: mediaView.implicitHeight,
                r: mediaView.implicitHeight / 2
            };
        case "notification":
            return {
                w: notificationView.implicitWidth,
                h: notificationView.implicitHeight,
                r: notificationView.implicitHeight / 2
            };
        case "osd":
            return {
                w: osdView.implicitWidth,
                h: osdView.implicitHeight,
                r: osdView.implicitHeight / 2
            };
        default:
            return {
                w: pillView.implicitWidth + Appearance.island.pillPadding * 2,
                h: Appearance.island.pillHeight,
                r: Appearance.island.pillHeight / 2
            };
        }
    }

    implicitWidth: shape.width
    implicitHeight: shape.height

    Rectangle {
        id: shape

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.current.w
        height: root.current.h
        radius: root.current.r
        color: Colors.alpha(Colors.background, Appearance.island.backgroundOpacity)
        border.width: 1
        border.color: Colors.alpha(Colors.border, 0.6)
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.morphCurve
                easing.overshoot: Appearance.anim.morphOvershoot
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.morphCurve
                easing.overshoot: Appearance.anim.morphOvershoot
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.curve
            }
        }

        // Hover feedback on the whole shape.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Colors.foreground
            opacity: shapeArea.containsMouse && !root.interactive ? 0.05 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Appearance.anim.fast
                }
            }
        }

        // Click anywhere on the shape toggles the expanded state. Declared
        // before the views so their buttons sit on top and get clicks first.
        MouseArea {
            id: shapeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.launcherOpen || root.authOpen ? Qt.ArrowCursor : Qt.PointingHandCursor
            // A notification event opens the list it belongs to. Clicks on
            // the launcher background do nothing (it closes with Esc,
            // SUPER+R or a click outside).
            onClicked: {
                if (root.launcherOpen || root.authOpen)
                    return;
                root.mode === "notification" ? root.openTab("overview") : root.toggle();
            }
        }

        IslandView {
            active: root.mode === "pill"
            anchors.verticalCenter: parent.verticalCenter
            PillView {
                id: pillView
            }
        }
        IslandView {
            active: root.mode === "media"
            anchors.top: parent.top
            MediaEventView {
                id: mediaView
            }
        }
        IslandView {
            active: root.mode === "osd"
            anchors.top: parent.top
            OsdView {
                id: osdView
                kind: root.osdKind
            }
        }
        IslandView {
            active: root.mode === "notification"
            anchors.top: parent.top
            NotificationEventView {
                id: notificationView
                notification: root.notification
            }
        }
        IslandView {
            active: root.mode === "expanded"
            anchors.top: parent.top
            ControlCenter {
                id: controlCenter
                onSettingsRequested: {
                    root.collapse();
                    ShellState.settingsOpen = true;
                }
            }
        }
        IslandView {
            active: root.mode === "launcher"
            anchors.top: parent.top
            Launcher {
                id: launcher
                onCloseRequested: root.collapse()
            }
        }
        IslandView {
            active: root.mode === "auth"
            anchors.top: parent.top
            AuthView {
                id: authView
                shown: root.mode === "auth"
            }
        }
    }
}
