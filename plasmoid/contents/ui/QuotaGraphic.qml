import QtQuick
import org.kde.kirigami as Kirigami

Canvas {
    id: graph

    required property int style
    required property real percent
    property real phase: 0
    property color accent: Kirigami.Theme.highlightColor
    readonly property color foreground: Kirigami.Theme.textColor

    onStyleChanged: requestPaint()
    onPercentChanged: requestPaint()
    onPhaseChanged: requestPaint()
    onAccentChanged: requestPaint()
    onForegroundChanged: requestPaint()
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
        context.strokeStyle = Qt.alpha(foreground, 0.18);
        context.beginPath();
        context.arc(centerX, centerY, radius, 0, 2 * Math.PI);
        context.stroke();
        if (percent <= 0)
            return;
        if (style === 1) {
            context.strokeStyle = accent;
            context.beginPath();
            const sweep = 2 * Math.PI * percent / 100;
            context.arc(centerX, centerY, radius, start - sweep, start);
            context.stroke();
            return;
        }
        context.save();
        context.beginPath();
        context.arc(centerX, centerY, radius - 2, 0, 2 * Math.PI);
        context.clip();
        const level = centerY + radius - 2 * radius * percent / 100;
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
