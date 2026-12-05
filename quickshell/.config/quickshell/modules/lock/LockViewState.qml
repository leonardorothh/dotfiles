import QtQuick
import Quickshell
import qs.config
import qs.services
import "LockLogic.js" as Logic

// What the lock island shows, shared by the surfaces of every monitor.
Scope {
    id: root

    // The LockScreen scope: password, busy, unlocking.
    required property var lock

    // The password card is open.
    property bool revealed: false
    // What happened last: "password" | "osd" | "alert".
    property string latest: "alert"
    property string osdKind: "volume"
    readonly property bool osdActive: osdTimer.running

    readonly property string current: Logic.view({
        revealed: revealed,
        unlocking: lock.unlocking,
        latest: latest,
        alert: Alerts.kind !== "",
        preempts: Alerts.preempts,
        osdActive: osdActive
    })

    // A key press or a click: open (or return to) the password card.
    function reveal() {
        revealed = true;
        latest = "password";
        hideTimer.restart();
    }

    function dismiss() {
        revealed = false;
        latest = "password";
        hideTimer.stop();
    }

    function showOsd(kind) {
        osdKind = kind;
        latest = "osd";
        osdTimer.restart();
    }

    function reset() {
        dismiss();
        latest = "alert";
        osdTimer.stop();
    }

    // An empty field closes the card again.
    Timer {
        id: hideTimer
        interval: Appearance.lock.hideFieldMs
        onTriggered: if (root.lock.password.length === 0 && !root.lock.busy)
            root.revealed = false
    }

    Timer {
        id: osdTimer
        interval: Config.island.osdTimeout
    }

    Connections {
        target: Alerts
        enabled: Session.locked
        function onRaised() {
            root.latest = "alert";
        }
    }
    Connections {
        target: Audio
        enabled: Session.locked
        function onChanged() {
            root.showOsd("volume");
        }
    }
    Connections {
        target: Brightness
        enabled: Session.locked
        function onChanged() {
            root.showOsd("brightness");
        }
    }
}
