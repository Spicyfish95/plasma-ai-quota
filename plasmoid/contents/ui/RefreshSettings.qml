pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

RowLayout {
    id: control

    required property string label
    property int minutes: 5
    signal changed(int minutes)

    Controls.CheckBox {
        text: control.label
        checked: control.minutes > 0
        onToggled: control.changed(checked ? Math.abs(control.minutes) : -Math.abs(control.minutes))
    }
    Controls.SpinBox {
        enabled: control.minutes > 0
        from: 1
        to: 60
        value: Math.abs(control.minutes)
        editable: true
        Accessible.name: control.label + (Qt.locale().name.startsWith("zh") ? "间隔（分钟）" : " interval (minutes)")
        onValueModified: control.changed(value)
    }
    Controls.Label {
        text: Qt.locale().name.startsWith("zh") ? "分钟" : "min"
    }
}
