import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.ScrollView {
    id: page

    readonly property bool chinese: Qt.locale().name.startsWith("zh")
    property alias cfg_refreshMinutes: interval.value
    property alias cfg_showCodex: codex.checked
    property alias cfg_showAntigravity: antigravity.checked
    property alias cfg_quotaStyle: style.currentIndex
    property alias cfg_quotaMode: mode.currentIndex
    property alias cfg_balanceCurrency: currency.currentIndex
    property alias cfg_cardLayout: arrangement.currentIndex
    readonly property real inset: Kirigami.Units.gridUnit

    function tr(english, translated) { return chinese ? translated : english; }

    contentWidth: availableWidth
    contentHeight: options.implicitHeight

    ColumnLayout {
        id: options
        width: Math.max(0, page.availableWidth - page.inset * 2)
        x: page.inset
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            Layout.topMargin: page.inset
            level: 2
            text: page.tr("Quota display", "额度显示")
        }
        GridLayout {
            columns: 2
            columnSpacing: page.inset
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 25
            Controls.Label { text: page.tr("Progress style", "进度样式") }
            Controls.ComboBox {
                id: style
                Layout.fillWidth: true
                model: page.chinese ? ["普通进度条", "圆形进度", "圆形水位进度", "趋势图"]
                    : ["Progress bar", "Circular", "Water level", "Trend chart"]
            }
            Controls.Label { text: page.tr("Measure", "显示方式") }
            Controls.ComboBox {
                id: mode
                Layout.fillWidth: true
                model: page.chinese ? ["剩余额度", "已用量"] : ["Remaining quota", "Used quota"]
            }
            Controls.Label { text: page.tr("Balance symbol", "余额符号") }
            Controls.ComboBox {
                id: currency
                Layout.fillWidth: true
                model: page.chinese ? ["人民币 ¥", "美元 $"] : ["Yuan ¥", "US dollar $"]
            }
            Controls.Label { text: page.tr("Card layout", "卡片布局") }
            Controls.ComboBox {
                id: arrangement
                Layout.fillWidth: true
                model: page.chinese ? ["纵向排列", "横向排列"] : ["Vertical", "Horizontal"]
            }
        }
        Controls.Label {
            Layout.fillWidth: true
            text: page.tr("The symbol changes the display only. Amounts are not converted.", "切换符号只改变显示，不会换算金额。")
            wrapMode: Text.Wrap
            opacity: 0.75
        }

        Kirigami.Separator {
            Layout.fillWidth: true
            Layout.topMargin: page.inset
            Layout.bottomMargin: Kirigami.Units.smallSpacing
        }
        Kirigami.Heading {
            level: 2
            text: page.tr("Refresh", "刷新设置")
        }
        RowLayout {
            Controls.Label { text: page.tr("Interval (minutes)", "刷新间隔（分钟）") }
            Controls.SpinBox {
                id: interval
                from: 1
                to: 60
                editable: true
            }
        }
        Controls.CheckBox {
            id: codex
            text: page.tr("Check Codex subscription quotas", "查询 Codex 订阅额度")
        }
        Controls.CheckBox {
            id: antigravity
            text: page.tr("Check Antigravity quotas", "查询 Antigravity 配额")
        }
        Item { Layout.preferredHeight: page.inset }
    }
}
