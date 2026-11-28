pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

QtObject {
    id: request

    required property int timeout
    readonly property bool active: source !== ""
    property string source: ""
    signal completed(var result)

    function start(command) {
        source = command;
        engine.connectSource(command);
    }

    function cancel() {
        if (!active)
            return;
        const command = source;
        source = "";
        engine.disconnectSource(command);
    }

    property Timer watchdog: Timer {
        interval: request.timeout
        running: request.active
        onTriggered: {
            request.cancel();
            request.completed(null);
        }
    }

    property Plasma5Support.DataSource engine: Plasma5Support.DataSource {
        engine: "executable"
        onNewData: (source, data) => {
            if (source !== request.source || data["exit code"] === undefined)
                return;
            request.cancel();
            let result = null;
            try {
                if (Number(data["exit code"]) === 0)
                    result = JSON.parse(data.stdout);
            } catch (error) {}
            request.completed(result);
        }
    }
}
