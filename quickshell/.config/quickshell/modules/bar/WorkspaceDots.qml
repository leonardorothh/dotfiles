import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.services
import "../../services/WorkspaceLogic.js" as Logic

// Workspace indicator (control center footer, and optionally the pill). Shows workspaces
// 1..max(minimum, highest existing). Active: elongated accent dot; occupied:
// solid; empty: faint. Click switches workspace. With workspaces per monitor,
// the ones of the screen it is on.
Row {
    id: root

    property int minimum: BarSettings.workspaceMin

    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.id > 0)
    readonly property string screenName: QsWindow.window?.screen?.name ?? ""
    readonly property var monitor: Workspaces.perMonitor ? (Hyprland.monitors.values.find(m => m.name === screenName) ?? Hyprland.focusedMonitor) : Hyprland.focusedMonitor
    readonly property var view: Logic.dots(workspaces.map(w => w.id), monitor?.activeWorkspace?.id ?? 1, minimum, Workspaces.blockFor(monitor?.name ?? ""))

    spacing: Appearance.spacing.xs + 2

    // Hyprland with a Lua config takes Lua dispatcher calls instead of the
    // classic "workspace N" syntax.
    function focusWorkspace(id) {
        // A workspace that does not exist yet is created on the focused
        // monitor: focus this one first.
        if (Workspaces.perMonitor && monitor && monitor !== Hyprland.focusedMonitor && Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ monitor = \"" + monitor.name + "\" })");
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + id + " })" : "workspace " + id);
    }

    function _occupied(id) {
        const ws = workspaces.find(w => w.id === id);
        return ws ? ws.toplevels.values.length > 0 : false;
    }

    Repeater {
        model: root.view.count

        Rectangle {
            id: dot
            required property int index
            readonly property int wsId: root.view.base + index + 1
            readonly property bool active: index + 1 === root.view.active
            readonly property bool occupied: root._occupied(wsId)

            anchors.verticalCenter: parent.verticalCenter
            width: active ? 22 : 8
            height: 8
            radius: 4
            color: active ? Colors.primary : (occupied ? Colors.alpha(Colors.foreground, area.containsMouse ? 0.85 : 0.6) : Colors.alpha(Colors.foreground, area.containsMouse ? 0.4 : 0.18))

            Behavior on width {
                NumberAnimation {
                    duration: Appearance.anim.normal
                    easing.type: Appearance.anim.curve
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: Appearance.anim.normal
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.focusWorkspace(dot.wsId)
            }
        }
    }
}
