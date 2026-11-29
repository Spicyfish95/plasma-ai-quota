import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami

Controls.ScrollView {
    id: page

    property alias cfg_apiRevision: providers.cfg_apiRevision
    property alias cfg_apiRefreshRules: providers.cfg_apiRefreshRules
    property alias cfg_apiDisplayRules: providers.cfg_apiDisplayRules
    readonly property real inset: Kirigami.Units.gridUnit
    contentWidth: availableWidth
    contentHeight: providers.implicitHeight + 2 * inset

    Providers {
        id: providers
        x: page.inset
        y: page.inset
        width: Math.max(0, page.availableWidth - page.inset * 2)
    }
}
