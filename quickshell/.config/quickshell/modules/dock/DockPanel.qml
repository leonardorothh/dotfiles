import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import "../../services/DockLogic.js" as Logic

// The dock window of one screen. It spans the whole edge and is deep enough
// for the zoomed icons and the label; only the dock itself takes input (mask),
// or a thin strip at the screen edge while a dynamic dock is hidden.
//
// Geometry is computed along the edge ("along") and away from it ("depth"),
// then turned into window coordinates for the three positions.
PanelWindow {
    id: panel

    required property var modelData
    screen: modelData

    readonly property string position: DockSettings.position
    readonly property bool vertical: position !== "bottom"
    readonly property bool fixed: DockSettings.mode === "fixed"
    readonly property var tokens: Appearance.dock

    // Item whose menu is open, and whether an icon is being dragged: both
    // keep a dynamic dock on screen.
    property var menuItem: null
    property bool dragging: false

    // ---- slots ----
    readonly property var appKeys: DockApps.keys
    readonly property var slots: {
        const pinned = DockApps.items.filter(i => i.pinned).map(i => i.key);
        const running = DockApps.items.filter(i => !i.pinned).map(i => i.key);
        const out = DockSettings.appsButton ? ["@apps"] : [];
        out.push(...pinned);
        if (pinned.length > 0 && running.length > 0)
            out.push("@separator");
        out.push(...running);
        return out;
    }
    readonly property int iconCount: slots.filter(k => k !== "@separator").length

    // ---- sizes ----
    readonly property real strengthSetting: Appearance.anim.fast === 0 ? 1 : DockSettings.magnification
    readonly property real length: vertical ? height : width
    // Room the zoomed dock needs along the edge, about 2.5 icons grown.
    readonly property real growth: Appearance.s(DockSettings.iconSize) * (strengthSetting - 1) * 2.5
    readonly property int separatorSlot: slots.includes("@separator") ? 1 + tokens.spacing : 0
    readonly property int iconSize: Logic.fitSize(Appearance.s(DockSettings.iconSize), iconCount, length - 2 * tokens.gap - growth - separatorSlot, tokens.spacing, tokens.padding)
    readonly property int maxSize: Math.ceil(iconSize * strengthSetting)
    readonly property int thickness: iconSize + 2 * tokens.padding
    readonly property int windowDepth: tokens.gap + thickness + (maxSize - iconSize) + tokens.headroom
    readonly property int sideDepth: tokens.gap + thickness + (maxSize - iconSize) + tokens.labelWidth + tokens.spacing

    // ---- geometry along the edge ----
    readonly property var restWidths: slots.map(k => k === "@separator" ? 1 : iconSize)
    readonly property real restLength: restWidths.reduce((a, b) => a + b, 0) + tokens.spacing * Math.max(0, slots.length - 1)
    readonly property real restStart: Math.round((length - restLength) / 2)

    // Pointer position along the edge; kept when the pointer leaves, so the
    // icons shrink where they are.
    property real pointer: 0
    property real zoom: hover.hovered && shown && !menuItem && !dragging ? 1 : 0
    Behavior on zoom {
        NumberAnimation {
            duration: Appearance.anim.fast
            easing.type: Appearance.anim.curve
        }
    }
    readonly property var widths: {
        // Resting centers: the sizes must not feed back into themselves.
        const rest = Logic.place(restWidths, restWidths, tokens.spacing, restStart, null);
        const centers = rest.map((p, i) => p + restWidths[i] / 2);
        const sizes = Logic.magnify(centers, zoom > 0 ? pointer : null, iconSize, iconSize + tokens.spacing, 1 + (strengthSetting - 1) * zoom);
        return slots.map((k, i) => k === "@separator" ? 1 : sizes[i]);
    }
    readonly property var places: Logic.place(restWidths, widths, tokens.spacing, restStart, zoom > 0 ? pointer : null)
    readonly property real dockStart: (places.length > 0 ? places[0] : restStart) - tokens.padding
    readonly property real dockLength: places.length > 0 ? places[places.length - 1] + widths[widths.length - 1] + tokens.padding - dockStart : 0

    // ---- reveal ----
    property bool revealed: false
    readonly property bool held: menuItem !== null || dragging
    readonly property bool shown: fixed || held || DockApps.forced === "shown" || (revealed && DockApps.forced !== "hidden")
    // 1 on screen, 0 slid out past the edge.
    property real slide: shown ? 1 : 0
    Behavior on slide {
        NumberAnimation {
            duration: Appearance.anim.normal
            easing.type: Appearance.anim.curve
        }
    }
    readonly property real hiddenBy: (1 - slide) * (tokens.gap + thickness + maxSize)

    Timer {
        id: revealTimer
        interval: panel.tokens.revealDelayMs
        onTriggered: panel.revealed = true
    }
    Timer {
        id: hideTimer
        interval: panel.tokens.hideDelayMs
        onTriggered: panel.revealed = false
    }
    function _follow() {
        if (hover.hovered) {
            hideTimer.stop();
            // The pointer takes over from an IPC show or hide.
            DockApps.forced = "";
            if (!revealed)
                revealTimer.restart();
        } else {
            revealTimer.stop();
            if (!held)
                hideTimer.restart();
        }
    }
    // A dock on screen without the pointer (fixed, or shown over IPC) stays
    // revealed when the pointer takes over.
    onShownChanged: if (shown && !fixed)
        revealed = true
    onHeldChanged: if (!held && !hover.hovered)
        hideTimer.restart()

    // ---- window ----
    anchors.bottom: true
    anchors.left: position !== "right"
    anchors.right: position !== "left"
    anchors.top: vertical
    implicitWidth: vertical ? sideDepth : 0
    implicitHeight: vertical ? 0 : windowDepth
    exclusiveZone: fixed ? tokens.gap + thickness : 0
    color: "transparent"

    WlrLayershell.namespace: "rice-dock"
    WlrLayershell.layer: WlrLayer.Top

    // Window coordinates of a box `deep` thick, `depth` away from the edge.
    function boxX(along, depth, alongSize, deep) {
        if (position === "left")
            return depth;
        if (position === "right")
            return width - depth - deep;
        return along;
    }
    function boxY(along, depth, alongSize, deep) {
        return vertical ? along : height - depth - deep;
    }

    // The input area: from the screen edge to the dock (to the zoomed icons
    // while hovered), or the hot strip along the resting dock while hidden.
    Item {
        id: hit
        readonly property real along: panel.shown ? panel.dockStart : panel.restStart - panel.tokens.padding
        readonly property real alongSize: panel.slots.length === 0 ? 0 : (panel.shown ? panel.dockLength : panel.restLength + 2 * panel.tokens.padding)
        readonly property real deep: !panel.shown ? panel.tokens.revealStrip : panel.tokens.gap + (hover.hovered ? panel.tokens.padding + panel.maxSize : panel.thickness)

        x: panel.boxX(along, 0, alongSize, deep)
        y: panel.boxY(along, 0, alongSize, deep)
        width: panel.vertical ? deep : alongSize
        height: panel.vertical ? alongSize : deep
    }
    mask: Region {
        item: hit
    }

    Item {
        anchors.fill: parent

        HoverHandler {
            id: hover
            onHoveredChanged: panel._follow()
            onPointChanged: if (hovered)
                panel.pointer = panel.vertical ? point.position.y : point.position.x
        }

        Item {
            id: content
            width: parent.width
            height: parent.height
            visible: panel.slide > 0 && panel.slots.length > 0
            transform: Translate {
                x: panel.position === "left" ? -panel.hiddenBy : (panel.position === "right" ? panel.hiddenBy : 0)
                y: panel.vertical ? 0 : panel.hiddenBy
            }

            Rectangle {
                x: panel.boxX(panel.dockStart, panel.tokens.gap, panel.dockLength, panel.thickness)
                y: panel.boxY(panel.dockStart, panel.tokens.gap, panel.dockLength, panel.thickness)
                width: panel.vertical ? panel.thickness : panel.dockLength
                height: panel.vertical ? panel.dockLength : panel.thickness
                radius: Math.min(panel.thickness / 2, Appearance.rounding.large * 1.2)
                color: Colors.alpha(Colors.background, Appearance.island.backgroundOpacity)
                border.width: 1
                border.color: Colors.alpha(Colors.border, 0.6)
            }

            Repeater {
                // Keyed by value, so a rebuilt list keeps its delegates.
                model: ScriptModel {
                    values: panel.slots
                }

                Item {
                    id: slot

                    required property string modelData
                    readonly property int index: panel.slots.indexOf(modelData)
                    readonly property bool separator: modelData === "@separator"
                    readonly property real along: panel.places[index] ?? 0
                    readonly property real alongSize: panel.widths[index] ?? 0
                    // Separators stay put; icons grow away from the edge.
                    readonly property real deep: separator ? panel.iconSize : alongSize
                    readonly property real depth: panel.tokens.gap + panel.tokens.padding

                    x: panel.boxX(along, depth, alongSize, deep)
                    y: panel.boxY(along, depth, alongSize, deep)
                    width: panel.vertical ? deep : alongSize
                    height: panel.vertical ? alongSize : deep
                    // The hovered icon's label draws over its neighbors.
                    z: icon.item?.hovered ? 1 : 0

                    Rectangle {
                        visible: slot.separator
                        anchors.fill: parent
                        color: Colors.alpha(Colors.foreground, 0.2)
                    }

                    Loader {
                        id: icon
                        active: !slot.separator
                        sourceComponent: DockItem {
                            item: slot.modelData === "@apps" ? null : DockApps.item(slot.modelData)
                            position: panel.position
                            size: slot.alongSize
                            maxSize: panel.maxSize
                            showLabel: panel.shown && !panel.held
                            onActivated: item ? DockApps.activate(item) : ShellState.launcherRequested(panel.modelData)
                            onLaunched: item ? DockApps.launchNew(item) : ShellState.launcherRequested(panel.modelData)
                        }
                    }
                }
            }
        }
    }
}
