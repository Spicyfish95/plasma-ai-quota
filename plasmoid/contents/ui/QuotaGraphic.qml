import QtQuick
import org.kde.kirigami as Kirigami

Canvas {
    id: graph

    required property int style
    required property real percent
    property var samples: []
    property bool used: false
    property real phase: 0
    property color accent: Kirigami.Theme.highlightColor
    readonly property color foreground: Kirigami.Theme.textColor

    onStyleChanged: requestPaint()
    onPercentChanged: requestPaint()
    onSamplesChanged: requestPaint()
    onUsedChanged: requestPaint()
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
        if (style === 3) {
            drawChart(context);
            return;
        }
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

    function drawChart(context) {
        const padding = 5;
        const chartWidth = Math.max(0, width - 2 * padding);
        const chartHeight = Math.max(0, height - 2 * padding);
        context.strokeStyle = Qt.alpha(foreground, 0.18);
        context.lineWidth = 1;
        context.beginPath();
        for (let i = 0; i <= 2; i++) {
            const y = padding + chartHeight * i / 2;
            context.moveTo(padding, y);
            context.lineTo(padding + chartWidth, y);
        }
        context.stroke();
        const points = samples.length ? samples : [{time: 0, percent: used ? 100 - percent : percent}];
        const first = points[0].time;
        const duration = Math.max(1, points[points.length - 1].time - first);
        context.strokeStyle = accent;
        context.fillStyle = accent;
        context.lineWidth = 2;
        context.beginPath();
        let x, y;
        for (let i = 0; i < points.length; i++) {
            const sample = points[i];
            const value = i === points.length - 1 ? percent : (used ? 100 - sample.percent : sample.percent);
            x = padding + chartWidth * (points.length === 1 ? 1 : (sample.time - first) / duration);
            y = padding + chartHeight * (1 - value / 100);
            if (i === 0)
                context.moveTo(x, y);
            else
                context.lineTo(x, y);
        }
        context.stroke();
        context.beginPath();
        context.arc(x, y, 3, 0, 2 * Math.PI);
        context.fill();
    }
}
