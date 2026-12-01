pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import "Backend.js" as Backend

ColumnLayout {
    id: page

    property string cfg_apiRevision
    property string cfg_apiRefreshRules: "{}"
    property string cfg_apiDisplayRules: "{}"
    readonly property var refreshRules: Backend.refreshRules(cfg_apiRefreshRules)
    readonly property var displayRules: Backend.refreshRules(cfg_apiDisplayRules)
    readonly property bool selectedHidden: !!selected && displayRules[selected.id] === false
    property var entries: []
    property var selected: null
    property string pending: ""
    property string pendingAction: ""
    property int requestCounter: 0
    readonly property string requestPrefix: Date.now().toString(36) + "-" + Math.random().toString(36).slice(2)
    property var activeXhr: null
    property string notice: ""
    property bool loaded: false
    property string customAddress: ""
    property var actionEntry: null
    property string revealedId: ""
    property string revealedKey: ""
    readonly property bool chinese: Qt.locale().name.startsWith("zh")
    readonly property var kinds: ["openai", "deepseek", "openrouter", "custom"]
    readonly property var endpoints: ["https://api.openai.com/v1/organization/usage/completions", "https://api.deepseek.com/user/balance", "https://openrouter.ai/api/v1/credits"]
    readonly property bool custom: kinds[type.currentIndex] === "custom"

    function tr(english, translated) {
        return chinese ? translated : english;
    }

    function request(action, change) {
        if (action !== "reveal")
            hideKey();
        pendingAction = action;
        const requestId = requestPrefix + "-" + (++requestCounter);
        const args = action === "save" || action === "detect" || action === "reveal"
            ? ["start", requestId]
            : [action, JSON.stringify(change || {}), requestId];
        pending = Backend.command(Qt.resolvedUrl("../code/provider_settings.py"), args);
        runner.connectSource(pending);
    }

    function load(index) {
        hideKey();
        selected = index > 0 ? entries[index - 1] : null;
        name.text = selected?.name || "";
        const selectedKind = kinds.indexOf(selected?.type || "custom");
        type.currentIndex = selectedKind >= 0 ? selectedKind : kinds.indexOf("custom");
        providerEnabled.checked = selected?.enabled !== false;
        customAddress = selected?.url || "";
        metrics.text = JSON.stringify(selected?.metrics?.length ? selected.metrics : [
            {
                label: tr("Remaining", "剩余额度"),
                path: "data.remaining",
                unit: "USD"
            }
        ], null, 2);
        apiKey.clear();
        clearKey.checked = false;
    }

    function hideKey() {
        revealedKey = "";
        revealedId = "";
    }

    function openEditor(index) {
        load(index);
        notice = "";
        editor.open();
    }

    function submit(action) {
        if (action === "detect" && selectedHidden)
            return;
        let mapping = [];
        if (custom) {
            if (!customAddress.trim()) {
                notice = tr("Enter the provider's domain or usage endpoint.", "请输入服务商域名或用量查询接口地址。");
                address.forceActiveFocus();
                return;
            }
            try {
                mapping = JSON.parse(metrics.text);
            } catch (error) {
                notice = tr("Enter a valid JSON metrics array.", "请输入有效的 JSON 指标数组。");
                return;
            }
        }
        draftMetrics = mapping;
        notice = action === "detect" ? tr("Checking endpoint…", "正在检测接口…") : "";
        request(action);
    }

    property var draftMetrics: []

    function sendDraft(connection) {
        if (!Number.isInteger(connection.port) || connection.port < 1 || connection.port > 65535 || !/^[A-Za-z0-9_-]{43}$/.test(connection.token))
            throw new Error();
        const action = pendingAction;
        const xhr = new XMLHttpRequest();
        xhr.open("POST", "http://127.0.0.1:" + connection.port + "/" + connection.token);
        xhr.setRequestHeader("Content-Type", "application/json");
        activeXhr = xhr;
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE || page.activeXhr !== xhr)
                return;
            page.activeXhr = null;
            try {
                if (xhr.status !== 200)
                    throw new Error();
                page.handleResult(JSON.parse(xhr.responseText), action);
            } catch (error) {
                page.handleResult({
                    error: "local_error"
                }, action);
            }
        };
        const change = action === "reveal" ? {
            id: actionEntry.id
        } : {
            id: selected?.id || "",
            name: name.text.trim(),
            type: kinds[type.currentIndex],
            url: custom ? customAddress.trim() : "",
            enabled: providerEnabled.checked,
            offline: selectedHidden,
            metrics: draftMetrics,
            newKey: apiKey.text.trim(),
            clearKey: clearKey.checked
        };
        xhr.send(JSON.stringify({
            action: action,
            change: change
        }));
    }

    function cancelDraft() {
        const xhr = activeXhr;
        if (xhr) {
            activeXhr = null;
            xhr.abort();
        }
    }

    function handleResult(result, action) {
        pendingAction = "";
        if (result.error) {
            const errors = {
                key_missing: tr("Enter a valid API key.", "请输入有效的 API 密钥。"),
                https_required: tr("Enter a valid HTTPS URL.", "请输入有效的 HTTPS 地址。"),
                provider_limit: tr("You can configure up to 16 providers.", "最多可配置 16 个服务商。"),
                unauthorized: tr("Authentication failed. Check the API key and permissions.", "鉴权失败，请检查 API 密钥和权限。"),
                connection: tr("Could not connect to the usage endpoint.", "无法连接用量接口。"),
                discovery_failed: tr("No usage endpoint recognized. Enter the provider’s full usage URL and metric field.", "未识别到用量接口，请填写服务商的完整用量地址和指标字段。"),
                no_quota: tr("The endpoint responded, but no usage matched. Check the metrics mapping.", "接口有响应，但未读到用量，请检查指标映射。"),
                invalid_response: tr("The endpoint returned an unreadable response.", "接口返回了无法解析的响应。"),
                local_error: tr("The local settings helper could not complete the request.", "本地配置程序未能完成请求。")
            };
            notice = errors[result.error] || (/^HTTP [0-9]+$/.test(result.error) ? result.error : tr("Check the endpoint, metrics, or providers.json.", "请检查接口地址、指标映射或 providers.json。"));
            return;
        }
        if (action === "reveal") {
            if (visible) {
                revealedId = result.id;
                revealedKey = result.key;
                revealTimer.restart();
            }
            return;
        }
        if (action === "detect") {
            if (result.resolved) {
                name.text = name.text || result.resolved.name;
                type.currentIndex = kinds.indexOf(result.resolved.type);
                customAddress = result.resolved.type === "custom" ? result.resolved.url : "";
                metrics.text = JSON.stringify(result.resolved.metrics, null, 2);
            }
            notice = tr("Endpoint works. Usage metrics found: ", "接口检测通过，读到的用量指标数：") + result.matched;
            return;
        }
        entries = result.entries;
        loaded = true;
        if (action !== "list") {
            cfg_apiRevision = String(Date.now());
            if (action === "save")
                editor.accept();
            else
                showSavedNotice();
        }
    }

    function showSavedNotice() {
        notice = tr("Saved. Apply to update the widget.", "已保存。点击应用即可更新小部件。");
    }

    Component.onCompleted: request("list")
    Component.onDestruction: cancelDraft()

    Timer {
        id: watchdog
        interval: 24000
        running: page.pendingAction.length > 0
        onTriggered: {
            page.cancelDraft();
            if (page.pending) {
                const source = page.pending;
                page.pending = "";
                runner.disconnectSource(source);
            }
            page.handleResult({
                error: "local_error"
            }, page.pendingAction);
        }
    }

    Plasma5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: (source, data) => {
            if (source !== page.pending || data["exit code"] === undefined)
                return;
            runner.disconnectSource(source);
            page.pending = "";
            try {
                const result = JSON.parse(data.stdout);
                if (!result.error && (page.pendingAction === "save" || page.pendingAction === "detect" || page.pendingAction === "reveal"))
                    page.sendDraft(result);
                else
                    page.handleResult(result, page.pendingAction);
            } catch (error) {
                page.cancelDraft();
                page.handleResult({
                    error: "local_error"
                }, page.pendingAction);
            }
        }
    }

    Timer {
        id: revealTimer
        interval: 15000
        onTriggered: page.hideKey()
    }

    onVisibleChanged: if (!visible)
        hideKey()

    RowLayout {
        Layout.fillWidth: true

        Kirigami.Heading {
            Layout.fillWidth: true
            level: 2
            text: page.tr("API providers", "API 服务商")
        }
        Controls.Button {
            text: page.tr("Add provider", "添加服务商")
            icon.name: "list-add"
            enabled: page.loaded && !page.pendingAction
            onClicked: page.openEditor(0)
        }
    }

    GridLayout {
        Layout.fillWidth: true
        visible: page.entries.length > 0
        enabled: !page.pendingAction
        columns: 3
        columnSpacing: Kirigami.Units.smallSpacing

        Controls.Label {
            text: page.tr("Provider", "服务商")
            font.bold: true
        }
        Controls.Label {
            text: "API Key"
            font.bold: true
        }
        Controls.Label {
            text: page.tr("Actions", "操作")
            font.bold: true
        }

        Repeater {
            model: page.entries.length * 3

            delegate: Loader {
                id: cell
                required property int index
                readonly property var entry: page.entries[Math.floor(index / 3)]
                readonly property int column: index % 3
                Layout.fillWidth: column !== 2
                Layout.minimumWidth: 0
                sourceComponent: column === 0 ? providerCell : column === 1 ? keyCell : actionCell

                Component {
                    id: providerCell
                    ColumnLayout {
                        opacity: cell.entry?.enabled === false ? 0.55 : 1
                        Controls.Label {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: cell.entry?.name || cell.entry?.id || ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                        }
                        Controls.CheckBox {
                            text: page.tr("Show data", "显示数据")
                            Accessible.name: (cell.entry?.name || "") + " " + text
                            checked: page.displayRules[cell.entry?.id] !== false
                            onToggled: {
                                const rules = Object.assign({}, page.displayRules);
                                if (checked)
                                    delete rules[cell.entry.id];
                                else
                                    rules[cell.entry.id] = false;
                                page.cfg_apiDisplayRules = JSON.stringify(rules);
                            }
                        }
                        RefreshSettings {
                            enabled: cell.entry?.enabled !== false && page.displayRules[cell.entry?.id] !== false
                            label: page.tr("Auto", "自动")
                            Accessible.name: (cell.entry?.name || "") + " " + label
                            minutes: Backend.refreshMinutes(page.refreshRules[cell.entry?.id])
                            onChanged: minutes => page.cfg_apiRefreshRules = JSON.stringify(
                                Object.assign({}, page.refreshRules, {[cell.entry.id]: minutes}))
                        }
                    }
                }
                Component {
                    id: keyCell
                    Controls.TextField {
                        readOnly: true
                        selectByMouse: true
                        implicitWidth: Kirigami.Units.gridUnit * 9
                        text: page.revealedId === cell.entry?.id ? page.revealedKey : cell.entry?.hasKey ? "••••••••" : "—"
                        Accessible.name: "API Key"
                    }
                }
                Component {
                    id: actionCell
                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Controls.Button {
                            text: page.revealedId === cell.entry?.id ? page.tr("Hide", "隐藏") : page.tr("Show", "显示")
                            enabled: !!cell.entry?.hasKey
                            Controls.ToolTip.text: text
                            Controls.ToolTip.visible: hovered
                            onClicked: {
                                if (page.revealedId === cell.entry.id) {
                                    page.hideKey();
                                } else {
                                    page.hideKey();
                                    page.actionEntry = cell.entry;
                                    page.request("reveal");
                                }
                            }
                        }
                        Controls.Button {
                            text: page.tr("Edit", "编辑")
                            Controls.ToolTip.text: text
                            Controls.ToolTip.visible: hovered
                            onClicked: page.openEditor(Math.floor(cell.index / 3) + 1)
                        }
                        Controls.Button {
                            text: page.tr("Delete", "删除")
                            Controls.ToolTip.text: text
                            Controls.ToolTip.visible: hovered
                            onClicked: {
                                page.hideKey();
                                page.actionEntry = cell.entry;
                                confirm.open();
                            }
                        }
                    }
                }
            }
        }
    }

    property bool savedEditor: false

    property QtObject popupState: QtObject {
        property Controls.Dialog dialog: Controls.Dialog {
            id: editor
            readonly property real sideInset: Kirigami.Units.largeSpacing * 2
            parent: Controls.Overlay.overlay
            anchors.centerIn: parent
            modal: true
            width: Math.min(parent?.width || 540, 540) - Kirigami.Units.largeSpacing
            height: Math.min(implicitHeight, Math.max(0, (parent?.height || 600) - 2 * Kirigami.Units.largeSpacing))
            title: page.selected ? page.tr("Edit provider", "编辑服务商") : page.tr("Add provider", "添加服务商")
            closePolicy: page.pendingAction ? Controls.Popup.NoAutoClose : Controls.Popup.CloseOnEscape
            onOpened: {
                page.savedEditor = false;
                const viewport = formScroll.contentItem as Flickable;
                viewport.contentX = 0;
                viewport.contentY = 0;
                formScroll.forceActiveFocus();
                name.cursorPosition = 0;
                address.cursorPosition = 0;
                metrics.cursorPosition = 0;
            }
            onAccepted: page.savedEditor = true
            onClosed: {
                apiKey.clear();
                page.selected = null;
                if (page.savedEditor)
                    page.showSavedNotice();
                else
                    page.notice = "";
            }

            contentItem: Controls.ScrollView {
                id: formScroll
                contentWidth: availableWidth
                contentHeight: form.implicitHeight
                implicitHeight: form.implicitHeight
                leftPadding: editor.sideInset
                rightPadding: editor.sideInset
                Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

                ColumnLayout {
                    id: form
                    width: formScroll.availableWidth
                    spacing: Kirigami.Units.smallSpacing
                    enabled: !page.pendingAction

                    Controls.Label { text: page.tr("Display name", "显示名称") }
                    Controls.TextField {
                        id: name
                        Layout.fillWidth: true
                        Accessible.name: page.tr("Display name", "显示名称")
                        maximumLength: 100
                        placeholderText: type.currentText
                    }
                    Controls.CheckBox {
                        id: providerEnabled
                        text: page.tr("Refresh this provider", "刷新此服务商")
                        checked: true
                    }

                    Controls.Label {
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        text: page.tr("Usage API", "用量接口类型")
                    }
                    Controls.ComboBox {
                        id: type
                        Layout.fillWidth: true
                        Accessible.name: page.tr("Usage API", "用量接口类型")
                        model: ["OpenAI", "DeepSeek", "OpenRouter", page.tr("Custom provider (JSON)", "自定义服务商（JSON）")]
                    }
                    Controls.Label { text: page.tr("Domain or usage URL", "域名或用量接口地址") }
                    Controls.TextField {
                        id: address
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Accessible.name: page.tr("Domain or usage URL", "域名或用量接口地址")
                        text: page.custom ? page.customAddress : (page.endpoints[type.currentIndex] || "")
                        readOnly: !page.custom
                        selectByMouse: true
                        inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        placeholderText: "api.example.com"
                        onTextEdited: page.customAddress = text
                    }
                    Controls.Label {
                        visible: page.custom
                        Layout.fillWidth: true
                        text: page.tr("Enter a domain to find its usage endpoint automatically.", "输入域名可自动识别用量接口。")
                        wrapMode: Text.Wrap
                    }
                    Controls.Label {
                        visible: page.custom
                        text: page.tr("Metrics (JSON)", "指标映射（JSON）")
                    }
                    Controls.TextArea {
                        id: metrics
                        visible: page.custom
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: Math.max(implicitHeight, Kirigami.Units.gridUnit * 4)
                        Accessible.name: page.tr("Metrics (JSON)", "指标映射（JSON）")
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.WrapAnywhere
                        selectByMouse: true
                    }

                    Controls.Label {
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        text: "API Key"
                    }
                    Controls.Label {
                        visible: !page.custom && type.currentIndex !== 1
                        Layout.fillWidth: true
                        text: type.currentIndex === 0 ? page.tr("Use an OpenAI organization admin key.", "请使用 OpenAI 组织管理员密钥。") : page.tr("Use an OpenRouter management key.", "请使用 OpenRouter 管理密钥。")
                        wrapMode: Text.Wrap
                    }
                    Controls.TextField {
                        id: apiKey
                        Layout.fillWidth: true
                        Accessible.name: "API Key"
                        echoMode: TextInput.Password
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        placeholderText: page.selected?.hasKey ? page.tr("Leave blank to keep saved key", "留空保留现有密钥") : page.tr("Enter API key", "输入 API 密钥")
                        onTextEdited: clearKey.checked = false
                    }
                    Controls.CheckBox {
                        id: clearKey
                        visible: !!page.selected?.hasKey
                        text: page.tr("Remove saved key", "移除已保存的密钥")
                        onClicked: if (checked)
                            apiKey.clear()
                    }
                }
            }

            footer: ColumnLayout {
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: editor.sideInset
                    Layout.rightMargin: editor.sideInset
                    visible: page.notice.length > 0
                    text: page.notice
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: editor.sideInset
                    Layout.rightMargin: editor.sideInset
                    Layout.topMargin: Kirigami.Units.largeSpacing
                    Layout.bottomMargin: Kirigami.Units.largeSpacing
                    enabled: !page.pendingAction
                    Item {
                        Layout.fillWidth: true
                    }
                    Controls.Button {
                        text: page.tr("Cancel", "取消")
                        onClicked: editor.close()
                    }
                    Controls.Button {
                        text: page.tr("Check endpoint", "检测接口")
                        icon.name: "network-connect"
                        enabled: !page.selectedHidden
                        onClicked: page.submit("detect")
                    }
                    Controls.Button {
                        text: page.tr("Save provider", "保存服务商")
                        icon.name: "document-save"
                        enabled: page.custom ? page.customAddress.trim().length > 0 : name.text.trim().length > 0
                        onClicked: page.submit("save")
                    }
                }
            }
        }
        property Controls.Dialog removeDialog: Controls.Dialog {
            id: confirm
            parent: Controls.Overlay.overlay
            anchors.centerIn: parent
            width: Math.min(parent?.width ?? 360, Kirigami.Units.gridUnit * 20)
            title: page.tr("Remove provider?", "删除服务商？")
            standardButtons: Controls.Dialog.Ok | Controls.Dialog.Cancel
            modal: true
            contentItem: Controls.Label {
                text: page.actionEntry?.name || page.actionEntry?.id || ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
            }
            onAccepted: page.request("remove", {
                id: page.actionEntry.id
            })
        }
    }

    Controls.Label {
        Layout.fillWidth: true
        visible: !editor.visible && page.notice.length > 0
        text: page.notice
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
}
