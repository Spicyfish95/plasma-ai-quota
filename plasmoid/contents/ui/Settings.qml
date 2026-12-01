pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "ProgressColor.js" as ProgressColor

Controls.ScrollView {
    id: page

    property string title: ""
    signal configurationChanged()

    readonly property bool chinese: Qt.locale().name.startsWith("zh")
    property int cfg_codexRefreshMinutes: 5
    property int cfg_antigravityRefreshMinutes: 5
    property alias cfg_codexSessionSeconds: codexSessionInterval.value
    property alias cfg_codexShowHud: codexShowHud.checked
    property alias cfg_antigravitySessionSeconds: antigravitySessionInterval.value
    property alias cfg_antigravityLiveTranslate: antigravityLiveTranslate.checked
    property string cfg_antigravityLanguage: "zh"
    property alias cfg_antigravityShowHud: antigravityShowHud.checked
    property alias cfg_showSessionBar: showSessionBar.checked
    property int cfg_quotaStyle: 0
    property alias cfg_resetDisplay: resetDisplay.currentIndex
    property alias cfg_barThickness: barThickness.value
    property alias cfg_ringThickness: ringThickness.value
    property alias cfg_dialDiameter: dialDiameter.value
    property alias cfg_barDirection: barDirection.currentIndex
    property alias cfg_ringDirection: ringDirection.currentIndex
    property alias cfg_panelBackgroundColor: panelBackground.tint
    property alias cfg_panelBackgroundEffect: panelBackground.effect
    property alias cfg_panelBackgroundOpacity: panelBackground.alphaPercent
    property alias cfg_cardBackgroundColor: cardBackground.tint
    property alias cfg_cardBackgroundEffect: cardBackground.effect
    property alias cfg_cardBackgroundOpacity: cardBackground.alphaPercent
    property alias cfg_providerDisplay: providerDisplay.currentIndex
    property alias cfg_quotaMode: mode.currentIndex
    property alias cfg_lowQuotaThreshold: threshold.value
    property alias cfg_balanceCurrency: currency.currentIndex
    property alias cfg_cardLayout: arrangement.currentIndex
    property string cfg_customProgressColor: ""
    property string cfg_customWarningColor: ""
    readonly property string effectiveColor: ProgressColor.normalize(cfg_customProgressColor)
    readonly property color warningColor: ProgressColor.normalize(cfg_customWarningColor) || systemColors.warningAccent
    SystemAccent { id: systemColors }
    readonly property real inset: Kirigami.Units.gridUnit

    function tr(english, translated) { return chinese ? translated : english; }

    function setWarningColor(value) {
        const normalized = ProgressColor.normalize(value);
        if (cfg_customWarningColor === normalized)
            return;
        cfg_customWarningColor = normalized;
        configurationChanged();
    }

    function saveConfig() {
        cfg_customProgressColor = effectiveColor;
        cfg_customWarningColor = ProgressColor.normalize(cfg_customWarningColor);
        cfg_panelBackgroundColor = ProgressColor.normalize(cfg_panelBackgroundColor) || "#ffffff";
        cfg_cardBackgroundColor = ProgressColor.normalize(cfg_cardBackgroundColor) || "#ffffff";
        cfg_quotaStyle = style.currentIndex;
        cfg_antigravityLanguage = antigravityLang.currentIndex === 1 ? "en" : "zh";
    }

    contentWidth: availableWidth
    contentHeight: options.implicitHeight

    ColumnLayout {
        id: options
        width: Math.max(0, page.availableWidth - page.inset * 2)
        x: page.inset
        spacing: Kirigami.Units.smallSpacing

        SectionHeading {
            text: page.tr("Account refresh", "账户刷新")
        }
        RefreshSettings {
            label: page.tr("Automatically refresh Codex", "自动刷新 Codex")
            minutes: page.cfg_codexRefreshMinutes
            onChanged: minutes => page.cfg_codexRefreshMinutes = minutes
        }
        SessionInterval {
            id: codexSessionInterval
            label: page.tr("Codex session interval (seconds)", "Codex 会话统计间隔（秒）")
            enabled: page.cfg_codexRefreshMinutes > 0
        }
        Controls.CheckBox {
            id: codexShowHud
            text: page.tr("Show session info in Codex toolbar", "在 Codex 工具栏显示会话信息")
        }
        RefreshSettings {
            Layout.topMargin: Kirigami.Units.smallSpacing
            label: page.tr("Automatically refresh Antigravity", "自动刷新 Antigravity")
            minutes: page.cfg_antigravityRefreshMinutes
            onChanged: minutes => page.cfg_antigravityRefreshMinutes = minutes
        }
        SessionInterval {
            id: antigravitySessionInterval
            label: page.tr("Antigravity session interval (seconds)", "Antigravity 会话统计间隔（秒）")
            enabled: page.cfg_antigravityRefreshMinutes > 0
        }
        Controls.CheckBox {
            id: antigravityLiveTranslate
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: page.tr("Enable live EN/ZH switching when launching Antigravity", "从小部件启动 Antigravity 时启用实时中英切换")
        }
        Controls.CheckBox {
            id: antigravityShowHud
            enabled: antigravityLiveTranslate.checked
            text: page.tr("Show session info in Antigravity toolbar", "在 Antigravity 工具栏显示会话信息")
        }
        OptionGrid {
            enabled: antigravityLiveTranslate.checked
            Controls.Label { text: page.tr("Default Antigravity language", "Antigravity 默认语言") }
            Controls.ComboBox {
                id: antigravityLang
                Layout.fillWidth: true
                model: ["中文", "English"]
                currentIndex: page.cfg_antigravityLanguage === "en" ? 1 : 0
                onActivated: index => page.cfg_antigravityLanguage = index === 1 ? "en" : "zh"
            }
        }

        SectionHeading {
            text: page.tr("Quota display", "额度显示")
        }
        OptionGrid {
            Controls.Label { text: page.tr("Display style", "显示样式") }
            Controls.ComboBox {
                id: providerDisplay
                Layout.fillWidth: true
                model: page.chinese ? ["全局", "标签"] : ["All providers", "Provider tabs"]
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
            Controls.Label { text: page.tr("Measure", "额度计算") }
            Controls.ComboBox {
                id: mode
                Layout.fillWidth: true
                model: page.chinese ? ["剩余额度", "已用量"] : ["Remaining quota", "Used quota"]
            }
            Controls.Label { text: page.tr("Reset time display", "重置时间显示") }
            Controls.ComboBox {
                id: resetDisplay
                Layout.fillWidth: true
                model: page.chinese ? ["具体日期", "倒计时"] : ["Date and time", "Countdown"]
            }
            Controls.Label { text: page.tr("Balance symbol", "余额符号") }
            Controls.ComboBox {
                id: currency
                Layout.fillWidth: true
                model: page.chinese ? ["人民币 ¥", "美元 $"] : ["Yuan ¥", "US dollar $"]
            }
            Controls.Label {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                text: page.tr("The symbol changes the display only. Amounts are not converted.", "切换符号只改变显示，不会换算金额。")
                wrapMode: Text.Wrap
                opacity: 0.75
            }
            Controls.CheckBox {
                id: showSessionBar
                Layout.columnSpan: 2
                text: page.tr("Show bottom session bar", "显示左下角会话信息")
            }
        }

        SectionHeading {
            text: page.tr("Progress graphics", "进度图形")
        }
        OptionGrid {
            Controls.Label { text: page.tr("Progress style", "进度样式") }
            Controls.ComboBox {
                id: style
                Layout.fillWidth: true
                model: page.chinese ? ["普通进度条", "圆形进度", "圆形水位进度"]
                    : ["Progress bar", "Circular", "Water level"]
                currentIndex: page.cfg_quotaStyle === 1 || page.cfg_quotaStyle === 2 ? page.cfg_quotaStyle : 0
                onActivated: index => page.cfg_quotaStyle = index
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
            Kirigami.Heading {
                Layout.columnSpan: 2
                Layout.topMargin: Kirigami.Units.smallSpacing
                level: 3
                text: page.tr("Progress bar", "条形进度")
            }
            Controls.Label { text: page.tr("Bar thickness (px)", "条形粗细（像素）") }
            ThicknessSlider {
                id: barThickness
                label: page.tr("Bar thickness", "条形粗细")
            }
            Controls.Label { text: page.tr("Bar depletion direction", "条形减少方向") }
            Controls.ComboBox {
                id: barDirection
                Layout.fillWidth: true
                model: page.chinese ? ["从左向右", "从右向左"] : ["Left to right", "Right to left"]
            }
            Kirigami.Heading {
                Layout.columnSpan: 2
                Layout.topMargin: Kirigami.Units.smallSpacing
                level: 3
                text: page.tr("Ring and water level", "圆环与水位")
            }
            Controls.Label { text: page.tr("Ring and water diameter (px)", "圆环／水位图直径（像素）") }
            Controls.SpinBox {
                id: dialDiameter
                from: 52
                to: 120
                editable: true
            }
            Controls.Label { text: page.tr("Ring thickness (px)", "圆环粗细（像素）") }
            ThicknessSlider {
                id: ringThickness
                label: page.tr("Ring thickness", "圆环粗细")
            }
            Controls.Label { text: page.tr("Ring depletion direction", "圆环减少方向") }
            Controls.ComboBox {
                id: ringDirection
                Layout.fillWidth: true
                model: page.chinese ? ["顺时针", "逆时针"] : ["Clockwise", "Counterclockwise"]
            }
        }

        SectionHeading {
            text: page.tr("Low quota warning", "低额度警告")
        }
        OptionGrid {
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
            Controls.Label { text: page.tr("Warning color", "警告色") }
            RowLayout {
                Layout.fillWidth: true

                Rectangle {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: width
                    radius: width / 4
                    color: page.warningColor
                    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
                }
                Controls.TextField {
                    Layout.fillWidth: true
                    text: page.cfg_customWarningColor
                    placeholderText: page.tr("Theme color", "主题色")
                    Accessible.name: page.tr("Warning color in hex", "警告色十六进制值")
                    validator: RegularExpressionValidator { regularExpression: /^(#[0-9a-fA-F]{6})?$/ }
                    onTextEdited: if (acceptableInput) page.setWarningColor(text)
                    onEditingFinished: text = Qt.binding(() => page.cfg_customWarningColor)
                }
                Controls.Button {
                    text: page.tr("Choose…", "选色…")
                    onClicked: {
                        warningPicker.selectedColor = page.warningColor;
                        warningPicker.open();
                    }
                }
                Controls.Button {
                    visible: !!page.cfg_customWarningColor
                    text: page.tr("Use theme", "恢复主题色")
                    onClicked: page.setWarningColor("")
                }
            }
        }

        SectionHeading {
            text: page.tr("Backgrounds", "背景")
        }
        Kirigami.Heading {
            level: 3
            text: page.tr("Panel background", "面板背景")
        }
        BackgroundOptions { id: panelBackground }

        Kirigami.Heading {
            Layout.topMargin: Kirigami.Units.smallSpacing
            level: 3
            text: page.tr("Card background", "卡片背景")
        }
        BackgroundOptions { id: cardBackground }
        Item { Layout.preferredHeight: page.inset }
    }

    component SectionHeading: Kirigami.Heading {
        Layout.topMargin: page.inset
        level: 2
    }

    component OptionGrid: GridLayout {
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 25
        columns: 2
        columnSpacing: page.inset
    }

    component SessionInterval: RowLayout {
        id: sessionInterval
        required property string label
        property alias value: seconds.value

        Controls.Label { text: sessionInterval.label }
        Controls.SpinBox {
            id: seconds
            from: 2
            to: 60
            editable: true
        }
    }

    component ThicknessSlider: RowLayout {
        id: thicknessControl

        required property string label
        property alias value: slider.value

        Layout.fillWidth: true

        Controls.Slider {
            id: slider
            Layout.fillWidth: true
            from: 2
            to: 18
            stepSize: 1
            snapMode: Controls.Slider.SnapAlways
            Accessible.name: thicknessControl.label
        }
        Controls.Label {
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
            horizontalAlignment: Text.AlignRight
            text: slider.value.toFixed(0)
        }
    }

    component BackgroundOptions: OptionGrid {
        id: backgroundOptions

        property string tint: "#ffffff"
        property alias effect: backgroundEffect.currentIndex
        property alias alphaPercent: backgroundOpacity.value
        readonly property bool themed: effect === 2

        Controls.Label { text: page.tr("Effect", "背景效果") }
        Controls.ComboBox {
            id: backgroundEffect
            Layout.fillWidth: true
            model: page.chinese ? ["纯色", "半透明", "毛玻璃"] : ["Solid", "Translucent", "Frosted glass"]
        }
        Controls.Label {
            text: backgroundOptions.themed ? page.tr("Glass strength", "毛玻璃强度") : page.tr("Opacity", "不透明度")
        }
        RowLayout {
            Layout.fillWidth: true
            enabled: backgroundEffect.currentIndex !== 0
            Controls.Slider {
                Layout.fillWidth: true
                from: 0
                to: 100
                stepSize: 1
                value: backgroundOpacity.value
                onMoved: backgroundOpacity.value = value
                Accessible.name: backgroundOptions.themed ? page.tr("Adjust glass strength", "拖动调整毛玻璃强度")
                    : page.tr("Adjust background opacity", "拖动调整背景不透明度")
            }
            Controls.SpinBox {
                id: backgroundOpacity
                from: 0
                to: 100
                editable: true
                Accessible.name: backgroundOptions.themed ? page.tr("Glass strength (%)", "毛玻璃强度（%）")
                    : page.tr("Background opacity (%)", "背景不透明度（%）")
            }
            Controls.Label { text: "%" }
        }
        Controls.Label {
            text: page.tr("Color", "背景颜色")
            enabled: !backgroundOptions.themed
        }
        RowLayout {
            Layout.fillWidth: true
            enabled: !backgroundOptions.themed
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: width
                radius: width / 4
                color: backgroundOptions.tint
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
            }
            Controls.TextField {
                Layout.fillWidth: true
                text: backgroundOptions.tint
                placeholderText: "#ffffff"
                Accessible.name: page.tr("Background color in hex", "背景颜色十六进制值")
                validator: RegularExpressionValidator { regularExpression: /^#[0-9a-fA-F]{6}$/ }
                onTextEdited: if (acceptableInput) backgroundOptions.tint = text
                onEditingFinished: text = Qt.binding(() => backgroundOptions.tint)
            }
            Controls.Button {
                text: page.tr("Choose…", "选色…")
                onClicked: {
                    backgroundPicker.selectedColor = backgroundOptions.tint;
                    backgroundPicker.open();
                }
            }
        }
        ColorDialog {
            id: backgroundPicker
            title: page.tr("Background color", "背景颜色")
            options: ColorDialog.DontUseNativeDialog
            onAccepted: backgroundOptions.tint = ProgressColor.normalize(selectedColor)
        }
    }

    ColorDialog {
        id: picker
        title: page.tr("Progress color", "进度颜色")
        options: ColorDialog.DontUseNativeDialog
        onAccepted: page.cfg_customProgressColor = ProgressColor.normalize(selectedColor)
    }

    ColorDialog {
        id: warningPicker
        title: page.tr("Warning color", "警告色")
        options: ColorDialog.DontUseNativeDialog
        onAccepted: page.setWarningColor(warningPicker.selectedColor)
    }
}
