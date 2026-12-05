import QtQuick
import qs.config
import "../../services/SwitcherLogic.js" as Logic

// Horizontal carousel: the selected item stays centered at full size, the
// others shrink. The owner holds `selected`; clicks and the wheel only ask
// for a change. Delegates are CarouselSlot.
ListView {
    id: root

    property int selected: 0
    // Opening jumps to the selection instead of scrolling to it.
    property bool instant: false

    signal moveRequested(int delta)
    signal focusRequested(int index)
    signal activated

    orientation: ListView.Horizontal
    interactive: false
    spacing: Appearance.spacing.sm
    clip: true
    highlightRangeMode: ListView.StrictlyEnforceRange
    preferredHighlightBegin: (width - Appearance.switcher.itemWidth) / 2
    preferredHighlightEnd: preferredHighlightBegin + Appearance.switcher.itemWidth
    highlightMoveDuration: instant ? 0 : Appearance.anim.normal
    cacheBuffer: Appearance.switcher.itemWidth * 2

    // The view moves currentIndex on its own when the model changes, so the
    // selection is assigned (not bound) after every change.
    function sync() {
        if (count > 0)
            currentIndex = Math.max(0, Math.min(count - 1, selected));
    }
    onSelectedChanged: sync()
    onCountChanged: Qt.callLater(sync)
    onModelChanged: Qt.callLater(sync)

    property int _wheel: 0

    MouseArea {
        parent: root
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: event => {
            const raw = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
            const r = Logic.wheelSteps(root._wheel, raw * (event.inverted ? -1 : 1));
            root._wheel = r.rest;
            if (r.steps !== 0)
                root.moveRequested(r.steps);
        }
    }
}
