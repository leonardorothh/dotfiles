import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/DisplayLogic.js" as L

// Settings > Displays: the enabled screens drawn to scale. Drag one to move
// it; on release it snaps against its nearest neighbour (DisplayLogic.snap)
// and the new layout applies at once. Click selects a screen for the card
// below. Mirrored screens are drawn as a badge on their source.
Item {
    id: root

    // Selected identity (two-way with the page).
    property string selected: ""
    signal picked(string identity)

    implicitHeight: Appearance.s(200)

    readonly property real pad: Appearance.spacing.lg
    // [{ id, port, x, y, w, h, mirrors: [label] }] in logical px.
    readonly property var rects: {
        const p = Displays.profile;
        if (!p)
            return [];
        const list = [];
        for (const o of Displays.outputs) {
            const id = Displays.ids[o.name];
            const e = p.outputs[id];
            if (!e || !e.enabled || e.mirror !== "")
                continue;
            const size = L.logicalSize(o);
            list.push({
                id: id,
                port: o.name,
                x: o.x,
                y: o.y,
                w: size.w,
                h: size.h,
                mirrors: Object.keys(p.outputs).filter(k => p.outputs[k].enabled && p.outputs[k].mirror === id).map(k => Displays.label(k))
            });
        }
        return list;
    }
    readonly property real minX: rects.length ? Math.min(...rects.map(r => r.x)) : 0
    readonly property real minY: rects.length ? Math.min(...rects.map(r => r.y)) : 0
    readonly property real spanW: rects.length ? Math.max(...rects.map(r => r.x + r.w)) - minX : 1
    readonly property real spanH: rects.length ? Math.max(...rects.map(r => r.y + r.h)) - minY : 1
    readonly property real k: Math.min((width - pad * 2) / spanW, (height - pad * 2) / spanH)
    readonly property real offX: (width - spanW * k) / 2
    readonly property real offY: (height - spanH * k) / 2

    function _drop(index, item) {
        const moved = rects.map(r => ({
                    x: r.x,
                    y: r.y,
                    w: r.w,
                    h: r.h
                }));
        moved[index].x = Math.round((item.x - offX) / k + minX);
        moved[index].y = Math.round((item.y - offY) / k + minY);
        const placed = L.snap(moved, index);
        const positions = {};
        rects.forEach((r, i) => positions[r.id] = placed[i]);
        Displays.setPositions(positions);
    }

    Repeater {
        model: root.rects

        Rectangle {
            id: box
            required property var modelData
            required property int index
            readonly property bool chosen: modelData.id === root.selected

            x: root.offX + (modelData.x - root.minX) * root.k
            y: root.offY + (modelData.y - root.minY) * root.k
            width: modelData.w * root.k
            height: modelData.h * root.k
            radius: Appearance.rounding.small
            color: chosen ? Colors.alpha(Colors.primary, 0.22) : Colors.surfaceContainer
            border.width: chosen ? 2 : 1
            border.color: chosen ? Colors.primary : Colors.border
            z: drag.drag.active ? 3 : (chosen ? 2 : 1)

            Column {
                anchors.centerIn: parent
                width: parent.width - Appearance.spacing.sm * 2
                spacing: 2

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: Displays.label(box.modelData.id)
                    font.weight: Appearance.font.weight.semibold
                }
                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: box.modelData.port + (box.modelData.id === Displays.primary ? " · " + I18n.tr("Primary") : "")
                    color: Colors.foregroundMuted
                    font.pixelSize: Appearance.font.size.small
                }
                StyledText {
                    width: parent.width
                    visible: box.modelData.mirrors.length > 0
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: I18n.tr("Mirrored on %1").arg(box.modelData.mirrors.join(", "))
                    color: Colors.primary
                    font.pixelSize: Appearance.font.size.small
                }
            }

            KeyTarget {
                id: boxKeys
                onActivated: root.picked(box.modelData.id)
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                cursorShape: root.rects.length > 1 ? Qt.SizeAllCursor : Qt.PointingHandCursor
                drag.target: root.rects.length > 1 ? box : null
                drag.threshold: 4
                onPressed: {
                    boxKeys.byMouse();
                    root.picked(box.modelData.id);
                }
                onReleased: {
                    if (drag.drag.active || box.x !== root.offX + (box.modelData.x - root.minX) * root.k)
                        root._drop(box.index, box);
                }
            }
        }
    }
}
