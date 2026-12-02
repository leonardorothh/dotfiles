import QtQuick
import qs.services

// Small line chart without axes for a recent history (CPU, network).
// `values2` draws a second series on the same scale. `max` 0 = scale to the
// largest value shown (never below `minMax`, so an idle link stays flat).
Canvas {
    id: root

    property var values: []
    property var values2: []
    property real max: 0
    property real minMax: 1
    property int capacity: 60
    property color color: Colors.primary
    property color color2: Colors.secondary

    implicitWidth: 80
    implicitHeight: 20

    readonly property real _top: max > 0 ? max : Math.max(minMax, ...(values ?? []), ...(values2 ?? []))

    onValuesChanged: requestPaint()
    onValues2Changed: requestPaint()
    onColorChanged: requestPaint()
    onColor2Changed: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function _series(ctx, list, c) {
        if (!list || list.length < 2)
            return;
        const step = width / (capacity - 1);
        const x0 = width - (list.length - 1) * step;
        const y = v => height - 1 - Math.min(1, v / _top) * (height - 2);
        ctx.beginPath();
        ctx.moveTo(x0, y(list[0]));
        for (let i = 1; i < list.length; i++)
            ctx.lineTo(x0 + i * step, y(list[i]));
        ctx.strokeStyle = c;
        ctx.lineWidth = 1.5;
        ctx.lineJoin = "round";
        ctx.stroke();
        // Soft fill under the line.
        ctx.lineTo(width, height);
        ctx.lineTo(x0, height);
        ctx.closePath();
        ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.15);
        ctx.fill();
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        _series(ctx, values2, color2);
        _series(ctx, values, color);
    }
}
