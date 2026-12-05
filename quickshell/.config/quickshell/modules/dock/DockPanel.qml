import QtQuick
import Quickshell
import Quickshell.Hyprland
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
    readonly property bool fullWidth: DockSettings.fullWidth
    // Distance from the screen edge (user setting).
    readonly property int gap: Appearance.s(DockSettings.edgeGap)

    // Item whose menu is open, and whether an icon is being dragged: both
    // keep a dynamic dock on screen.
    property string menuKey: ""
    readonly property var menuItem: menuKey ? DockApps.item(menuKey) : null
    property string dragKey: ""
    readonly property bool dragging: dragKey !== ""
    // Pointer of a drag, along the edge and away from it.
    property real dragAlong: 0
    property real dragDepth: 0

    function openMenu(key) {
        dragKey = "";
        menuKey = key;
    }
    function closeMenu() {
        menuKey = "";
    }
    function moveDrag(at) {
        dragAlong = vertical ? at.y : at.x;
        dragDepth = position === "left" ? at.x : (position === "right" ? width - at.x : height - at.y);
    }
    function endDrag(at) {
        moveDrag(at);
        const key = dragKey;
        const index = dropAt;
        dragKey = "";
        if (key && index >= 0)
            DockApps.pin(key, index);
    }
    // The last window of an app may close under its menu or its drag.
    onAppKeysChanged: {
        if (menuKey && !appKeys.includes(menuKey))
            menuKey = "";
        if (dragKey && !appKeys.includes(dragKey))
            dragKey = "";
    }
    Connections {
        target: DockApps
        function onMenuAsked(key) {
            panel.openMenu(key);
        }
    }

    // ---- slots ----
    readonly property var appKeys: DockApps.keys
    // The slots as they are, and as shown while a drag opens a gap.
    readonly property var baseSlots: {
        const pinned = DockApps.items.filter(i => i.pinned).map(i => i.key);
        const running = DockApps.items.filter(i => !i.pinned).map(i => i.key);
        const out = DockSettings.appsButton ? ["@apps"] : [];
        out.push(...pinned);
        if (pinned.length > 0 && running.length > 0)
            out.push("@separator");
        out.push(...running);
        return out;
    }
    readonly property var slots: {
        if (!dragging || dropAt < 0)
            return baseSlots;
        const pinned = DockApps.items.filter(i => i.pinned && i.key !== dragKey).map(i => i.key);
        const running = DockApps.items.filter(i => !i.pinned && i.key !== dragKey).map(i => i.key);
        pinned.splice(dropAt, 0, dragKey);
        const out = DockSettings.appsButton ? ["@apps"] : [];
        out.push(...pinned);
        if (running.length > 0)
            out.push("@separator");
        out.push(...running);
        return out;
    }
    // Drop position among the other pins, -1 outside the pinned group. Worked
    // out from the resting layout, so the opening gap does not move it.
    readonly property int dropAt: {
        if (!dragging || dragDepth > gap + thickness + iconSize)
            return -1;
        const widths = baseSlots.map(k => k === "@separator" ? 1 : iconSize);
        const total = widths.reduce((a, b) => a + b, 0) + tokens.spacing * Math.max(0, widths.length - 1);
        const at = Logic.place(widths, widths, tokens.spacing, Math.round((length - total) / 2), null);
        const pinned = DockApps.items.filter(i => i.pinned).map(i => i.key);
        const slot = iconSize + tokens.spacing;
        const first = at[DockSettings.appsButton ? 1 : 0] ?? 0;
        const from = pinned.length > 0 ? first - slot / 2 : first - slot;
        const to = pinned.length > 0 ? at[baseSlots.indexOf(pinned[pinned.length - 1])] + iconSize + slot / 2 : first;
        const others = pinned.filter(k => k !== dragKey).map(k => at[baseSlots.indexOf(k)] + iconSize / 2);
        return Logic.dropIndex(others, dragAlong, from, to);
    }
    readonly property int iconCount: baseSlots.filter(k => k !== "@separator").length

    // ---- sizes ----
    readonly property real strengthSetting: Appearance.anim.fast === 0 ? 1 : DockSettings.magnification
    readonly property real length: vertical ? height : width
    // Room the zoomed dock needs along the edge, about 2.5 icons grown.
    readonly property real growth: Appearance.s(DockSettings.iconSize) * (strengthSetting - 1) * 2.5
    readonly property int separatorSlot: baseSlots.includes("@separator") ? 1 + tokens.spacing : 0
    readonly property int iconSize: Logic.fitSize(Appearance.s(DockSettings.iconSize), iconCount, length - 2 * tokens.margin - growth - separatorSlot, tokens.spacing, tokens.padding)
    readonly property int maxSize: Math.ceil(iconSize * strengthSetting)
    readonly property int thickness: iconSize + 2 * tokens.padding
    readonly property int windowDepth: gap + thickness + (maxSize - iconSize) + tokens.headroom
    readonly property int sideDepth: gap + thickness + (maxSize - iconSize) + tokens.labelWidth + tokens.spacing

    // ---- geometry along the edge ----
    readonly property var restWidths: slots.map(k => k === "@separator" ? 1 : iconSize)
    readonly property real restLength: restWidths.reduce((a, b) => a + b, 0) + tokens.spacing * Math.max(0, slots.length - 1)
    readonly property real restStart: Math.round((length - restLength) / 2)

    readonly property var restPlaces: Logic.place(baseSlots.map(k => k === "@separator" ? 1 : iconSize), baseSlots.map(k => k === "@separator" ? 1 : iconSize), tokens.spacing, restStart, null)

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

    // The background: around the icons, or the whole edge.
    readonly property real shapeStart: fullWidth ? 0 : dockStart
    readonly property real shapeLength: slots.length === 0 ? 0 : (fullWidth ? length : dockLength)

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
    readonly property real hiddenBy: (1 - slide) * (gap + thickness + maxSize)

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
    exclusiveZone: fixed ? gap + thickness : 0
    color: "transparent"

    WlrLayershell.namespace: "rice-dock"
    WlrLayershell.layer: WlrLayer.Top
    // The keyboard only while a menu is open (Esc closes it).
    WlrLayershell.keyboardFocus: menuItem ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.menuItem !== null
        onCleared: panel.closeMenu()
    }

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

    // The input area: from the screen edge to the dock, or the hot strip
    // along the resting dock while hidden.
    Item {
        id: hit
        readonly property real along: panel.fullWidth ? 0 : (panel.shown ? panel.dockStart : panel.restStart - panel.tokens.padding)
        readonly property real alongSize: panel.slots.length === 0 ? 0 : (panel.fullWidth ? panel.length : (panel.shown ? panel.dockLength : panel.restLength + 2 * panel.tokens.padding))
        readonly property real deep: panel.shown ? panel.gap + panel.thickness : panel.tokens.revealStrip

        x: panel.boxX(along, 0, alongSize, deep)
        y: panel.boxY(along, 0, alongSize, deep)
        width: panel.vertical ? deep : alongSize
        height: panel.vertical ? alongSize : deep
    }
    // Room for the zoomed icons while hovered, only along the icons.
    Item {
        id: zoomHit
        readonly property bool open: panel.shown && hover.hovered
        readonly property real alongSize: open ? panel.dockLength : 0
        readonly property real deep: open ? panel.gap + panel.tokens.padding + panel.maxSize : 0

        x: panel.boxX(panel.dockStart, 0, alongSize, deep)
        y: panel.boxY(panel.dockStart, 0, alongSize, deep)
        width: panel.vertical ? deep : alongSize
        height: panel.vertical ? alongSize : deep
    }
    mask: Region {
        item: hit

        Region {
            item: zoomHit
        }
        Region {
            item: menuBox
        }
    }

    Item {
        anchors.fill: parent
        focus: panel.menuItem !== null
        Keys.onEscapePressed: panel.closeMenu()

        // The menu opens over the icon, away from the edge.
        Item {
            id: menuBox

            readonly property int index: panel.baseSlots.indexOf(panel.menuKey)
            readonly property real center: index < 0 ? 0 : panel.restPlaces[index] + panel.iconSize / 2
            readonly property real depth: panel.gap + panel.thickness + panel.tokens.spacing

            width: panel.menuItem ? menu.width : 0
            height: panel.menuItem ? menu.height : 0
            visible: panel.menuItem !== null
            x: panel.vertical ? panel.boxX(0, depth, 0, width) : Math.max(panel.tokens.margin, Math.min(panel.width - width - panel.tokens.margin, center - width / 2))
            y: panel.vertical ? Math.max(panel.tokens.margin, Math.min(panel.height - height - panel.tokens.margin, center - height / 2)) : panel.boxY(0, depth, 0, height)
            z: 1

            DockMenu {
                id: menu
                item: panel.menuItem
                onChosen: panel.closeMenu()
            }
        }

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
                x: panel.boxX(panel.shapeStart, panel.gap, panel.shapeLength, panel.thickness)
                y: panel.boxY(panel.shapeStart, panel.gap, panel.shapeLength, panel.thickness)
                width: panel.vertical ? panel.thickness : panel.shapeLength
                height: panel.vertical ? panel.shapeLength : panel.thickness
                // A full edge dock is a straight band.
                radius: panel.fullWidth ? 0 : Math.min(panel.thickness / 2, Appearance.rounding.large * 1.2)
                color: Colors.alpha(Colors.background, panel.tokens.opacity)
                border.width: 1
                border.color: Colors.alpha(Colors.border, 0.6)
            }

            Repeater {
                // Keyed by value, so a rebuilt list keeps its delegates.
                // The resting slots: a drag only moves the delegates, so
                // the dragged one lives until the button is released.
                model: ScriptModel {
                    values: panel.baseSlots
                }

                Item {
                    id: slot

                    required property string modelData
                    readonly property int index: panel.slots.indexOf(modelData)
                    readonly property bool separator: modelData === "@separator"
                    readonly property bool dragged: panel.dragKey === modelData
                    readonly property real along: dragged ? panel.dragAlong - alongSize / 2 : (panel.places[index] ?? 0)
                    readonly property real alongSize: panel.widths[index] ?? 0
                    // Separators stay put; icons grow away from the edge.
                    readonly property real deep: separator ? panel.iconSize : alongSize
                    readonly property real depth: panel.gap + panel.tokens.padding

                    x: panel.boxX(along, depth, alongSize, deep)
                    y: panel.boxY(along, depth, alongSize, deep)
                    width: panel.vertical ? deep : alongSize
                    height: panel.vertical ? alongSize : deep
                    // A drop into the pins may leave no separator.
                    visible: index >= 0
                    // The dragged icon and the hovered icon's label draw over
                    // the neighbors.
                    z: dragged ? 2 : (icon.item?.hovered ? 1 : 0)

                    Behavior on x {
                        enabled: panel.dragging && !slot.dragged
                        NumberAnimation {
                            duration: Appearance.anim.fast
                        }
                    }
                    Behavior on y {
                        enabled: panel.dragging && !slot.dragged
                        NumberAnimation {
                            duration: Appearance.anim.fast
                        }
                    }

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
                            onActivated: {
                                panel.closeMenu();
                                item ? DockApps.activate(item) : ShellState.launcherRequested(panel.modelData);
                            }
                            onLaunched: {
                                panel.closeMenu();
                                item ? DockApps.launchNew(item) : ShellState.launcherRequested(panel.modelData);
                            }
                            onMenuRequested: if (item)
                                panel.openMenu(slot.modelData)
                            onDragStarted: {
                                panel.closeMenu();
                                panel.dragKey = slot.modelData;
                            }
                            onDragMoved: at => panel.moveDrag(at)
                            onDragEnded: at => panel.endDrag(at)
                        }
                    }
                }
            }
        }
    }
}
