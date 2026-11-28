import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

PlasmaComponents.ToolTip {
    id: toolTip

    Kirigami.Theme.colorSet: Kirigami.Theme.Tooltip
    Kirigami.Theme.inherit: false
    readonly property color foreground: Kirigami.Theme.textColor
    readonly property color surface: Kirigami.Theme.backgroundColor

    padding: Kirigami.Units.smallSpacing * 2
    topPadding: padding
    bottomPadding: padding
    leftPadding: padding
    rightPadding: padding

    contentItem: Text {
        text: toolTip.text
        textFormat: Text.PlainText
        color: toolTip.foreground
        font: toolTip.font
        wrapMode: Text.Wrap
        onLineLaidOut: line => {
            const maxWidth = Kirigami.Units.gridUnit * 14
            if (line.width > maxWidth)
                line.width = maxWidth
        }
    }

    background: Rectangle {
        color: toolTip.surface
        radius: Kirigami.Units.cornerRadius
    }
}
