import QtQuick
import qs.components
import qs.config
import qs.services
import qs.modules.auth
import qs.modules.launcher
import qs.modules.switcher
import qs.modules.settings
import "../../services/BarLogic.js" as Logic

// The dynamic island: one shape that morphs between states.
//
//   pill      resting: weather | date, time
//   media     temporary: a new track started        (Config.island.mediaTimeout)
//   osd       temporary: volume/brightness changed  (Config.island.osdTimeout)
//   notification temporary: a notification arrived (Config.island.notificationTimeout)
//   alert     temporary: charger, battery or idle countdown
//             (services/Alerts.qml owns its duration)
//   expanded  click: control center with tabs, opens on Overview (until Esc,
//             a click outside or on it, or the toggle shortcut). Volume,
//             brightness and critical notifications cover it for a moment
//   launcher  SUPER+R: app launcher, calculator, emoji, clipboard (until closed)
//   switcher  SUPER+W / SUPER+SHIFT+W: wallpaper and theme carousel (until
//             closed)
//   auth      a password prompt (polkit / sudo): takes over any state and
//             blocks the others until it ends
//   bluetooth a Bluetooth pairing request while the settings window is not
//             focused (services/BluetoothAgent.qml): like auth, but waits
//             while an auth prompt is open
//
// Other temporary events never interrupt the expanded state; only a countdown or a
// critical battery alert closes the control center or the launcher. Every view is laid
// out at its own target size and only fades, so nothing reflows while the
// shape animates.
Item {
    id: root

    // Output name of this island's screen. Events (notifications, OSD,
    // alerts) and the display prompts only show on the primary screen.
    property string screenName: ""
    readonly property bool isPrimary: Displays.primaryPort === "" || screenName === Displays.primaryPort

    // Starts on a pending password prompt (it survives config reloads).
    property string mode: Auth.active ? "auth" : (BluetoothAgent.showInIsland ? "bluetooth" : "pill")
    property string osdKind: "volume"
    property var notification: null
    // The current popup also shows over a fullscreen window
    // (NotificationOverlay); clicking the overlay clears this.
    property bool popupOverFullscreen: false
    readonly property bool notificationOverFullscreen: mode === "notification" && popupOverFullscreen
    // The running mode change happens without motion (notification
    // animations off).
    property bool instant: false

    readonly property bool expanded: mode === "expanded"
    readonly property bool launcherOpen: mode === "launcher"
    readonly property bool switcherOpen: mode === "switcher"
    readonly property bool authOpen: mode === "auth"
    readonly property bool bluetoothOpen: mode === "bluetooth"
    readonly property bool alertOpen: mode === "alert"
    readonly property bool projectionOpen: mode === "projection"
    readonly property bool displayConfirmOpen: mode === "displayConfirm"
    // Prompts that only end through their service (answer / cancel).
    readonly property bool prompting: Auth.active || BluetoothAgent.showInIsland || displayConfirmOpen
    // A popup is covering the open control center, which comes back after it.
    property bool covering: false
    readonly property bool dashboardOpen: expanded || covering
    // States that stay until closed and take the keyboard.
    readonly property bool interactive: dashboardOpen || launcherOpen || switcherOpen || authOpen || bluetoothOpen || projectionOpen || displayConfirmOpen

    // Every mode change goes through here: `instant` has to be set before
    // the shape's behaviors see the new size.
    function setMode(m) {
        instant = !Settings.notifications.animations && (m === "notification" || mode === "notification");
        mode = m;
        if (m !== "osd" && m !== "notification")
            covering = false;
    }

    function restingMode() {
        return Auth.active ? "auth" : (BluetoothAgent.showInIsland ? "bluetooth" : (displayMode() || (Alerts.kind !== "" && isPrimary ? "alert" : (covering ? "expanded" : "pill"))));
    }

    // Display prompt waiting on this island, or "".
    function displayMode() {
        if (!isPrimary)
            return "";
        if (Displays.pending)
            return "displayConfirm";
        if (Displays.popupRequested && !Session.locked)
            return "projection";
        return "";
    }

    // A display prompt appeared or ended: open it, or leave it.
    function _displayChanged() {
        if (Auth.active || BluetoothAgent.showInIsland)
            return;
        const want = displayMode();
        if (want !== "") {
            eventTimer.stop();
            ShellState.trayMenuItem = null;
            setMode(want);
        } else if (projectionOpen || displayConfirmOpen) {
            setMode(restingMode());
        }
    }

    // Opens the control center on Overview; an open one keeps its tab.
    function expand() {
        _showTab(dashboardOpen ? -1 : 0);
    }
    // index < 0 keeps the current tab.
    function _showTab(index) {
        if (prompting)
            return;
        if (index >= 0)
            controlCenter.current = index;
        eventTimer.stop();
        setMode("expanded");
    }
    function collapse() {
        // A password or pairing prompt only ends through its service.
        if (prompting)
            return;
        // Closing the projection popup keeps the screens as they are.
        if (projectionOpen) {
            Displays.closePopup();
            return;
        }
        eventTimer.stop();
        ShellState.trayMenuItem = null;
        setMode("pill");
    }
    function toggle() {
        interactive ? collapse() : expand();
    }
    function openLauncher(tab) {
        if (prompting)
            return;
        eventTimer.stop();
        launcher.open(tab ?? 0);
        setMode("launcher");
    }
    function toggleLauncher() {
        launcherOpen ? collapse() : openLauncher(0);
    }
    // tab: 0 wallpaper, 1 theme.
    function openSwitcher(tab) {
        if (prompting)
            return;
        eventTimer.stop();
        ShellState.trayMenuItem = null;
        setMode("switcher");
        switcher.open(tab);
    }
    // Open on the other tab switches to it instead of closing.
    function toggleSwitcher(tab) {
        if (switcherOpen && switcher.current === tab)
            collapse();
        else if (switcherOpen)
            switcher.current = tab;
        else
            openSwitcher(tab);
    }
    // Open the control center on a tab by name ("Overview", "General", ...).
    function openTab(name) {
        const i = controlCenter.tabs.findIndex(t => t.name.toLowerCase() === name.toLowerCase());
        if (i >= 0 && controlCenter.tabs[i].ready)
            _showTab(i);
        else
            expand();
    }
    function showEvent(kind, timeout, critical) {
        if (!isPrimary)
            return;
        if (dashboardOpen) {
            if (!Logic.coversDashboard(kind, critical === true, pointer.hovered))
                return;
            // Before the mode changes, so the island stays interactive.
            covering = true;
        } else if (interactive) {
            return;
        }
        // Volume and brightness may cover a charger or battery alert; a
        // countdown is never covered.
        if (alertOpen && (kind !== "osd" || Alerts.countingDown))
            return;
        setMode(kind);
        eventTimer.interval = timeout;
        eventTimer.restart();
    }

    Timer {
        id: eventTimer
        onTriggered: root.setMode(root.restingMode())
    }

    Connections {
        target: Auth
        function onActiveChanged() {
            eventTimer.stop();
            ShellState.trayMenuItem = null;
            root.setMode(root.restingMode());
        }
    }
    Connections {
        target: BluetoothAgent
        function onShowInIslandChanged() {
            if (Auth.active)
                return;
            if (BluetoothAgent.showInIsland) {
                eventTimer.stop();
                ShellState.trayMenuItem = null;
                root.setMode("bluetooth");
            } else if (root.mode === "bluetooth") {
                root.setMode(root.restingMode());
            }
        }
    }
    Connections {
        target: Alerts
        function onRaised() {
            if (!root.isPrimary || root.prompting || (root.interactive && !Alerts.preempts))
                return;
            eventTimer.stop();
            ShellState.trayMenuItem = null;
            root.setMode("alert");
        }
        function onKindChanged() {
            if (Alerts.kind === "" && root.alertOpen)
                root.setMode(root.restingMode());
        }
    }
    Connections {
        target: Displays
        function onPendingChanged() {
            root._displayChanged();
        }
        function onPopupRequestedChanged() {
            root._displayChanged();
        }
        function onPrimaryPortChanged() {
            root._displayChanged();
        }
    }
    Connections {
        target: Session
        function onLockedChanged() {
            if (Session.locked && root.dashboardOpen)
                root.collapse();
            root._displayChanged();
        }
    }
    // A prompt already waiting when the island is (re)created.
    Component.onCompleted: _displayChanged()
    // Something in the control center handed over to another window.
    Connections {
        target: ShellState
        function onDashboardDismissed() {
            if (root.dashboardOpen)
                root.collapse();
        }
    }
    Connections {
        target: Media
        function onTrackChanged() {
            if (Notifs.allowsTrackPopup())
                root.showEvent("media", Config.island.mediaTimeout);
        }
    }
    Connections {
        target: Notifs
        function onPopup(n, overFullscreen) {
            root.notification = n;
            root.popupOverFullscreen = overFullscreen;
            const t = n.expireTimeout > 0 ? n.expireTimeout : Config.island.notificationTimeout;
            const critical = Notifs.isCritical(n);
            root.showEvent("notification", critical ? Config.island.criticalTimeout : Math.min(t, Config.island.notificationTimeout), critical);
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
    Connections {
        target: Input
        function onLayoutSwitched() {
            root.osdKind = "layout";
            root.showEvent("osd", Config.island.osdTimeout);
        }
    }
    Connections {
        target: OsdMessage
        function onShown() {
            root.osdKind = "message";
            root.showEvent("osd", Config.island.osdTimeout);
        }
    }
    Connections {
        target: DdcBrightness
        function onChanged() {
            root.osdKind = "ddc";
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
        case "bluetooth":
            return {
                w: pairingView.implicitWidth,
                h: pairingView.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "projection":
            return {
                w: projectionView.implicitWidth,
                h: projectionView.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "displayConfirm":
            return {
                w: displayConfirmView.implicitWidth,
                h: displayConfirmView.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "launcher":
            return {
                w: launcher.implicitWidth,
                h: launcher.implicitHeight,
                r: Appearance.island.expandedRadius
            };
        case "switcher":
            return {
                w: switcher.implicitWidth,
                h: switcher.implicitHeight,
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
        case "alert":
            return {
                w: alertView.implicitWidth,
                h: alertView.implicitHeight,
                r: alertView.implicitHeight / 2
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

    IslandShape {
        id: shape

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.current.w
        height: root.current.h
        radius: root.current.r
        hovered: shapeArea.containsMouse && !root.interactive

        Behavior on width {
            enabled: !root.instant
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.morphCurve
                easing.overshoot: Appearance.anim.morphOvershoot
            }
        }
        Behavior on height {
            enabled: !root.instant
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.morphCurve
                easing.overshoot: Appearance.anim.morphOvershoot
            }
        }
        Behavior on radius {
            enabled: !root.instant
            NumberAnimation {
                duration: Appearance.anim.slow
                easing.type: Appearance.anim.curve
            }
        }

        HoverHandler {
            id: pointer
        }

        // Click anywhere on the shape toggles the expanded state. Declared
        // before the views so their buttons sit on top and get clicks first.
        MouseArea {
            id: shapeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.launcherOpen || root.switcherOpen || root.authOpen || root.bluetoothOpen || root.projectionOpen || root.displayConfirmOpen ? Qt.ArrowCursor : Qt.PointingHandCursor
            // A notification event opens the list it belongs to. Clicks on
            // the launcher background do nothing (it closes with Esc,
            // SUPER+R or a click outside).
            onClicked: {
                if (root.launcherOpen || root.switcherOpen || root.authOpen || root.bluetoothOpen || root.projectionOpen || root.displayConfirmOpen)
                    return;
                if (root.alertOpen)
                    Alerts.dismiss();
                else if (root.mode === "notification")
                    root.openTab("overview");
                else if (root.covering)
                    root.expand();
                else
                    root.toggle();
            }
        }

        IslandView {
            instant: root.instant
            active: root.mode === "pill"
            anchors.verticalCenter: parent.verticalCenter
            PillView {
                id: pillView
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "media"
            anchors.top: parent.top
            MediaEventView {
                id: mediaView
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "osd"
            anchors.top: parent.top
            OsdView {
                id: osdView
                kind: root.osdKind
            }
        }
        IslandView {
            instant: root.instant
            active: root.alertOpen
            anchors.top: parent.top
            AlertView {
                id: alertView
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "notification"
            anchors.top: parent.top
            NotificationEventView {
                id: notificationView
                notification: root.notification
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "expanded"
            anchors.top: parent.top
            ControlCenter {
                id: controlCenter
                shown: root.mode === "expanded"
                onSettingsRequested: {
                    root.collapse();
                    ShellState.settingsOpen = true;
                }
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "launcher"
            anchors.top: parent.top
            Launcher {
                id: launcher
                onCloseRequested: root.collapse()
            }
        }
        IslandView {
            instant: root.instant
            active: root.switcherOpen
            anchors.top: parent.top
            Switcher {
                id: switcher
                onCloseRequested: root.collapse()
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "auth"
            anchors.top: parent.top
            AuthView {
                id: authView
                shown: root.mode === "auth"
            }
        }
        IslandView {
            instant: root.instant
            active: root.mode === "bluetooth"
            anchors.top: parent.top
            PairingView {
                id: pairingView
                shown: root.mode === "bluetooth"
            }
        }
        IslandView {
            instant: root.instant
            active: root.projectionOpen
            anchors.top: parent.top
            ProjectionView {
                id: projectionView
                shown: root.projectionOpen
            }
        }
        IslandView {
            instant: root.instant
            active: root.displayConfirmOpen
            anchors.top: parent.top
            DisplayConfirmView {
                id: displayConfirmView
                shown: root.displayConfirmOpen
            }
        }
    }
}
