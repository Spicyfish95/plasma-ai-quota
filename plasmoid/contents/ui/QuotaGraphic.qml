import QtQuick
import org.kde.kirigami as Kirigami

Canvas {
    id: graph

    required property int style
    required property real percent
    property real phase: 0
    property color accent: Kirigami.Theme.highlightColor
    property color foreground: Kirigami.Theme.textColor
    property color waterBorder: Kirigami.Theme.highlightColor
    property bool clockwise: true
    property real threshold: -1
    property color markerColor: Kirigami.Theme.negativeTextColor

    onStyleChanged: requestPaint()
    onPercentChanged: requestPaint()
    onPhaseChanged: requestPaint()
    onAccentChanged: requestPaint()
    onForegroundChanged: requestPaint()
    onWaterBorderChanged: requestPaint()
    onClockwiseChanged: requestPaint()
    onThresholdChanged: requestPaint()
    onMarkerColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()

    NumberAnimation on phase {
        from: 0
        to: 2 * Math.PI
        duration: 2500
        loops: Animation.Infinite
        running: graph.visible && graph.style === 2 && graph.percent > 0 && graph.percent < 100
    }

    onPaint: {
        const context = getContext("2d");
        context.clearRect(0, 0, width, height);
        const centerX = width / 2;
        const centerY = height / 2;
        const radius = Math.min(width, height) / 2 - 3;
        if (radius < 4)
            return;
        const start = -Math.PI / 2;
        context.lineWidth = 3;
        context.lineCap = "round";
        if (style === 2 && percent > 0)
            drawWater(context, centerX, centerY, radius);
        context.strokeStyle = style === 2 ? waterBorder : Qt.alpha(foreground, 0.18);
        context.beginPath();
        context.arc(centerX, centerY, radius, 0, 2 * Math.PI);
        context.stroke();
        if (style === 1 && percent > 0) {
            const sweep = 2 * Math.PI * percent / 100;
            context.strokeStyle = accent;
            context.beginPath();
            context.arc(centerX, centerY, radius, start, start + (clockwise ? -sweep : sweep), clockwise);
            context.stroke();
        }
        if (threshold >= 0)
            drawThreshold(context, centerX, centerY, radius, start);
    }

    function drawThreshold(context, centerX, centerY, radius, start) {
        context.lineCap = "butt";
        context.beginPath();
        if (style === 1) {
            const angle = start + (clockwise ? -1 : 1) * 2 * Math.PI * threshold / 100;
            context.moveTo(centerX + (radius - 3) * Math.cos(angle), centerY + (radius - 3) * Math.sin(angle));
            context.lineTo(centerX + (radius + 2) * Math.cos(angle), centerY + (radius + 2) * Math.sin(angle));
        } else {
            const limit = radius - 1;
            const offset = Math.max(-limit, Math.min(limit, waterOffset(radius, threshold)));
            const halfWidth = Math.sqrt(radius * radius - offset * offset);
            context.moveTo(centerX - halfWidth, centerY + offset);
            context.lineTo(centerX + halfWidth, centerY + offset);
        }
        if (style === 1) {
            context.strokeStyle = "white";
            context.lineWidth = 4;
            context.stroke();
        }
        context.strokeStyle = markerColor;
        context.lineWidth = 2;
        context.stroke();
    }

    function waterOffset(radius, value) {
        return radius * (1 - 2 * value / 100);
    }

    function drawWater(context, centerX, centerY, radius) {
        context.save();
        context.beginPath();
        context.arc(centerX, centerY, radius, 0, 2 * Math.PI);
        context.clip();
        const level = centerY + waterOffset(radius, percent);
        const amplitude = Math.min(4, radius * percent / 100, radius * (1 - percent / 100));
        context.fillStyle = Qt.alpha(accent, 0.48);
        context.beginPath();
        for (let x = 0; x <= width; x += 1) {
            const y = level + amplitude * Math.sin(phase + (x - centerX) / radius * 3);
            if (x === 0)
                context.moveTo(x, y);
            else
                context.lineTo(x, y);
        }
        context.lineTo(width, height);
        context.lineTo(0, height);
        context.closePath();
        context.fill();
        context.restore();
    }
}
