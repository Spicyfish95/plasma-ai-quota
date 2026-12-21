pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "ProgressColor.js" as ProgressColor
import "Backend.js" as Backend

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
    property string updateStatus: ""
    property alias cfg_antigravityAutoUpdate: antigravityAutoUpdate.checked
    property alias cfg_showSessionBar: showSessionBar.checked
    ExecutableRequest {
        id: overlayUpdate
        timeout: 90000
        onCompleted: result => {
            if (!result?.ok)
                page.updateStatus = page.tr("Update check failed", "检查更新失败");
            else if (result.status === "updated")
                page.updateStatus = page.tr("Updated to ", "已更新到 ") + result.latest;
            else
                page.updateStatus = page.tr("Already up to date: ", "已是最新：") + result.current;
        }
    }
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
    readonly property real labelWidth: Kirigami.Units.gridUnit * (chinese ? 9 : 11)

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
    contentHeight: options.implicitHeight + page.inset

    ColumnLayout {
        id: options
        width: Math.min(Math.max(0, page.availableWidth - page.inset * 2), Kirigami.Units.gridUnit * 34)
        x: page.inset
        y: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        SectionHeading {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: page.tr("Account & apps", "账户与应用")
        }

        SubHeading { text: "Codex" }
        OptionGrid {
            FormLabel { text: page.tr("Auto refresh", "自动刷新") }
            IntervalToggle {
                minutes: page.cfg_codexRefreshMinutes
                accessibleLabel: page.tr("Codex auto refresh", "Codex 自动刷新")
                onChanged: minutes => page.cfg_codexRefreshMinutes = minutes
            }
            FormLabel {
                text: page.tr("Session interval", "会话统计间隔")
                enabled: page.cfg_codexRefreshMinutes > 0
            }
            SessionInterval {
                id: codexSessionInterval
                enabled: page.cfg_codexRefreshMinutes > 0
                accessibleLabel: page.tr("Codex session interval (seconds)", "Codex 会话统计间隔（秒）")
            }
            FormLabel { text: page.tr("Toolbar HUD", "工具栏会话信息") }
            Controls.CheckBox {
                id: codexShowHud
                text: page.tr("Show inside Codex toolbar", "在 Codex 输入框工具栏显示")
            }
        }

        SubHeading { text: "Antigravity" }
        OptionGrid {
            FormLabel { text: page.tr("Auto refresh", "自动刷新") }
            IntervalToggle {
                minutes: page.cfg_antigravityRefreshMinutes
                accessibleLabel: page.tr("Antigravity auto refresh", "Antigravity 自动刷新")
                onChanged: minutes => page.cfg_antigravityRefreshMinutes = minutes
            }
            FormLabel {
                text: page.tr("Session interval", "会话统计间隔")
                enabled: page.cfg_antigravityRefreshMinutes > 0
            }
            SessionInterval {
                id: antigravitySessionInterval
                enabled: page.cfg_antigravityRefreshMinutes > 0
                accessibleLabel: page.tr("Antigravity session interval (seconds)", "Antigravity 会话统计间隔（秒）")
            }
            FormLabel { text: page.tr("Live translation", "实时中英切换") }
            Controls.CheckBox {
                id: antigravityLiveTranslate
                text: page.tr("Enable when launched from widget", "从小部件启动时启用")
            }
            FormLabel {
                text: page.tr("Default language", "默认语言")
                enabled: antigravityLiveTranslate.checked
            }
            Controls.ComboBox {
                id: antigravityLang
                Layout.fillWidth: true
                enabled: antigravityLiveTranslate.checked
                model: ["中文", "English"]
                currentIndex: page.cfg_antigravityLanguage === "en" ? 1 : 0
                onActivated: index => page.cfg_antigravityLanguage = index === 1 ? "en" : "zh"
            }
            FormLabel {
                text: page.tr("Toolbar HUD", "工具栏会话信息")
                enabled: antigravityLiveTranslate.checked
            }
            Controls.CheckBox {
                id: antigravityShowHud
                enabled: antigravityLiveTranslate.checked
                text: page.tr("Show inside Antigravity toolbar", "在 Antigravity 输入框工具栏显示")
            }
            FormLabel {
                text: page.tr("Translation updates", "汉化词库更新")
                enabled: antigravityLiveTranslate.checked
            }
            Controls.CheckBox {
                id: antigravityAutoUpdate
                enabled: antigravityLiveTranslate.checked
                text: page.tr("Check Antigravity-Hans upstream once a day and update automatically", "每 24 小时检查一次 Antigravity-Hans 上游并自动更新")
            }
            FormLabel { text: "" }
            RowLayout {
                Controls.Button {
                    text: page.tr("Check and update now", "立即检查并更新")
                    enabled: !overlayUpdate.active
                    onClicked: {
                        page.updateStatus = page.tr("Checking…", "检查中…");
                        overlayUpdate.start(Backend.command(Qt.resolvedUrl("../code/antigravity_i18n.py"),
                            ["update", page.cfg_antigravityLanguage, "--force", "--request-id", String(Date.now())]));
                    }
                }
                Controls.Label {
                    text: page.updateStatus
                    opacity: 0.7
                }
            }
        }

        SectionDivider {}
        SectionHeading {
            text: page.tr("Quota display", "额度显示")
        }
        OptionGrid {
            FormLabel { text: page.tr("Display style", "显示样式") }
            Controls.ComboBox {
                id: providerDisplay
                Layout.fillWidth: true
                model: page.chinese ? ["全局", "标签"] : ["All providers", "Provider tabs"]
            }
            FormLabel {
                text: page.tr("Card layout", "卡片布局")
                enabled: providerDisplay.currentIndex === 0
            }
            Controls.ComboBox {
                id: arrangement
                Layout.fillWidth: true
                enabled: providerDisplay.currentIndex === 0
                model: page.chinese ? ["纵向排列", "横向排列"] : ["Vertical", "Horizontal"]
            }
            FormLabel { text: page.tr("Measure", "额度计算") }
            Controls.ComboBox {
                id: mode
                Layout.fillWidth: true
                model: page.chinese ? ["剩余额度", "已用量"] : ["Remaining quota", "Used quota"]
            }
            FormLabel { text: page.tr("Reset time display", "重置时间显示") }
            Controls.ComboBox {
                id: resetDisplay
                Layout.fillWidth: true
                model: page.chinese ? ["具体日期", "倒计时"] : ["Date and time", "Countdown"]
            }
            FormLabel { text: page.tr("Balance symbol", "余额符号") }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Controls.ComboBox {
                    id: currency
                    Layout.fillWidth: true
                    model: page.chinese ? ["人民币 ¥", "美元 $"] : ["Yuan ¥", "US dollar $"]
                }
                Controls.Label {
                    Layout.fillWidth: true
                    text: page.tr("Display symbol only; amounts are not converted.", "仅改变显示符号，不会换算金额。")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    wrapMode: Text.Wrap
                    opacity: 0.7
                }
            }
            FormLabel { text: page.tr("Bottom session bar", "左下角会话信息") }
            Controls.CheckBox {
                id: showSessionBar
                text: page.tr("Show at bottom of widget", "在小部件底部显示")
            }
        }

        SectionDivider {}
        SectionHeading {
            text: page.tr("Progress graphics", "进度图形")
        }
        OptionGrid {
            FormLabel { text: page.tr("Progress style", "进度样式") }
            Controls.ComboBox {
                id: style
                Layout.fillWidth: true
                model: page.chinese ? ["普通进度条", "圆形进度", "圆形水位进度"]
                    : ["Progress bar", "Circular", "Water level"]
                currentIndex: page.cfg_quotaStyle === 1 || page.cfg_quotaStyle === 2 ? page.cfg_quotaStyle : 0
                onActivated: index => page.cfg_quotaStyle = index
            }
            FormLabel { text: page.tr("Progress color", "进度颜色") }
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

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
        }

        SubHeading { text: page.tr("Progress bar", "条形进度") }
        OptionGrid {
            FormLabel { text: page.tr("Bar thickness", "条形粗细") }
            ThicknessSlider {
                id: barThickness
                label: page.tr("Bar thickness", "条形粗细")
            }
            FormLabel { text: page.tr("Depletion direction", "减少方向") }
            Controls.ComboBox {
                id: barDirection
                Layout.fillWidth: true
                model: page.chinese ? ["从左向右", "从右向左"] : ["Left to right", "Right to left"]
            }
        }

        SubHeading { text: page.tr("Ring and water level", "圆环与水位") }
        OptionGrid {
            FormLabel { text: page.tr("Diameter", "直径") }
            RowLayout {
                Layout.fillWidth: true
                Controls.SpinBox {
                    id: dialDiameter
                    from: 52
                    to: 120
                    editable: true
                    Accessible.name: page.tr("Ring and water diameter (px)", "圆环／水位图直径（像素）")
                }
                Controls.Label { text: "px" }
            }
            FormLabel { text: page.tr("Ring thickness", "圆环粗细") }
            ThicknessSlider {
                id: ringThickness
                label: page.tr("Ring thickness", "圆环粗细")
            }
            FormLabel { text: page.tr("Depletion direction", "减少方向") }
            Controls.ComboBox {
                id: ringDirection
                Layout.fillWidth: true
                model: page.chinese ? ["顺时针", "逆时针"] : ["Clockwise", "Counterclockwise"]
            }
        }

        SectionDivider {}
        SectionHeading {
            text: page.tr("Low quota warning", "低额度警告")
        }
        OptionGrid {
            FormLabel { text: page.tr("Threshold", "低额度阈值") }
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
            FormLabel { text: page.tr("Warning color", "警告色") }
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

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

        SectionDivider {}
        SectionHeading {
            text: page.tr("Backgrounds", "外观背景")
        }
        SubHeading { text: page.tr("Panel background", "面板背景") }
        BackgroundOptions { id: panelBackground }

        SubHeading { text: page.tr("Card background", "卡片背景") }
        BackgroundOptions { id: cardBackground }

        Item { Layout.preferredHeight: page.inset }
    }

    component SectionDivider: Kirigami.Separator {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.largeSpacing
    }

    component SectionHeading: Kirigami.Heading {
        Layout.topMargin: Kirigami.Units.smallSpacing
        level: 2
    }

    component SubHeading: Kirigami.Heading {
        Layout.topMargin: Kirigami.Units.smallSpacing * 1.5
        level: 4
        opacity: 0.85
    }

    component FormLabel: Controls.Label {
        Layout.preferredWidth: page.labelWidth
        Layout.minimumWidth: page.labelWidth
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        horizontalAlignment: Text.AlignRight
        wrapMode: Text.Wrap
    }

    component OptionGrid: GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Kirigami.Units.largeSpacing
        rowSpacing: Kirigami.Units.smallSpacing * 1.5
    }

    component IntervalToggle: RowLayout {
        id: intervalToggle
        property int minutes: 5
        required property string accessibleLabel
        signal changed(int minutes)

        Controls.CheckBox {
            checked: intervalToggle.minutes > 0
            Accessible.name: intervalToggle.accessibleLabel
            onToggled: intervalToggle.changed(checked ? Math.abs(intervalToggle.minutes) : -Math.abs(intervalToggle.minutes))
        }
        Controls.SpinBox {
            enabled: intervalToggle.minutes > 0
            from: 1
            to: 60
            value: Math.abs(intervalToggle.minutes)
            editable: true
            Accessible.name: intervalToggle.accessibleLabel
            onValueModified: intervalToggle.changed(value)
        }
        Controls.Label {
            text: page.tr("min", "分钟")
            enabled: intervalToggle.minutes > 0
        }
    }

    component SessionInterval: RowLayout {
        id: sessionInterval
        required property string accessibleLabel
        property alias value: seconds.value

        Controls.SpinBox {
            id: seconds
            from: 2
            to: 60
            editable: true
            Accessible.name: sessionInterval.accessibleLabel
        }
        Controls.Label {
            text: page.tr("sec", "秒")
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
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
            horizontalAlignment: Text.AlignRight
            text: slider.value.toFixed(0) + " px"
        }
    }

    component BackgroundOptions: OptionGrid {
        id: backgroundOptions

        property string tint: "#ffffff"
        property alias effect: backgroundEffect.currentIndex
        property alias alphaPercent: backgroundOpacity.value
        readonly property bool themed: effect === 2

        FormLabel { text: page.tr("Effect", "背景效果") }
        Controls.ComboBox {
            id: backgroundEffect
            Layout.fillWidth: true
            model: page.chinese ? ["纯色", "半透明", "毛玻璃"] : ["Solid", "Translucent", "Frosted glass"]
        }
        FormLabel {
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
        FormLabel {
            text: page.tr("Color", "背景颜色")
            enabled: !backgroundOptions.themed
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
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
