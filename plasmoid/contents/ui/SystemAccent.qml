import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

SystemPalette {
    id: palette

    readonly property color progressAccent: kdeHighlight || highlight
    property string kdeHighlight: ""
    readonly property string command: "/usr/bin/kreadconfig6 --file kdeglobals --group Colors:Selection --key BackgroundNormal"

    colorGroup: SystemPalette.Active
    Component.onCompleted: reader.connectSource(command)
    onHighlightChanged: reader.connectSource(command)

    property Plasma5Support.DataSource reader: Plasma5Support.DataSource {
        engine: "executable"
        onNewData: (source, data) => {
            if (data["exit code"] === undefined)
                return;
            disconnectSource(source);
            const channels = String(data.stdout).trim().split(",");
            palette.kdeHighlight = channels.length === 3 && channels.every(value => /^\d{1,3}$/.test(value) && Number(value) <= 255)
                ? "#" + channels.map(value => Number(value).toString(16).padStart(2, "0")).join("") : "";
        }
    }
}
