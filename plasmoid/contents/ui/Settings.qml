import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "ProgressColor.js" as ProgressColor

Controls.ScrollView {
    id: page

    readonly property bool chinese: Qt.locale().name.startsWith("zh")
    property alias cfg_refreshMinutes: interval.value
    property alias cfg_showCodex: codex.checked
    property alias cfg_showAntigravity: antigravity.checked
    property int cfg_quotaStyle: 0
    property alias cfg_barDirection: barDirection.currentIndex
    property alias cfg_ringDirection: ringDirection.currentIndex
    property string cfg_panelBackgroundColor: "#ffffff"
    property alias cfg_panelBackgroundEffect: backgroundEffect.currentIndex
    property alias cfg_panelBackgroundOpacity: backgroundOpacity.value
    property alias cfg_providerDisplay: providerDisplay.currentIndex
    property alias cfg_quotaMode: mode.currentIndex
    property alias cfg_lowQuotaThreshold: threshold.value
    property alias cfg_balanceCurrency: currency.currentIndex
    property alias cfg_cardLayout: arrangement.currentIndex
    property string cfg_customProgressColor: ""
    readonly property string effectiveColor: ProgressColor.normalize(cfg_customProgressColor)
    SystemAccent { id: systemColors }
    readonly property real inset: Kirigami.Units.gridUnit

    function tr(english, translated) { return chinese ? translated : english; }

    function saveConfig() {
        cfg_customProgressColor = effectiveColor;
        cfg_panelBackgroundColor = ProgressColor.normalize(cfg_panelBackgroundColor) || "#ffffff";
        cfg_quotaStyle = style.currentIndex;
    }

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
            Controls.Label { text: page.tr("Display style", "显示样式") }
            Controls.ComboBox {
                id: providerDisplay
                Layout.fillWidth: true
                model: page.chinese ? ["全局", "标签"] : ["All providers", "Provider tabs"]
            }
            Controls.Label { text: page.tr("Progress style", "进度样式") }
            Controls.ComboBox {
                id: style
                Layout.fillWidth: true
                model: page.chinese ? ["普通进度条", "圆形进度", "圆形水位进度"]
                    : ["Progress bar", "Circular", "Water level"]
                currentIndex: page.cfg_quotaStyle === 1 || page.cfg_quotaStyle === 2 ? page.cfg_quotaStyle : 0
                onActivated: index => page.cfg_quotaStyle = index
            }
            Controls.Label { text: page.tr("Bar depletion direction", "条形减少方向") }
            Controls.ComboBox {
                id: barDirection
                Layout.fillWidth: true
                model: page.chinese ? ["从左向右", "从右向左"] : ["Left to right", "Right to left"]
            }
            Controls.Label { text: page.tr("Ring depletion direction", "圆环减少方向") }
            Controls.ComboBox {
                id: ringDirection
                Layout.fillWidth: true
                model: page.chinese ? ["顺时针", "逆时针"] : ["Clockwise", "Counterclockwise"]
            }
            Controls.Label { text: page.tr("Progress color", "进度颜色") }
            RowLayout {
                Layout.fillWidth: true

                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: width
                    radius: width / 4
                    color: page.effectiveColor || systemColors.progressAccent
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
                }
                Controls.TextField {
                    Layout.fillWidth: true
                    text: page.cfg_customProgressColor
                    placeholderText: page.tr("Theme color", "主题色")
                    Accessible.name: page.tr("Progress color in hex", "进度颜色十六进制值")
                    validator: RegularExpressionValidator { regularExpression: /^(#[0-9a-fA-F]{6})?$/ }
                    onTextEdited: if (acceptableInput) page.cfg_customProgressColor = text
                    onEditingFinished: text = Qt.binding(() => page.cfg_customProgressColor)
                }
                Controls.Button {
                    text: page.tr("Choose…", "选色…")
                    onClicked: {
                        picker.selectedColor = page.effectiveColor || systemColors.progressAccent;
                        picker.open();
                    }
                }
                Controls.Button {
                    visible: !!page.cfg_customProgressColor
                    text: page.tr("Use theme", "恢复主题色")
                    onClicked: page.cfg_customProgressColor = ""
                }
            }
            Controls.Label { text: page.tr("Measure", "额度计算") }
            Controls.ComboBox {
                id: mode
                Layout.fillWidth: true
                model: page.chinese ? ["剩余额度", "已用量"] : ["Remaining quota", "Used quota"]
            }
            Controls.Label { text: page.tr("Low remaining quota", "低额度阈值") }
            RowLayout {
                Layout.fillWidth: true
                Controls.SpinBox {
                    id: threshold
                    from: 0
                    to: 100
                    editable: true
                    Accessible.name: page.tr("Low remaining quota threshold (%)", "低额度阈值（%）")
                }
                Controls.Label { text: page.tr("% (0 disables)", "%（0 关闭）") }
            }
            Controls.Label { text: page.tr("Balance symbol", "余额符号") }
            Controls.ComboBox {
                id: currency
                Layout.fillWidth: true
                model: page.chinese ? ["人民币 ¥", "美元 $"] : ["Yuan ¥", "US dollar $"]
            }
            Controls.Label {
                text: page.tr("Card layout", "卡片布局")
                enabled: providerDisplay.currentIndex === 0
            }
            Controls.ComboBox {
                id: arrangement
                Layout.fillWidth: true
                enabled: providerDisplay.currentIndex === 0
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
            text: page.tr("Panel background", "面板背景")
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 25
            columns: 2
            columnSpacing: page.inset

            Controls.Label { text: page.tr("Color", "背景颜色") }
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: width
                    radius: width / 4
                    color: page.cfg_panelBackgroundColor
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
                }
                Controls.TextField {
                    Layout.fillWidth: true
                    text: page.cfg_panelBackgroundColor
                    placeholderText: "#ffffff"
                    Accessible.name: page.tr("Panel background color in hex", "面板背景颜色十六进制值")
                    validator: RegularExpressionValidator { regularExpression: /^#[0-9a-fA-F]{6}$/ }
                    onTextEdited: if (acceptableInput) page.cfg_panelBackgroundColor = text
                    onEditingFinished: text = Qt.binding(() => page.cfg_panelBackgroundColor)
                }
                Controls.Button {
                    text: page.tr("Choose…", "选色…")
                    onClicked: {
                        backgroundPicker.selectedColor = page.cfg_panelBackgroundColor;
                        backgroundPicker.open();
                    }
                }
            }
            Controls.Label { text: page.tr("Effect", "背景效果") }
            Controls.ComboBox {
                id: backgroundEffect
                Layout.fillWidth: true
                model: page.chinese ? ["纯色", "半透明", "毛玻璃"] : ["Solid", "Translucent", "Frosted glass"]
            }
            Controls.Label { text: page.tr("Opacity", "不透明度") }
            RowLayout {
                enabled: backgroundEffect.currentIndex !== 0
                Controls.SpinBox {
                    id: backgroundOpacity
                    from: 0
                    to: 100
                    editable: true
                    Accessible.name: page.tr("Background opacity (%)", "背景不透明度（%）")
                }
                Controls.Label { text: "%" }
            }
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

    ColorDialog {
        id: picker
        title: page.tr("Progress color", "进度颜色")
        options: ColorDialog.DontUseNativeDialog
        onAccepted: page.cfg_customProgressColor = ProgressColor.normalize(selectedColor)
    }

    ColorDialog {
        id: backgroundPicker
        title: page.tr("Panel background color", "面板背景颜色")
        options: ColorDialog.DontUseNativeDialog
        onAccepted: page.cfg_panelBackgroundColor = ProgressColor.normalize(selectedColor)
    }
}
