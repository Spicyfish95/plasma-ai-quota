import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

SystemPalette {
    id: palette

    readonly property color progressAccent: kdeHighlight || highlight
    readonly property color warningAccent: kdeNegative || Kirigami.Theme.negativeTextColor
    property string kdeHighlight: ""
    property string kdeNegative: ""
    readonly property string highlightCommand: "/usr/bin/kreadconfig6 --file kdeglobals --group Colors:Selection --key BackgroundNormal"
    readonly property string warningCommand: "/usr/bin/kreadconfig6 --file kdeglobals --group Colors:Window --key ForegroundNegative"

    colorGroup: SystemPalette.Active
    Component.onCompleted: readColors()
    onHighlightChanged: readColors()
    Kirigami.Theme.onColorsChanged: readColors()

    function readColors() {
        reader.connectSource(highlightCommand);
        reader.connectSource(warningCommand);
    }

    property Plasma5Support.DataSource reader: Plasma5Support.DataSource {
        engine: "executable"
        onNewData: (source, data) => {
            if (data["exit code"] === undefined)
                return;
            disconnectSource(source);
            const channels = String(data.stdout).trim().split(",");
            const color = channels.length === 3 && channels.every(value => /^\d{1,3}$/.test(value) && Number(value) <= 255)
                ? "#" + channels.map(value => Number(value).toString(16).padStart(2, "0")).join("") : "";
            if (source === palette.highlightCommand)
                palette.kdeHighlight = color;
            else if (source === palette.warningCommand)
                palette.kdeNegative = color;
        }
    }
}
