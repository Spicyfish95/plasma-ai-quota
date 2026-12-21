pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager
import "Backend.js" as Backend
import "ProgressColor.js" as ProgressColor

PlasmoidItem {
    id: root

    readonly property bool chinese: Qt.locale().name.startsWith("zh")
    readonly property string titleText: tr("AI Quota", "AI 额度")
    readonly property var settings: Plasmoid.configuration
    readonly property var labels: ({
            codex_primary: tr("Primary window", "主要窗口"),
            codex_secondary: tr("Secondary window", "次要窗口"),
            codex_credits: tr("Credits", "积分余额"),
            api_balance: tr("Balance", "余额"),
            num_model_requests: tr("Requests", "请求数"),
            input_tokens: tr("Input tokens", "输入 Token"),
            output_tokens: tr("Output tokens", "输出 Token"),
            input_cached_tokens: tr("Cached input tokens", "缓存命中 Token"),
            unlimited: tr("Unlimited", "不限"),
            unauthorized: tr("Check the API key and its permissions", "请检查 API 密钥及其权限"),
            connection: tr("Could not reach the server", "无法连接服务器"),
            invalid_response: tr("Could not read the response", "无法读取响应"),
            timeout: tr("Request timed out", "请求超时"),
            codex_missing: tr("Install the Codex CLI", "请安装 Codex CLI"),
            codex_login: tr("Sign in to Codex with your ChatGPT account", "请用 ChatGPT 账号登录 Codex"),
            codex_rpc: tr("Could not read Codex account limits", "无法读取 Codex 账户额度"),
            antigravity_missing: tr("Open Antigravity and sign in", "请打开 Antigravity 并登录"),
            antigravity_unavailable: tr("Antigravity did not return quota data", "Antigravity 未返回额度数据"),
            config_invalid: tr("Check providers.json", "请检查 providers.json"),
            https_required: tr("The quota URL must use HTTPS", "额度接口必须使用 HTTPS"),
            key_missing: tr("Check the API key source", "请检查 API 密钥来源"),
            no_quota: tr("No quota data returned", "接口未返回可用额度"),
            inactive: tr("No signed-in account or quota service detected", "未检测到已登录的账户或额度服务")
        })
    property var providers: []
    readonly property bool tabsMode: settings.providerDisplay === 1
    readonly property bool horizontalCards: !tabsMode && settings.cardLayout === 1
    readonly property int quotaStyle: settings.quotaStyle === 1 || settings.quotaStyle === 2 ? settings.quotaStyle : 0
    readonly property bool circularStyle: quotaStyle !== 0
    property string selectedProviderId: ""
    readonly property var providersById: new Map(providers.map(provider => [provider.id, provider]))
    readonly property var orderedProviders: {
        const order = readProviderOrder(settings.providerOrder);
        const byId = new Map(providersById);
        const sorted = [];
        for (const id of order) {
            if (byId.has(id)) {
                sorted.push(byId.get(id));
                byId.delete(id);
            }
        }
        return sorted.concat(Array.from(byId.values())).filter(provider =>
            !provider.id.startsWith("api:") || providerIsOpen(provider.id));
    }
    readonly property string orderedProviderIdsKey: JSON.stringify(orderedProviders.map(provider => provider.id))
    readonly property var orderedProviderIds: JSON.parse(orderedProviderIdsKey)
    readonly property int selectedProviderIndex: Math.max(0, orderedProviders.findIndex(provider => provider.id === selectedProviderId))
    readonly property var visibleProviders: tabsMode ? orderedProviders.slice(selectedProviderIndex, selectedProviderIndex + 1) : orderedProviders
    readonly property var visibleProviderIds: tabsMode ? orderedProviderIds.slice(selectedProviderIndex, selectedProviderIndex + 1) : orderedProviderIds
    property var previousReadings: Object.create(null)
    readonly property color progressColor: ProgressColor.normalize(settings.customProgressColor) || systemColors.progressAccent
    readonly property color panelInk: "#222222"
    readonly property color panelTint: ProgressColor.normalize(settings.panelBackgroundColor) || "#ffffff"
    readonly property real panelOpacity: settings.panelBackgroundEffect === 0 ? 1 : settings.panelBackgroundOpacity / 100
    readonly property bool panelFrosted: settings.panelBackgroundEffect === 2
    readonly property bool cardFrosted: settings.cardBackgroundEffect === 2
    readonly property Item wallpaper: Plasmoid.formFactor === PlasmaCore.Types.Planar
        ? Plasmoid.containment?.wallpaperGraphicsObject ?? null : null
    readonly property color panelForeground: panelFrosted ? Kirigami.Theme.textColor
        : Kirigami.ColorUtils.brightnessForColor(panelTint) === Kirigami.ColorUtils.Dark ? "white" : panelInk
    readonly property color cardTint: ProgressColor.normalize(settings.cardBackgroundColor) || "#ffffff"
    readonly property real cardOpacity: settings.cardBackgroundEffect === 0 ? 1 : settings.cardBackgroundOpacity / 100
    readonly property color cardInk: cardFrosted ? panelForeground : Kirigami.ColorUtils.brightnessForColor(
        Kirigami.ColorUtils.tintWithAlpha(panelTint, cardTint, cardOpacity)) === Kirigami.ColorUtils.Dark ? "white" : panelInk
    readonly property bool barClearsFromLeft: settings.barDirection === 0
    readonly property int barThickness: Math.min(18, settings.barThickness)
    SystemAccent { id: systemColors }
    readonly property bool showUsed: settings.quotaMode === 1
    readonly property int lowQuotaThreshold: settings.lowQuotaThreshold
    readonly property color dangerColor: ProgressColor.normalize(settings.customWarningColor) || systemColors.warningAccent
    readonly property string measureLabel: showUsed ? tr("Used", "已用") : tr("Remaining", "剩余")
    readonly property var apiRefreshRules: Backend.refreshRules(settings.apiRefreshRules)
    readonly property var apiDisplayRules: Backend.refreshRules(settings.apiDisplayRules)
    readonly property var automaticProviders: providers.filter(provider => refreshMinutes(provider.id) > 0
        && !["inactive", "unauthorized", "codex_login", "codex_missing", "config_invalid", "https_required", "key_missing"].includes(provider.error))
    property bool needsProviderList: true
    property var lastRequests: ({})
    property var manualCooldowns: ({})
    property int requestCounter: 0
    readonly property bool refreshing: codexQuota.active || antigravityQuota.active || apiQuota.active
    readonly property real nextRefresh: {
        let next = needsProviderList && !apiQuota.active ? 0 : Infinity;
        for (const provider of automaticProviders)
            next = Math.min(next, autoRefreshAt(provider.id));
        for (const deadline of Object.values(manualCooldowns))
            next = Math.min(next, deadline);
        return next;
    }
    property string globalError: ""
    property var sessionUsages: ({codex: null, antigravity: null})
    property var sessionRevisions: ({codex: "", antigravity: ""})
    property string codexCursor: ""
    property var sessionIdleCounts: ({codex: 0, antigravity: 0})
    readonly property bool sessionBarVisible: settings.showSessionBar
        && (preferredRepresentation === fullRepresentation || expanded)
        && (fullRepresentationItem?.visible ?? false)
    property double resetClock: Date.now()
    property bool codexWindowOpen: false
    property bool antigravityWindowOpen: false
    property string codexWindowTitle: ""
    property string antigravityWindowTitle: ""
    readonly property bool antigravitySignedIn: antigravityWindowOpen && providers.some(provider =>
        provider.id === "antigravity" && provider.timestamp > 0 && (!provider.error || provider.error === "no_quota"))
    readonly property var antigravityRetryDelays: [2000, 4000, 8000, 12000]
    property int antigravityRetryIndex: 0
    property bool antigravityStarting: false
    readonly property date lastUpdate: new Date(visibleProviders.reduce((timestamp, provider) => provider.rows.length > 0 ? Math.max(timestamp, provider.timestamp * 1000) : timestamp, 0))

    Plasmoid.title: titleText
    Plasmoid.icon: "view-statistics"
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : compactRepresentation
    toolTipMainText: titleText
    toolTipSubText: tr("Provider balances and reset times", "服务商余额与重置时间")

    function tr(english, chineseText) {
        return chinese ? chineseText : english;
    }

    function compactTokens(value) {
        if (value === undefined || value === null)
            return "—";
        if (value >= 1000000000)
            return Number((value / 1000000000).toFixed(2)) + "B";
        if (value >= 1000000)
            return Number((value / 1000000).toFixed(2)) + "M";
        if (value >= 1000)
            return Number((value / 1000).toFixed(1)) + "K";
        return String(value);
    }

    function providerIsOpen(id) {
        return id === "codex" ? codexWindowOpen : id === "antigravity" ? antigravityWindowOpen
            : apiDisplayRules[id.slice(4)] !== false;
    }

    function applyApiDisplayRules() {
        const hidden = providers.filter(provider => provider.id.startsWith("api:") && !providerIsOpen(provider.id));
        const requests = Object.assign({}, lastRequests);
        const cooldowns = Object.assign({}, manualCooldowns);
        if (apiQuota.active && apiQuota.ids.some(id => !providerIsOpen(id))) {
            apiQuota.cancel();
            for (const id of apiQuota.ids)
                delete requests[id];
        }
        for (const {id} of hidden) {
            delete requests[id];
            delete cooldowns[id];
        }
        lastRequests = requests;
        manualCooldowns = cooldowns;
        providers = providers.map(provider => provider.id.startsWith("api:") && !providerIsOpen(provider.id)
            ? {id: provider.id, name: provider.name, rows: [], timestamp: 0} : provider);
    }

    function refreshMinutes(id) {
        return Backend.refreshMinutes(id === "codex" ? settings.codexRefreshMinutes
            : id === "antigravity" ? settings.antigravityRefreshMinutes : apiRefreshRules[id.slice(4)]);
    }

    function command(script, args) {
        // Plasma identifies requests by their full command line.
        requestCounter++;
        return Backend.command(Qt.resolvedUrl("../code/" + script),
            [...args, "--request-id", Plasmoid.id + "-" + Date.now() + "-" + requestCounter]);
    }

    function quotaRequest(id) {
        return id === "codex" ? codexQuota : id === "antigravity" ? antigravityQuota : apiQuota;
    }

    function refresh(request, ids, manual = false) {
        const args = ids.length ? ["--active", JSON.stringify(ids)] : ["--list-only"];
        const requests = Object.assign({}, lastRequests);
        const now = Date.now();
        for (const id of ids)
            requests[id] = now;
        lastRequests = requests;
        request.ids = ids;
        request.manual = manual;
        request.start(command("quotas.py", args));
    }

    function autoRefreshAt(id) {
        const request = quotaRequest(id);
        if (!providerIsOpen(id) || request.active || (request === apiQuota && needsProviderList))
            return Infinity;
        const delay = id === "antigravity" && antigravityStarting && antigravityRetryIndex > 0
            ? antigravityRetryDelays[antigravityRetryIndex - 1] : refreshMinutes(id) * 60000;
        return Math.max((lastRequests[id] || 0) + delay, manualCooldowns[id] || 0);
    }

    function refreshIfDue() {
        const now = Date.now();
        const expired = Object.keys(manualCooldowns).filter(id => manualCooldowns[id] <= now);
        if (expired.length) {
            const cooldowns = Object.assign({}, manualCooldowns);
            for (const id of expired)
                delete cooldowns[id];
            manualCooldowns = cooldowns;
        }
        if (needsProviderList && !apiQuota.active) {
            refresh(apiQuota, []);
            needsProviderList = false;
        }
        const apiIds = [];
        for (const {id} of automaticProviders) {
            if (autoRefreshAt(id) > now)
                continue;
            if (id === "codex" || id === "antigravity")
                refresh(quotaRequest(id), [id]);
            else
                apiIds.push(id);
        }
        if (apiIds.length)
            refresh(apiQuota, apiIds);
    }

    function requestManualRefresh(id) {
        const request = quotaRequest(id);
        if (!providerIsOpen(id) || request.active || manualCooldowns[id])
            return;
        if (id === "antigravity")
            antigravityStarting = false;
        manualCooldowns = Object.assign({}, manualCooldowns, {[id]: Date.now() + 3000});
        if (id === "codex" && refreshMinutes(id) < 0)
            readSessionUsage(id);
        refresh(request, [id], true);
    }

    function applySnapshot(result, ids, manual = false) {
        if (!ids.length) {
            globalError = labels[result.configError] || "";
            if (result.configError)
                listRetry.restart();
            else {
                providers = providers.filter(provider => !provider.id.startsWith("api:")).concat(result.providers);
                const requests = Object.assign({}, lastRequests);
                for (const id of Object.keys(requests)) {
                    if (id.startsWith("api:"))
                        delete requests[id];
                }
                lastRequests = requests;
            }
            return;
        }
        if (antigravityStarting && antigravityWindowOpen && refreshMinutes("antigravity") > 0 && ids.includes("antigravity")) {
            const antigravity = result.providers.find(provider => provider.id === "antigravity");
            const waiting = !antigravity || ["antigravity_unavailable", "no_quota", "timeout"].includes(antigravity.error);
            if (waiting && antigravityRetryIndex < antigravityRetryDelays.length) {
                antigravityRetryIndex++;
                lastRequests = Object.assign({}, lastRequests, {antigravity: Date.now()});
                result.providers = result.providers.filter(provider => provider.id !== "antigravity");
            } else {
                antigravityStarting = false;
            }
        }
        const readings = Object.create(null);
        const results = new Map(result.providers.map(provider => [provider.id, provider]));
        for (const previous of providers) {
            previous.rows.forEach((metric, index) => {
                if (metric.remaining !== null)
                    readings[metricKey(previous, metric, index)] = metric.remaining;
            });
        }
        previousReadings = readings;
        providers = providers.map(previous => {
            const provider = results.get(previous.id);
            if (!provider || !providerIsOpen(previous.id))
                return previous;
            if (["inactive", "unauthorized", "codex_login"].includes(provider.error))
                return provider;
            if (provider.error && previous.rows.length)
                return Object.assign({}, provider, {rows: previous.rows, timestamp: previous.timestamp, stale: true});
            return provider;
        });
        if (ids.some(id => id.startsWith("api:")))
            globalError = labels[result.configError] || "";
        if (manual && ids.includes("antigravity") && antigravitySignedIn && refreshMinutes("antigravity") < 0)
            readSessionUsage("antigravity");
    }

    // A failed provider-list read is retried once after a pause instead of waiting for a restart.
    Timer {
        id: listRetry
        interval: 30000
        onTriggered: root.needsProviderList = true
    }

    function markUnavailable(ids) {
        if (ids.length) {
            applySnapshot({providers: providers.filter(provider => ids.includes(provider.id))
                .map(provider => ({id: provider.id, name: provider.name, rows: [], timestamp: 0, error: "timeout"}))}, ids);
        } else {
            globalError = tr("Could not load providers", "暂时无法读取服务商配置");
            listRetry.restart();
        }
    }

    function rowLabel(metric) {
        let label = metric.labelKey ? labels[metric.label] : metric.label;
        if (metric.quotaGroup)
            label = label.replace(/\s+(?:Limit(?:\s+Remaining)?|Remaining)$/i, "");
        if (metric.minutes > 0) {
            if (metric.minutes % 1440 === 0)
                label = (metric.minutes / 1440) + tr(" d", " 天");
            else if (metric.minutes % 60 === 0)
                label = (metric.minutes / 60) + tr(" h", " 小时");
            else
                label = metric.minutes + tr(" min", " 分钟");
            label += tr(" window", "窗口");
        }
        return metric.bucket ? metric.bucket + " · " + label : label;
    }

    function metricKey(provider, metric, index) {
        return JSON.stringify([provider.id, metric.quotaGroup || metric.bucket || "", metric.label, index]);
    }

    function gaugeValue(metric) {
        return showUsed ? 100 - metric.remaining : metric.remaining;
    }

    function formatPercent(value) {
        return Number(value).toLocaleString(Qt.locale(), "f", Number.isInteger(value) ? 0 : 1) + "%";
    }

    function resetTimeText(reset) {
        if (reset === null)
            return tr("No reset information", "无重置信息");
        if (settings.resetDisplay !== 1) {
            const date = new Date(reset * 1000);
            const today = date.toDateString() === new Date(resetClock).toDateString();
            return tr("Resets ", "重置于 ") + Qt.formatDateTime(date, today ? "HH:mm" : "MM-dd HH:mm");
        }
        const seconds = Math.ceil((reset * 1000 - resetClock) / 1000);
        if (seconds <= 0)
            return tr("Reset time reached", "重置时间已到");
        const days = Math.floor(seconds / 86400);
        const hours = Math.floor(seconds / 3600) % 24;
        const minutes = Math.floor(seconds / 60) % 60;
        const duration = days ? days + "d " + hours + "h"
            : hours ? hours + "h " + minutes + "m"
            : minutes ? minutes + "m " + seconds % 60 + "s" : seconds + "s";
        return chinese ? duration + "后重置" : "Resets in " + duration;
    }

    function resetLines(rows) {
        const groups = new Map();
        for (const metric of rows) {
            if (metric.reset === null || metric.remaining !== null)
                continue;
            const time = resetTimeText(metric.reset);
            const titles = groups.get(time) || [];
            titles.push(metric.quotaGroup && metric.quotaGroup !== metric.label
                ? metric.quotaGroup + " · " + rowLabel(metric) : rowLabel(metric));
            groups.set(time, titles);
        }
        return Array.from(groups, ([time, titles]) => (groups.size > 1 ? titles.join(" / ") + " · " : "")
            + time);
    }

    function metricGroups(rows) {
        const groups = [];
        const named = new Map();
        rows.forEach((metric, index) => {
            const name = metric.quotaGroup || "";
            if (name && named.has(name)) {
                named.get(name).indexes.push(index);
            } else {
                const group = {name: name, indexes: [index]};
                if (name)
                    named.set(name, group);
                groups.push(group);
            }
        });
        return groups;
    }

    function rowValue(metric) {
        if (metric.valueKey)
            return labels[metric.valueKey];
        if (metric.remaining !== null) {
            const value = gaugeValue(metric);
            return formatPercent(value);
        }
        if (metric.value)
            return metric.value;
        return "—";
    }

    function balanceValue(metric) {
        const amount = Number(metric.balance);
        const symbol = settings.balanceCurrency === 1 ? "$" : "¥";
        return (amount <= -0.005 ? "−" : "") + symbol + Math.abs(amount).toLocaleString(Qt.locale(), "f", 2);
    }

    function readProviderOrder(raw) {
        try {
            const order = JSON.parse(raw);
            return Array.isArray(order) ? order : [];
        } catch (error) {
            return [];
        }
    }

    function moveProvider(sourceId, targetId) {
        const visibleIds = orderedProviders.map(provider => provider.id);
        const sourceIndex = visibleIds.indexOf(sourceId);
        const targetIndex = visibleIds.indexOf(targetId);
        if (sourceIndex < 0 || targetIndex < 0 || sourceIndex === targetIndex)
            return;
        const visible = new Set(visibleIds);
        const stored = [...new Set(readProviderOrder(settings.providerOrder).concat(visibleIds))];
        visibleIds.splice(targetIndex, 0, visibleIds.splice(sourceIndex, 1)[0]);
        let index = 0;
        settings.providerOrder = JSON.stringify(stored.map(id => visible.has(id) ? visibleIds[index++] : id));
    }

    onCodexWindowOpenChanged: {
        codexHudRetry.stop();
        codexHudSync.retries = 0;
        if (codexWindowOpen)
            appLauncher.codexLaunchError = "";
        else {
            codexHudSync.pendingUsage = null;
            codexHudSync.cancel();
        }
        updateWindowProvider("codex", codexWindowOpen);
    }
    onCodexWindowTitleChanged: {
        if (codexWindowOpen && codexWindowTitle && refreshMinutes("codex") > 0
            && (sessionBarVisible || settings.codexShowHud)) {
            if (sessionIdleCounts.codex !== 0)
                sessionIdleCounts = Object.assign({}, sessionIdleCounts, {codex: 0});
            codexSession.cancel();
            readSessionUsage("codex");
        }
    }
    onAntigravitySignedInChanged: {
        if (!antigravitySignedIn)
            clearSessionUsage("antigravity");
    }
    onAntigravityWindowTitleChanged: {
        if (antigravitySignedIn && antigravityWindowTitle && refreshMinutes("antigravity") > 0
            && (sessionBarVisible || (settings.antigravityLiveTranslate && settings.antigravityShowHud))) {
            if (sessionIdleCounts.antigravity !== 0)
                sessionIdleCounts = Object.assign({}, sessionIdleCounts, {antigravity: 0});
            antigravitySession.cancel();
            readSessionUsage("antigravity");
        }
    }
    onAntigravityWindowOpenChanged: {
        antigravityRetryIndex = 0;
        antigravityStarting = antigravityWindowOpen;
        if (!antigravityWindowOpen) {
            antigravityI18nError = "";
            antigravityHudSync.pendingUsage = null;
            antigravityHudSync.cancel();
        } else if (settings.antigravityLiveTranslate && !antigravityI18n.active && !antigravityHudSync.active) {
            antigravityHudSync.start(command("antigravity_i18n.py", ["ensure", antigravityLang]));
        }
        checkAntigravityTranslationUpdate();
        updateWindowProvider("antigravity", antigravityWindowOpen);
    }

    function updateWindowProvider(id, open) {
        if (open) {
            providers = providers.concat({id, name: id === "codex" ? "Codex" : "Antigravity", rows: [], timestamp: 0});
        } else {
            quotaRequest(id).cancel();
            clearSessionUsage(id);
            const requests = Object.assign({}, lastRequests);
            delete requests[id];
            lastRequests = requests;
            const cooldowns = Object.assign({}, manualCooldowns);
            delete cooldowns[id];
            manualCooldowns = cooldowns;
            providers = providers.filter(provider => provider.id !== id);
        }
    }

    function scheduleRefresh() {
        refreshTimer.stop();
        if (Number.isFinite(nextRefresh)) {
            refreshTimer.interval = Math.max(1, nextRefresh - Date.now());
            refreshTimer.start();
        }
    }

    Connections {
        target: root
        function onNextRefreshChanged() { root.scheduleRefresh(); }
        function onApiDisplayRulesChanged() { root.applyApiDisplayRules(); }
    }
    Component.onCompleted: scheduleRefresh()

    Connections {
        target: root.settings
        function onApiRevisionChanged() {
            root.needsProviderList = true;
        }
        function onAntigravityRefreshMinutesChanged() {
            if (root.refreshMinutes("antigravity") < 0)
                root.antigravityStarting = false;
        }
        function onAntigravityAutoUpdateChanged() { root.checkAntigravityTranslationUpdate(); }
        function onAntigravityShowHudChanged() {
            if (!root.antigravityWindowOpen || !root.settings.antigravityLiveTranslate)
                return;
            antigravityHudSync.pendingUsage = null;
            antigravityHudSync.cancel();
            if (root.settings.antigravityShowHud) {
                if (root.sessionUsages.antigravity)
                    root.pushAntigravityHud(root.sessionUsages.antigravity);
            } else {
                antigravityHudSync.start(root.command("antigravity_i18n.py", ["hud", root.antigravityLang, "--usage", "null"]));
            }
        }
        function onCodexShowHudChanged() {
            if (!root.codexWindowOpen)
                return;
            codexHudSync.pendingUsage = null;
            codexHudSync.cancel();
            if (root.settings.codexShowHud) {
                if (root.sessionUsages.codex)
                    root.pushCodexHud(root.sessionUsages.codex);
            } else {
                codexHudSync.start(root.command("antigravity_i18n.py", ["codex-hud", "--usage", "null"]));
            }
        }
    }

    Timer {
        id: refreshTimer
        onTriggered: {
            root.refreshIfDue();
            root.scheduleRefresh();
        }
    }

    component QuotaRequest: ExecutableRequest {
        id: request
        property var ids: []
        property bool manual: false
        timeout: 36000
        onCompleted: result => {
            if (result === null)
                root.markUnavailable(request.ids);
            else
                root.applySnapshot(result, request.ids, request.manual);
        }
    }

    QuotaRequest { id: codexQuota }
    QuotaRequest { id: antigravityQuota }
    QuotaRequest { id: apiQuota }

    TaskManager.TasksModel {
        id: desktopTasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByActivity: false
        filterByVirtualDesktop: false
        filterByScreen: false
        filterMinimized: false

        function matchesApp(windowIndex, app) {
            if (!data(windowIndex, TaskManager.AbstractTasksModel.IsWindow))
                return false;
            const appId = String(data(windowIndex, TaskManager.AbstractTasksModel.AppId))
                .toLowerCase().replace(/\s+\(.*\)$/, "").replace(/\.desktop$/, "");
            return app === "codex" ? (appId === "chatgpt" || appId === "codex")
                : (appId === "antigravity" || appId === "antigravity-app");
        }

        function focusAppWindow(app) {
            for (let row = 0; row < count; row++) {
                const windowIndex = index(row, 0);
                if (!matchesApp(windowIndex, app))
                    continue;
                requestActivate(windowIndex);
                if (!data(windowIndex, TaskManager.AbstractTasksModel.IsMaximized))
                    requestToggleMaximized(windowIndex);
                return true;
            }
            return false;
        }

        function updateAppWindows() {
            let codex = false;
            let antigravity = false;
            let codexTitle = "";
            let antigravityTitle = "";
            for (let row = 0; row < count; row++) {
                const windowIndex = index(row, 0);
                if (!codex && matchesApp(windowIndex, "codex")) {
                    codex = true;
                    codexTitle = String(data(windowIndex, Qt.DisplayRole) || "");
                } else if (!antigravity && matchesApp(windowIndex, "antigravity")) {
                    antigravity = true;
                    antigravityTitle = String(data(windowIndex, Qt.DisplayRole) || "");
                }
                if (codex && antigravity)
                    break;
            }
            root.codexWindowOpen = codex;
            root.antigravityWindowOpen = antigravity;
            root.codexWindowTitle = codexTitle;
            root.antigravityWindowTitle = antigravityTitle;
        }

        onCountChanged: updateAppWindows()
        onDataChanged: (first, last, roles) => {
            if (!roles?.length || roles.includes(TaskManager.AbstractTasksModel.IsWindow)
                || roles.includes(TaskManager.AbstractTasksModel.AppId)
                || roles.includes(Qt.DisplayRole))
                updateAppWindows();
        }
        onModelReset: updateAppWindows()
        Component.onCompleted: updateAppWindows()
    }

    // The helper checks upstream at most once a day, so this can be called freely.
    function checkAntigravityTranslationUpdate() {
        if (antigravityWindowOpen && settings.antigravityLiveTranslate && settings.antigravityAutoUpdate
            && !antigravityOverlayUpdate.active)
            antigravityOverlayUpdate.start(command("antigravity_i18n.py", ["update", antigravityLang]));
    }

    ExecutableRequest {
        id: antigravityOverlayUpdate
        timeout: 90000
    }

    Timer {
        interval: 6 * 3600 * 1000
        repeat: true
        running: root.antigravityWindowOpen
        onTriggered: root.checkAntigravityTranslationUpdate()
    }

    property string antigravityI18nError: ""
    readonly property string antigravityLang: settings.antigravityLanguage === "en" ? "en" : "zh"

    ExecutableRequest {
        id: antigravityHudSync
        property var pendingUsage: null
        timeout: 12000
        onCompleted: {
            if (pendingUsage !== null) {
                const next = pendingUsage;
                pendingUsage = null;
                root.pushAntigravityHud(next);
            }
        }
    }

    function pushAntigravityHud(usage) {
        if (!antigravityWindowOpen || !settings.antigravityLiveTranslate || !settings.antigravityShowHud)
            return;
        if (antigravityI18n.active || antigravityHudSync.active) {
            antigravityHudSync.pendingUsage = usage ?? false;
            return;
        }
        antigravityHudSync.pendingUsage = null;
        const payload = usage === false || usage === null ? "null" : JSON.stringify(usage);
        antigravityHudSync.start(command("antigravity_i18n.py", ["hud", antigravityLang, "--usage", payload]));
    }

    ExecutableRequest {
        id: antigravityI18n
        timeout: 18000
        onCompleted: result => {
            if (!result) {
                root.antigravityI18nError = root.tr("Could not connect to Antigravity language helper", "无法连接 Antigravity 语言切换服务");
                return;
            }
            if (result.ok) {
                root.antigravityI18nError = "";
                if (antigravityHudSync.pendingUsage !== null) {
                    const next = antigravityHudSync.pendingUsage;
                    antigravityHudSync.pendingUsage = null;
                    root.pushAntigravityHud(next);
                }
                return;
            }
            if (result.error === "no_cdp" || result.error === "restart_needed") {
                root.antigravityI18nError = root.tr("Quit Antigravity and launch it from this widget to enable live language switching.",
                    "请先退出 Antigravity 并从小部件重新启动，以启用实时中英切换。");
            } else if (result.error === "antigravity_missing") {
                root.antigravityI18nError = root.tr("Antigravity executable not found", "未找到 Antigravity 可执行文件");
            } else {
                root.antigravityI18nError = root.tr("Could not switch Antigravity language", "无法切换 Antigravity 界面语言");
            }
        }
    }

    Timer {
        id: codexHudRetry
        interval: 1500
        onTriggered: {
            if (root.codexWindowOpen && root.settings.codexShowHud && root.sessionUsages.codex !== null)
                root.pushCodexHud(root.sessionUsages.codex);
        }
    }

    ExecutableRequest {
        id: codexHudSync
        property var pendingUsage: null
        property int retries: 0
        timeout: 12000
        onCompleted: result => {
            if (result?.ok) {
                retries = 0;
                codexHudRetry.stop();
            } else if (root.codexWindowOpen && root.settings.codexShowHud && root.sessionUsages.codex !== null && retries < 6) {
                retries++;
                codexHudRetry.restart();
            }
            if (pendingUsage !== null) {
                const next = pendingUsage;
                pendingUsage = null;
                root.pushCodexHud(next);
            }
        }
    }

    function pushCodexHud(usage) {
        if (!codexWindowOpen || !settings.codexShowHud)
            return;
        if (codexHudSync.active) {
            codexHudSync.pendingUsage = usage ?? false;
            return;
        }
        codexHudRetry.stop();
        codexHudSync.pendingUsage = null;
        const payload = usage === false || usage === null ? "null" : JSON.stringify(usage);
        codexHudSync.start(command("antigravity_i18n.py", ["codex-hud", "--usage", payload]));
    }

    Plasma5Support.DataSource {
        id: appLauncher
        readonly property string codexCommand: Backend.command(Qt.resolvedUrl("../code/launch_codex.py"),
            root.settings.codexShowHud ? ["--cdp-port", "19223"] : [])
        readonly property bool waitingForCodex: connectedSources.includes(codexCommand)
        readonly property string launchErrorText: root.tr("Could not open the desktop app", "无法打开桌面应用")
        property string codexLaunchError: ""
        engine: "executable"
        onNewData: (source, data) => {
            if (data["exit code"] === undefined)
                return;
            disconnectSource(source);
            if (source === codexCommand && Number(data["exit code"]) === 75)
                codexLaunchError = root.tr("Codex is still running in the background. Quit it from the system tray and try again.",
                    "Codex 仍在后台运行。请从系统托盘退出后重试。");
            else if (Number(data["exit code"]) !== 0)
                root.globalError = launchErrorText;
            else if (root.globalError === launchErrorText)
                root.globalError = "";
        }
    }

    ExecutableRequest {
        id: codexSession
        timeout: 6000
        onCompleted: result => root.applySession("codex", result)
    }
    ExecutableRequest {
        id: antigravitySession
        timeout: 6000
        onCompleted: result => root.applySession("antigravity", result)
    }

    function sessionRequest(id) {
        return id === "codex" ? codexSession : antigravitySession;
    }

    function readSessionUsage(id) {
        const request = sessionRequest(id);
        if (request.active || !providerIsOpen(id) || (id === "antigravity" && !antigravitySignedIn))
            return;
        const args = [id, "--poll", sessionRevisions[id]];
        if (id === "codex") {
            if (codexCursor)
                args.push("--cursor", codexCursor);
            if (codexWindowTitle)
                args.push("--title", codexWindowTitle);
        }
        request.start(command("session_usage.py", args));
    }

    function applySession(id, result) {
        if (!result || !providerIsOpen(id))
            return;
        if (result?.unchanged) {
            const nextIdle = Math.min(10, (sessionIdleCounts[id] || 0) + 1);
            if (nextIdle !== sessionIdleCounts[id])
                sessionIdleCounts = Object.assign({}, sessionIdleCounts, {[id]: nextIdle});
            return;
        }
        if (sessionIdleCounts[id] !== 0)
            sessionIdleCounts = Object.assign({}, sessionIdleCounts, {[id]: 0});
        if (id === "codex" && result)
            codexCursor = result.cursor || "";
        const revision = result?.revision || "";
        if (revision !== sessionRevisions[id])
            sessionRevisions = Object.assign({}, sessionRevisions, {[id]: revision});
        const usage = result?.usage ?? null;
        if (JSON.stringify(usage) !== JSON.stringify(sessionUsages[id])) {
            sessionUsages = Object.assign({}, sessionUsages, {[id]: usage});
            if (id === "antigravity")
                pushAntigravityHud(usage);
            else if (id === "codex")
                pushCodexHud(usage);
        }
    }

    function clearSessionUsage(id) {
        sessionRequest(id).cancel();
        if (id === "codex")
            codexCursor = "";
        if (sessionIdleCounts[id] !== 0)
            sessionIdleCounts = Object.assign({}, sessionIdleCounts, {[id]: 0});
        if (sessionRevisions[id])
            sessionRevisions = Object.assign({}, sessionRevisions, {[id]: ""});
        if (sessionUsages[id] !== null)
            sessionUsages = Object.assign({}, sessionUsages, {[id]: null});
    }

    component SessionPoller: Timer {
        id: poller
        required property string providerId
        required property int seconds
        readonly property int idleCount: root.sessionIdleCounts[providerId] || 0
        readonly property int effectiveSeconds: !root.sessionUsages[providerId]
            ? Math.max(seconds, 10)
            : idleCount >= 10 ? Math.max(seconds, 15)
            : idleCount >= 5 ? Math.max(seconds, 5) : seconds
        interval: effectiveSeconds * 1000
        triggeredOnStart: true
        repeat: true
        onRunningChanged: {
            if (!running)
                root.sessionRequest(providerId).cancel();
        }
        onTriggered: if (running) root.readSessionUsage(poller.providerId)
    }

    SessionPoller {
        providerId: "antigravity"
        seconds: root.settings.antigravitySessionSeconds
        running: root.antigravitySignedIn && root.refreshMinutes("antigravity") > 0
            && (root.sessionBarVisible || (root.settings.antigravityLiveTranslate && root.settings.antigravityShowHud))
    }

    SessionPoller {
        providerId: "codex"
        seconds: root.settings.codexSessionSeconds
        running: root.codexWindowOpen && root.refreshMinutes("codex") > 0
            && (root.sessionBarVisible || root.settings.codexShowHud)
    }

    component CardSurface: Kirigami.ShadowedRectangle {
        id: surface
        property bool hasFill: true
        readonly property bool frosted: hasFill && root.cardFrosted
        color: hasFill && !frosted ? Qt.alpha(root.cardTint, root.cardOpacity) : "transparent"

        Loader {
            anchors.fill: parent
            active: visible && surface.frosted && root.cardOpacity > 0
            sourceComponent: GlassSurface {
                strength: root.cardOpacity
                wallpaper: root.settings.panelBackgroundEffect === 1 ? root.wallpaper : null
                backdropOpacity: 1 - root.panelOpacity
            }
        }
    }

    compactRepresentation: PlasmaComponents.ToolButton {
        icon.name: "view-statistics"
        text: root.titleText
        display: PlasmaComponents.ToolButton.IconOnly
        onClicked: root.expanded = !root.expanded
    }

    component SessionBadge: PlasmaComponents.ToolButton {
        id: badge
        required property string applicationName
        required property real detailWidth
        required property var usage
        readonly property string title: usage?.title || root.tr("Untitled session", "未命名会话")
        readonly property string detailTitle: applicationName + root.tr(" session tokens", " 会话 Token")
        readonly property string contextText: usage ? root.compactTokens(usage.context) + "/"
            + (usage.capacity ? (usage.estimatedCapacity ? "~" : "") + root.compactTokens(usage.capacity) : "—") : ""
        readonly property bool hasCapacity: usage !== null && usage.capacity > 0
        readonly property real contextFraction: hasCapacity ? usage.context / usage.capacity : 0
        readonly property string contextPercent: hasCapacity
            ? (usage.estimatedCapacity ? "~" : "") + root.formatPercent(Math.round(contextFraction * 100)) : "—"
        readonly property string rateText: usage && usage.rate !== null
            ? (usage.estimatedRate ? "~" : "") + Number(usage.rate.toFixed(1)) + " tok/s" : "— tok/s"
        readonly property string cacheText: usage && usage.cacheHit !== null
            ? root.formatPercent(Number((usage.cacheHit * 100).toFixed(1))) : "—"
        readonly property string totalText: usage ? root.compactTokens(usage.total) + " tok" : "—"
        readonly property string progressText: {
            if (!usage)
                return "";
            const parts = [];
            if (usage.turns > 0)
                parts.push(usage.turns + root.tr(" turns", " 轮"));
            if (usage.steps > 0)
                parts.push(usage.steps + root.tr(" steps", " 步"));
            return parts.join(" ");
        }
        readonly property string leftMetricText: (progressText ? progressText + " · " : "") + rateText
        readonly property string rightMetricText: totalText + " · " + root.tr("Cache ", "缓存命中 ") + cacheText
        readonly property var detailRows: usage ? [
            ...(progressText ? [[root.tr("Progress", "对话进度"), progressText]] : []),
            [root.tr("Context", "上下文"), contextText + " tok"],
            [root.tr("Output rate", "输出速率"), rateText],
            [root.tr("Cache hit", "缓存命中"), cacheText],
            [root.tr("Total tokens", "累计 Token"), root.compactTokens(usage.total)],
            [root.tr("Uncached input", "未缓存输入"), root.compactTokens(usage.rawInput)],
            [root.tr("Cache read", "缓存读取"), root.compactTokens(usage.cacheRead)],
            [root.tr("Cache write", "缓存写入"), root.compactTokens(usage.cacheWrite)],
            [root.tr("Output", "输出"), root.compactTokens(usage.output)]
        ] : []

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.maximumWidth: implicitWidth
        visible: usage !== null
        text: applicationName + " · " + title
        padding: Kirigami.Units.smallSpacing
        hoverEnabled: true
        background: Rectangle {
            color: Qt.alpha(root.panelForeground, badge.hovered ? 0.14 : 0.08)
            radius: Kirigami.Units.smallSpacing * 2
        }
        contentItem: ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            PlasmaComponents.Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: badge.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: root.panelForeground
                font.bold: true
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    source: "chronometer"
                    Layout.preferredWidth: 13
                    Layout.preferredHeight: 13
                    color: root.panelForeground
                    isMask: true
                    opacity: 0.78
                }
                PlasmaComponents.Label {
                    text: badge.leftMetricText
                    color: root.panelForeground
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    elide: Text.ElideRight
                    Layout.minimumWidth: 0
                }

                Kirigami.Icon {
                    Layout.leftMargin: Kirigami.Units.smallSpacing / 2
                    source: "server-database"
                    Layout.preferredWidth: 13
                    Layout.preferredHeight: 13
                    color: root.panelForeground
                    isMask: true
                    opacity: 0.78
                }
                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: badge.rightMetricText
                    color: root.panelForeground
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    elide: Text.ElideRight
                }

                Canvas {
                    id: contextRing
                    visible: badge.hasCapacity
                    Layout.preferredWidth: 15
                    Layout.preferredHeight: 15
                    property real progress: Math.max(0, Math.min(1, badge.contextFraction))
                    property color ringColor: root.progressColor
                    property color trackColor: Qt.alpha(root.panelForeground, 0.22)

                    Behavior on progress {
                        NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                    }
                    onProgressChanged: requestPaint()
                    onRingColorChanged: requestPaint()
                    onTrackColorChanged: requestPaint()
                    onAvailableChanged: if (available) requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2;
                        const cy = height / 2;
                        const r = Math.min(width, height) / 2 - 2;
                        ctx.lineWidth = 2.2;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = trackColor;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, 2 * Math.PI);
                        ctx.stroke();
                        if (progress > 0) {
                            ctx.strokeStyle = ringColor;
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * progress);
                            ctx.stroke();
                        }
                    }
                }

                PlasmaComponents.Label {
                    text: badge.contextPercent
                    color: root.progressColor
                    font.bold: true
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
            }
        }
        QuotaToolTip {
            id: detailToolTip
            parent: badge
            x: 0
            width: badge.detailWidth
            text: badge.detailTitle
            visible: badge.hovered && badge.visible
            contentItem: ColumnLayout {
                PlasmaComponents.Label {
                    color: detailToolTip.foreground
                    Layout.fillWidth: true
                    font.bold: true
                    text: badge.detailTitle
                }
                PlasmaComponents.Label {
                    color: detailToolTip.foreground
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: badge.title
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: badge.detailRows
                    RowLayout {
                        id: detailLine
                        required property var modelData
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            color: detailToolTip.foreground
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            wrapMode: Text.Wrap
                            text: detailLine.modelData[0]
                        }
                        PlasmaComponents.Label {
                            color: detailToolTip.foreground
                            text: detailLine.modelData[1]
                        }
                    }
                }
            }
        }
    }

    fullRepresentation: Rectangle {
        id: panel
        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.minimumHeight: Kirigami.Units.gridUnit * 9
        Layout.preferredWidth: Kirigami.Units.gridUnit * (root.horizontalCards ? 33 : 19)
        Layout.preferredHeight: Kirigami.Units.gridUnit * 21
        color: root.panelFrosted ? "transparent" : Qt.alpha(root.panelTint, root.panelOpacity)
        radius: Kirigami.Units.cornerRadius

        Loader {
            anchors.fill: parent
            active: visible && root.panelFrosted && root.panelOpacity > 0
            sourceComponent: GlassSurface {
                strength: root.panelOpacity
                wallpaper: root.wallpaper
            }
        }

        function scheduleResetText() {
            resetTextTimer.stop();
            if (!visible)
                return;

            root.resetClock = Date.now();
            const resets = [];
            for (const provider of root.visibleProviders) {
                for (const metric of provider.rows) {
                    if (metric.reset !== null)
                        resets.push(metric.reset);
                }
            }
            if (!resets.length)
                return;

            let delay = Infinity;
            if (root.settings.resetDisplay !== 1) {
                const now = new Date(root.resetClock);
                const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
                delay = midnight.getTime() - root.resetClock;
            } else {
                for (const reset of resets) {
                    const remaining = reset * 1000 - root.resetClock;
                    if (remaining <= 0)
                        continue;
                    const seconds = Math.ceil(remaining / 1000);
                    const unit = seconds >= 86400 ? 3600 : seconds >= 3600 ? 60 : 1;
                    // The label changes when its rounded seconds fall below this unit boundary.
                    const boundary = Math.floor(seconds / unit) * unit - 1;
                    delay = Math.min(delay, remaining - boundary * 1000);
                }
            }
            if (Number.isFinite(delay)) {
                resetTextTimer.interval = Math.ceil(delay);
                resetTextTimer.start();
            }
        }

        Component.onCompleted: scheduleResetText()
        onVisibleChanged: scheduleResetText()

        Connections {
            target: root
            function onVisibleProvidersChanged() { panel.scheduleResetText(); }
        }

        Connections {
            target: root.settings
            function onResetDisplayChanged() { panel.scheduleResetText(); }
        }

        Timer {
            id: resetTextTimer
            onTriggered: panel.scheduleResetText()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 2
                    text: root.titleText
                    color: root.panelForeground
                }
                PlasmaComponents.BusyIndicator {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    running: root.refreshing || appLauncher.waitingForCodex || antigravityI18n.active
                    visible: running
                }
                PlasmaComponents.ToolButton {
                    icon.name: "chatgpt"
                    text: root.codexWindowOpen ? root.tr("Restore & maximize Codex", "恢复并最大化 Codex") : root.tr("Open Codex", "打开 Codex")
                    display: PlasmaComponents.ToolButton.IconOnly
                    enabled: !appLauncher.waitingForCodex
                    onClicked: {
                        appLauncher.codexLaunchError = "";
                        if (!desktopTasks.focusAppWindow("codex"))
                            appLauncher.connectSource(appLauncher.codexCommand);
                    }
                    QuotaToolTip {
                        text: appLauncher.codexLaunchError || parent.text
                        visible: parent.hovered
                    }
                }
                PlasmaComponents.ToolButton {
                    icon.name: "antigravity"
                    text: root.antigravityWindowOpen ? root.tr("Restore & maximize Antigravity", "恢复并最大化 Antigravity") : root.tr("Open Antigravity", "打开 Antigravity")
                    display: PlasmaComponents.ToolButton.IconOnly
                    enabled: !antigravityI18n.active
                    onClicked: {
                        root.antigravityI18nError = "";
                        if (desktopTasks.focusAppWindow("antigravity"))
                            return;
                        if (root.settings.antigravityLiveTranslate)
                            antigravityI18n.start(root.command("antigravity_i18n.py", ["launch", root.antigravityLang]));
                        else
                            appLauncher.connectSource("/usr/bin/kstart --application antigravity");
                    }
                    QuotaToolTip {
                        text: root.antigravityI18nError || parent.text
                        visible: parent.hovered
                    }
                }
                PlasmaComponents.ToolButton {
                    icon.name: "configure"
                    icon.color: root.panelForeground
                    text: root.tr("Settings", "设置")
                    display: PlasmaComponents.ToolButton.IconOnly
                    onClicked: Plasmoid.internalAction("configure").trigger()
                    QuotaToolTip {
                        text: parent.text
                        visible: parent.hovered
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing
                Layout.preferredHeight: 1
                color: Qt.alpha(root.panelForeground, 0.2)
            }

            PlasmaComponents.TabBar {
                id: providerTabs
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing
                visible: root.tabsMode && root.orderedProviders.length > 0
                clip: true
                spacing: Kirigami.Units.smallSpacing
                function syncCurrentIndex() {
                    currentIndex = root.orderedProviders.length ? root.selectedProviderIndex : -1;
                }
                onCountChanged: syncCurrentIndex()
                Component.onCompleted: syncCurrentIndex()

                Connections {
                    target: root
                    function onSelectedProviderIndexChanged() { providerTabs.syncCurrentIndex(); }
                    function onOrderedProviderIdsChanged() { providerTabs.syncCurrentIndex(); }
                }

                Repeater {
                    model: root.orderedProviderIds

                    PlasmaComponents.TabButton {
                        id: providerTab
                        required property string modelData
                        readonly property string providerName: root.providersById.get(modelData)?.name ?? ""
                        width: Math.min(implicitWidth, panel.width - 4 * Kirigami.Units.smallSpacing)
                        padding: Kirigami.Units.smallSpacing
                        text: providerName.replace(/&/g, "&&")
                        Accessible.name: providerName
                        contentItem: PlasmaComponents.Label {
                            text: providerTab.providerName
                            color: providerTab.checked || providerTab.hovered ? root.panelInk : root.panelForeground
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.bold: providerTab.checked
                        }
                        background: Rectangle {
                            radius: Kirigami.Units.cornerRadius
                            color: providerTab.checked ? "#e9eef5" : providerTab.hovered ? "#f3f4f6" : "transparent"
                            border.color: providerTab.activeFocus ? systemColors.progressAccent : "transparent"
                        }
                        QuotaToolTip {
                            text: parent.providerName
                            visible: parent.hovered && parent.implicitWidth > parent.width
                        }
                        onClicked: root.selectedProviderId = modelData
                    }
                }
            }

            PlasmaComponents.ScrollView {
                id: scroller
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: scroller.contentWidth
                    spacing: Kirigami.Units.smallSpacing

                    Item { Layout.preferredHeight: Kirigami.Units.smallSpacing / 2 }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        Layout.margins: Kirigami.Units.smallSpacing
                        visible: root.globalError.length > 0 || root.orderedProviders.length === 0
                        text: root.globalError || (root.refreshing ? root.tr("Loading providers…", "正在读取服务商…") : root.tr("Open Codex or Antigravity, or add an API provider in settings.", "打开 Codex 或 Antigravity，或在设置中添加 API 服务商。"))
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: root.panelForeground
                    }

                    GridLayout {
                        id: cards
                        Layout.fillWidth: true
                        readonly property real minimumCardWidth: Kirigami.Units.gridUnit * 8
                        readonly property int compactCardCount: root.visibleProviders.filter(provider => !needsFullRow(provider)).length
                        columns: root.horizontalCards ? Math.max(1, Math.min(compactCardCount,
                            Math.floor((scroller.availableWidth + columnSpacing) / (minimumCardWidth + columnSpacing)))) : 1
                        uniformCellWidths: true
                        columnSpacing: Kirigami.Units.smallSpacing
                        rowSpacing: Kirigami.Units.smallSpacing
                        property string draggingId: ""
                        property string targetId: ""
                        property point pointerInViewport: Qt.point(0, 0)
                        property point pressOffset: Qt.point(0, 0)
                        property point pointerInGrid: Qt.point(0, 0)
                        property bool settling: false
                        readonly property var cardSlots: {
                            const slots = [];
                            let row = 0;
                            let column = 0;
                            for (const provider of root.visibleProviders) {
                                if (needsFullRow(provider)) {
                                    if (column > 0)
                                        row++;
                                    slots.push({row: row++, column: 0, span: columns});
                                    column = 0;
                                } else {
                                    slots.push({row: row, column: column++, span: 1});
                                    if (column === columns) {
                                        column = 0;
                                        row++;
                                    }
                                }
                            }
                            for (let index = 0; index < slots.length; index++) {
                                const slot = slots[index];
                                if (slot.column === 0 && (index === slots.length - 1 || slots[index + 1].row !== slot.row))
                                    slot.span = columns;
                            }
                            return slots;
                        }
                        readonly property var previewOrder: {
                            const ids = root.visibleProviders.map(provider => provider.id);
                            const from = ids.indexOf(draggingId);
                            const to = ids.indexOf(targetId);
                            if (from >= 0 && to >= 0 && from !== to)
                                ids.splice(to, 0, ids.splice(from, 1)[0]);
                            return ids;
                        }

                        function needsFullRow(provider) {
                            return provider.rows.some(metric => metric.quotaGroup)
                                || ((provider.id === "antigravity" || provider.id === "codex")
                                    && provider.rows.filter(metric => metric.remaining !== null).length > 1);
                        }

                        function resetDrag() {
                            settleTimer.stop();
                            draggingId = "";
                            targetId = "";
                            settling = false;
                        }

                        function updateTarget() {
                            const point = mapFromItem(scroller, pointerInViewport);
                            pointerInGrid = point;
                            let closest = Infinity;
                            for (let index = 0; index < cardRepeater.count; index++) {
                                const item = cardRepeater.itemAt(index);
                                if (!item)
                                    continue;
                                const dx = Math.max(item.x - point.x, 0, point.x - item.x - item.width);
                                const dy = Math.max(item.y - point.y, 0, point.y - item.y - item.height);
                                const distance = dx * dx + dy * dy;
                                if (distance < closest) {
                                    closest = distance;
                                    targetId = item.provider.id;
                                }
                            }
                        }

                        Timer {
                            running: cards.draggingId.length > 0 && !cards.settling
                            repeat: true
                            interval: 30
                            onTriggered: {
                                const viewport = scroller.contentItem as Flickable;
                                const coordinate = cards.pointerInViewport.y;
                                const extent = viewport.height;
                                const step = coordinate < 24 ? -12 : coordinate > extent - 24 ? 12 : 0;
                                if (!step)
                                    return;
                                viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, viewport.contentY + step));
                                cards.updateTarget();
                            }
                        }

                        Timer {
                            id: settleTimer
                            interval: 170
                            onTriggered: {
                                const sourceId = cards.draggingId;
                                const targetId = cards.targetId;
                                cards.resetDrag();
                                root.moveProvider(sourceId, targetId);
                            }
                        }

                        Repeater {
                            id: cardRepeater
                            model: root.visibleProviderIds

                            delegate: CardSurface {
                                id: card
                                required property string modelData
                                required property int index
                                readonly property var provider: root.providersById.get(modelData)
                                    ?? {id: modelData, name: "", rows: [], timestamp: 0}
                                readonly property var request: root.quotaRequest(provider.id)
                                readonly property var quotaRows: provider.rows.filter(metric => !metric.usage24h)
                                readonly property var usageRows: provider.rows.filter(metric => metric.usage24h)
                                readonly property bool floating: cards.draggingId === provider.id
                                readonly property int previewIndex: cards.previewOrder.indexOf(provider.id)
                                readonly property Item previewSlot: previewIndex >= 0 && previewIndex < cardRepeater.count
                                    ? cardRepeater.itemAt(previewIndex) : null
                                Layout.fillWidth: true
                                Layout.row: cards.cardSlots[index]?.row ?? 0
                                Layout.column: cards.cardSlots[index]?.column ?? 0
                                Layout.columnSpan: cards.cardSlots[index]?.span ?? 1
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: cards.minimumCardWidth
                                Layout.alignment: Qt.AlignTop
                                Layout.leftMargin: Kirigami.Units.smallSpacing
                                Layout.rightMargin: Kirigami.Units.smallSpacing
                                implicitHeight: details.implicitHeight + 2 * Kirigami.Units.smallSpacing + 4
                                radius: Kirigami.Units.smallSpacing * 2
                                border.width: floating || !frosted ? 1 : 0
                                border.color: floating ? systemColors.progressAccent : frosted ? "transparent" : "#d7dce3"
                                shadow.size: frosted ? 0 : Kirigami.Units.smallSpacing * 2
                                shadow.yOffset: 2
                                shadow.color: Qt.rgba(0, 0, 0, floating ? 0.22 : 0.14)
                                z: floating ? 1 : 0
                                transform: Translate {
                                    x: card.floating && !cards.settling ? cards.pointerInGrid.x - cards.pressOffset.x - card.x
                                        : (card.previewSlot?.x ?? card.x) - card.x
                                    y: card.floating && !cards.settling ? cards.pointerInGrid.y - cards.pressOffset.y - card.y
                                        : (card.previewSlot?.y ?? card.y) - card.y
                                    Behavior on x {
                                        enabled: cards.draggingId.length > 0 && (!card.floating || cards.settling)
                                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on y {
                                        enabled: cards.draggingId.length > 0 && (!card.floating || cards.settling)
                                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                    }
                                }
                                Component.onDestruction: {
                                    if (cards.draggingId === provider.id)
                                        cards.resetDrag();
                                }

                                PlasmaComponents.ToolButton {
                                    id: grip
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: Kirigami.Units.smallSpacing + 2
                                    z: 1
                                    visible: !root.tabsMode && root.visibleProviders.length > 1 && (cardHover.hovered || hovered || card.floating)
                                    icon.name: "transform-move"
                                    icon.color: root.cardInk
                                    text: root.tr("Drag to reorder", "拖动排序")
                                    display: PlasmaComponents.ToolButton.IconOnly
                                    QuotaToolTip {
                                        text: parent.text
                                        visible: parent.hovered && !reorder.active
                                    }

                                    DragHandler {
                                        id: reorder
                                        target: null
                                        enabled: !cards.settling
                                        cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        onCentroidChanged: {
                                            if (active) {
                                                cards.pointerInViewport = scroller.mapFromItem(null, centroid.scenePosition);
                                                cards.updateTarget();
                                            }
                                        }
                                        onActiveChanged: {
                                            if (active) {
                                                cards.pointerInViewport = scroller.mapFromItem(null, centroid.scenePosition);
                                                const press = cards.mapFromItem(null, centroid.scenePressPosition);
                                                cards.pressOffset = Qt.point(press.x - card.x, press.y - card.y);
                                                cards.targetId = card.provider.id;
                                                cards.updateTarget();
                                                cards.draggingId = card.provider.id;
                                            }
                                        }
                                        onGrabChanged: transition => {
                                            if ((transition === PointerDevice.UngrabExclusive || transition === PointerDevice.CancelGrabExclusive) && cards.draggingId === card.provider.id) {
                                                if (transition === PointerDevice.CancelGrabExclusive) {
                                                    cards.resetDrag();
                                                } else {
                                                    cards.settling = true;
                                                    settleTimer.restart();
                                                }
                                            }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    id: details
                                    anchors.fill: parent
                                    anchors.margins: Kirigami.Units.smallSpacing + 2
                                    spacing: Kirigami.Units.smallSpacing

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumHeight: root.tabsMode ? 0 : Math.max(Kirigami.Units.gridUnit * 1.6, grip.implicitHeight)
                                        Layout.rightMargin: !root.tabsMode && root.visibleProviders.length > 1 ? grip.implicitWidth + Kirigami.Units.smallSpacing : 0

                                        PlasmaComponents.Label {
                                            visible: !root.tabsMode
                                            font.bold: true
                                            text: card.provider.name
                                            color: root.cardInk
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            Layout.minimumWidth: 0
                                        }
                                        Item { Layout.fillWidth: true; visible: root.tabsMode }
                                        PlasmaComponents.ToolButton {
                                            icon.name: "view-refresh"
                                            icon.color: root.cardInk
                                            text: root.tr("Refresh ", "刷新 ") + card.provider.name
                                            display: PlasmaComponents.ToolButton.IconOnly
                                            enabled: !card.request.active && !root.manualCooldowns[card.provider.id]
                                            onClicked: root.requestManualRefresh(card.provider.id)
                                            QuotaToolTip {
                                                text: parent.text
                                                visible: parent.hovered
                                            }
                                        }
                                        Item { Layout.fillWidth: true; visible: !root.tabsMode }
                                        PlasmaComponents.Label {
                                            visible: !!card.provider.stale
                                            color: root.cardInk
                                            text: root.tr("As of ", "上次 ") + Qt.formatDateTime(new Date(card.provider.timestamp * 1000), "MM-dd HH:mm")
                                            opacity: 0.75
                                        }
                                    }

                                    Rectangle {
                                        visible: !root.tabsMode
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: Qt.alpha(root.cardInk, 0.2)
                                    }

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        visible: !!card.provider.error
                                        color: root.cardInk
                                        text: root.labels[card.provider.error] || card.provider.error || ""
                                        textFormat: Text.PlainText
                                        wrapMode: Text.Wrap
                                        opacity: 0.78
                                    }

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        visible: !card.provider.error && !card.provider.rows.length
                                        color: root.cardInk
                                        text: card.request.active && card.request.ids.includes(card.provider.id)
                                            ? root.tr("Reading quotas…", "正在读取额度…")
                                            : root.refreshMinutes(card.provider.id) > 0 ? root.tr("Waiting for quota data", "等待额度数据")
                                            : root.tr("Click refresh to read quotas", "点击刷新查询额度")
                                        wrapMode: Text.Wrap
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        visible: card.provider.id !== "codex" && card.usageRows.length > 0
                                        spacing: Kirigami.Units.smallSpacing

                                        PlasmaComponents.Label {
                                            Layout.fillWidth: true
                                            color: root.cardInk
                                            font.bold: true
                                            text: root.tr("Usage · Last 24 hours", "用量 · 近 24 小时")
                                        }
                                        Repeater {
                                            model: card.usageRows

                                            RowLayout {
                                                id: usageLine
                                                required property var modelData
                                                Layout.fillWidth: true

                                                PlasmaComponents.Label {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    color: root.cardInk
                                                    text: root.rowLabel(usageLine.modelData)
                                                    wrapMode: Text.Wrap
                                                }
                                                PlasmaComponents.Label {
                                                    color: root.cardInk
                                                    horizontalAlignment: Text.AlignRight
                                                    text: root.rowValue(usageLine.modelData)
                                                }
                                            }
                                        }
                                    }

                                    GridLayout {
                                        id: metricsGrid
                                        visible: card.quotaRows.length > 0
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        uniformCellWidths: true
                                        columnSpacing: grouped ? Kirigami.Units.largeSpacing : Kirigami.Units.smallSpacing
                                        rowSpacing: grouped ? Kirigami.Units.largeSpacing : Kirigami.Units.smallSpacing
                                        readonly property int quotaCount: card.quotaRows.filter(metric => metric.remaining !== null).length
                                        readonly property bool accountQuota: card.provider.id === "codex" || card.provider.id === "antigravity"
                                        readonly property real metricPadding: Kirigami.Units.smallSpacing * 2
                                        readonly property bool modelList: card.provider.id === "antigravity" && !grouped
                                        readonly property real metricTextWidth: Kirigami.Units.gridUnit * (modelList ? 7.5 : 4.5)
                                        readonly property real minimumMetricWidth: (root.circularStyle
                                            ? root.settings.dialDiameter + metricTextWidth
                                            : Kirigami.Units.gridUnit * (modelList ? 10 : 7)) + 2 * metricPadding
                                        readonly property int columnsThatFit: Math.max(1, Math.floor((card.width - 2 * details.anchors.margins + columnSpacing) / (minimumMetricWidth + columnSpacing)))
                                        readonly property var groups: root.metricGroups(card.quotaRows)
                                        readonly property bool grouped: groups.some(group => group.name.length > 0)
                                        readonly property var positions: {
                                            const positions = [];
                                            let row = 0;
                                            groups.forEach(group => {
                                                if (group.name)
                                                    row++;
                                                group.indexes.forEach((index, column) => {
                                                    positions[index] = {row: row + Math.floor(column / columns), column: column % columns,
                                                        span: group.name ? 1 : columns};
                                                });
                                                row += Math.ceil(group.indexes.length / columns);
                                            });
                                            return positions;
                                        }
                                        columns: Math.min(columnsThatFit, grouped ? Math.max(1, ...groups.map(group => group.indexes.length))
                                            : accountQuota ? Math.max(1, quotaCount) : 1)

                                    Repeater {
                                        model: metricsGrid.grouped ? metricsGrid.groups : []

                                        RowLayout {
                                            id: groupHeader
                                            required property var modelData
                                            visible: !!modelData.name
                                            Layout.row: metricsGrid.positions[modelData.indexes[0]].row - (visible ? 1 : 0)
                                            Layout.column: 0
                                            Layout.columnSpan: metricsGrid.columns
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0

                                            PlasmaComponents.Label {
                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 0
                                                text: groupHeader.modelData.name
                                                color: root.cardInk
                                                textFormat: Text.PlainText
                                                font.bold: true
                                                wrapMode: Text.Wrap
                                            }
                                        }
                                    }

                                    Repeater {
                                        model: card.quotaRows

                                        delegate: CardSurface {
                                            id: metricItem
                                            required property var modelData
                                            required property int index
                                            readonly property var metric: modelData
                                            readonly property bool hasBalance: typeof metric.balance === "number"
                                            readonly property bool hasQuota: metric.remaining !== null
                                            readonly property bool quotaCard: hasQuota && !hasBalance
                                            readonly property bool apiMetric: card.provider.id.startsWith("api:")
                                            readonly property bool metricCard: quotaCard && !apiMetric
                                            readonly property real padding: metricCard || apiMetric ? metricsGrid.metricPadding : 0
                                            readonly property color ink: root.cardInk
                                            readonly property bool lowQuota: quotaCard && root.lowQuotaThreshold > 0 && metric.remaining < root.lowQuotaThreshold
                                            readonly property color fillColor: lowQuota ? root.dangerColor : root.progressColor
                                            readonly property int precedingQuotas: card.quotaRows.slice(0, index).filter(item => item.remaining !== null).length
                                            readonly property string key: root.metricKey(card.provider, metric, index)
                                            readonly property bool circular: hasQuota && root.circularStyle
                                            readonly property string title: root.rowLabel(metric)
                                            readonly property string resetText: root.resetTimeText(metric.reset)
                                            readonly property real targetPercent: hasQuota ? root.gaugeValue(metric) : 0
                                            property real displayedPercent: 0
                                            property bool ready: false
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            Layout.alignment: Qt.AlignBottom
                                            Layout.columnSpan: metricsGrid.grouped ? metricsGrid.positions[index].span : hasQuota ? 1 : metricsGrid.columns
                                            Layout.column: metricsGrid.grouped ? metricsGrid.positions[index].column : hasQuota ? precedingQuotas % metricsGrid.columns : 0
                                            Layout.row: metricsGrid.grouped ? metricsGrid.positions[index].row : hasQuota ? Math.floor(precedingQuotas / metricsGrid.columns)
                                                : Math.ceil(metricsGrid.quotaCount / metricsGrid.columns) + index - precedingQuotas
                                            implicitHeight: metricDetails.implicitHeight + 2 * padding
                                            hasFill: metricCard
                                            radius: Kirigami.Units.cornerRadius
                                            border.width: metricCard && !frosted ? 1 : 0
                                            border.color: "#e2e5ea"
                                            shadow.size: metricCard && !frosted ? Kirigami.Units.smallSpacing : 0
                                            shadow.yOffset: 1
                                            shadow.color: metricCard ? Qt.rgba(0, 0, 0, 0.10) : "transparent"

                                            Component.onCompleted: {
                                                const previous = root.previousReadings[key];
                                                displayedPercent = previous === undefined ? targetPercent : (root.showUsed ? 100 - previous : previous);
                                                ready = true;
                                                displayedPercent = targetPercent;
                                            }
                                            onTargetPercentChanged: if (ready) displayedPercent = targetPercent
                                            Behavior on displayedPercent {
                                                enabled: metricItem.ready
                                                NumberAnimation { duration: 380; easing.type: Easing.InOutCubic }
                                            }

                                            ColumnLayout {
                                                id: metricDetails
                                                anchors.fill: parent
                                                anchors.margins: metricItem.padding
                                                spacing: 2

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    visible: !metricItem.hasBalance
                                                    Layout.bottomMargin: metricItem.hasQuota ? Kirigami.Units.smallSpacing : 0
                                                    spacing: Kirigami.Units.smallSpacing

                                                    QuotaGraphic {
                                                        id: dial
                                                        visible: metricItem.circular
                                                        Layout.preferredWidth: root.settings.dialDiameter
                                                        Layout.preferredHeight: root.settings.dialDiameter
                                                        style: root.quotaStyle
                                                        ringThickness: root.settings.ringThickness
                                                        percent: metricItem.displayedPercent
                                                        accent: metricItem.fillColor
                                                        foreground: metricItem.ink
                                                        clockwise: root.settings.ringDirection === 0
                                                        Accessible.name: metricItem.title + " " + root.measureLabel + " " + root.rowValue(metricItem.metric)

                                                        ColumnLayout {
                                                            anchors.centerIn: parent
                                                            width: dial.width - 2 * dial.strokeWidth - Kirigami.Units.smallSpacing
                                                            spacing: 0

                                                            PlasmaComponents.Label {
                                                                Layout.fillWidth: true
                                                                Layout.minimumWidth: 0
                                                                horizontalAlignment: Text.AlignHCenter
                                                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                                minimumPointSize: 4
                                                                fontSizeMode: Text.HorizontalFit
                                                                text: root.measureLabel
                                                                color: metricItem.ink
                                                            }
                                                            PlasmaComponents.Label {
                                                                Layout.fillWidth: true
                                                                Layout.minimumWidth: 0
                                                                horizontalAlignment: Text.AlignHCenter
                                                                minimumPointSize: 4
                                                                fontSizeMode: Text.HorizontalFit
                                                                font.bold: true
                                                                text: root.formatPercent(Math.round(metricItem.displayedPercent))
                                                                color: dial.style === 1 && metricItem.lowQuota ? root.dangerColor : metricItem.ink
                                                            }
                                                        }
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        Layout.minimumWidth: 0
                                                        spacing: Kirigami.Units.smallSpacing

                                                        PlasmaComponents.Label {
                                                            Layout.fillWidth: true
                                                            text: metricItem.title
                                                            textFormat: Text.PlainText
                                                            wrapMode: Text.Wrap
                                                            horizontalAlignment: metricItem.circular ? Text.AlignRight : Text.AlignLeft
                                                            color: metricItem.ink
                                                        }
                                                        PlasmaComponents.Label {
                                                            Layout.fillWidth: true
                                                            visible: metricItem.circular
                                                            text: metricItem.resetText
                                                            wrapMode: Text.Wrap
                                                            horizontalAlignment: Text.AlignRight
                                                            color: metricItem.ink
                                                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                            opacity: 0.75
                                                        }
                                                    }

                                                    PlasmaComponents.Label {
                                                        Layout.fillWidth: true
                                                        Layout.minimumWidth: 0
                                                        Layout.alignment: Qt.AlignTop
                                                        visible: metricItem.hasQuota && !metricItem.circular
                                                        text: metricItem.resetText
                                                        wrapMode: Text.Wrap
                                                        horizontalAlignment: Text.AlignRight
                                                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                        color: metricItem.ink
                                                        opacity: 0.75
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    visible: !metricItem.hasBalance && metricItem.hasQuota && !metricItem.circular

                                                    PlasmaComponents.Label {
                                                        Layout.fillWidth: true
                                                        text: root.measureLabel
                                                        color: metricItem.ink
                                                    }
                                                    PlasmaComponents.Label {
                                                        font.bold: true
                                                        text: root.rowValue(metricItem.metric)
                                                        color: metricItem.lowQuota ? root.dangerColor : metricItem.ink
                                                    }
                                                }

                                                PlasmaComponents.Label {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    visible: !metricItem.hasBalance && !metricItem.hasQuota
                                                    font.bold: true
                                                    text: root.rowValue(metricItem.metric)
                                                    textFormat: Text.PlainText
                                                    wrapMode: Text.Wrap
                                                    color: metricItem.ink
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: root.barThickness
                                                    visible: metricItem.quotaCard && !metricItem.circular
                                                    radius: height / 2
                                                    color: Qt.alpha(metricItem.ink, 0.18)
                                                    Accessible.name: metricItem.title + " " + root.measureLabel + " " + root.rowValue(metricItem.metric)

                                                    Rectangle {
                                                        x: root.barClearsFromLeft ? parent.width - width : 0
                                                        width: parent.width * metricItem.displayedPercent / 100
                                                        height: parent.height
                                                        radius: Math.min(width, height) / 2
                                                        color: metricItem.fillColor
                                                    }
                                                }
                                                RowLayout {
                                                    visible: metricItem.hasBalance && metricItem.apiMetric
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0

                                                    PlasmaComponents.Label {
                                                        Layout.fillWidth: true
                                                        Layout.minimumWidth: 0
                                                        text: metricItem.title
                                                        color: metricItem.ink
                                                        textFormat: Text.PlainText
                                                        wrapMode: Text.Wrap
                                                    }
                                                    PlasmaComponents.Label {
                                                        Layout.minimumWidth: 0
                                                        horizontalAlignment: Text.AlignRight
                                                        font.bold: true
                                                        text: metricItem.hasBalance ? root.balanceValue(metricItem.metric)
                                                            + (metricItem.metric.currency ? " · " + metricItem.metric.currency : "") : ""
                                                        color: metricItem.ink
                                                        textFormat: Text.PlainText
                                                        wrapMode: Text.Wrap
                                                    }
                                                }

                                                Rectangle {
                                                    visible: metricItem.hasBalance && !metricItem.apiMetric
                                                    Layout.fillWidth: true
                                                    implicitHeight: amountDetails.implicitHeight + 2 * amountDetails.anchors.margins
                                                    radius: Kirigami.Units.cornerRadius
                                                    color: Qt.alpha(Kirigami.Theme.highlightColor, 0.09)

                                                    ColumnLayout {
                                                        id: amountDetails
                                                        anchors.fill: parent
                                                        anchors.margins: Kirigami.Units.smallSpacing
                                                        spacing: 1

                                                        RowLayout {
                                                            Layout.fillWidth: true
                                                            PlasmaComponents.Label {
                                                                Layout.fillWidth: true
                                                                text: root.rowLabel(metricItem.metric)
                                                                color: metricItem.ink
                                                                textFormat: Text.PlainText
                                                                wrapMode: Text.Wrap
                                                            }
                                                            PlasmaComponents.Label {
                                                                visible: !!metricItem.metric.currency
                                                                text: metricItem.metric.currency || ""
                                                                color: metricItem.ink
                                                                textFormat: Text.PlainText
                                                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                                                opacity: 0.75
                                                            }
                                                        }
                                                        Kirigami.Heading {
                                                            Layout.fillWidth: true
                                                            level: 2
                                                            font.bold: true
                                                            text: metricItem.hasBalance ? root.balanceValue(metricItem.metric) : ""
                                                            color: metricItem.ink
                                                            textFormat: Text.PlainText
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }

                                            }
                                        }
                                    }
                                    }

                                    Repeater {
                                        model: root.resetLines(card.provider.rows)
                                        PlasmaComponents.Label {
                                            required property string modelData
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                                            text: modelData
                                            color: root.cardInk
                                            textFormat: Text.PlainText
                                            wrapMode: Text.Wrap
                                            horizontalAlignment: Text.AlignRight
                                            opacity: 0.68
                                        }
                                    }
                                }

                                HoverHandler { id: cardHover }
                            }
                        }
                    }

                    Item { Layout.preferredHeight: Kirigami.Units.smallSpacing }
                }
            }

            Item {
                id: footer
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                readonly property bool hasSession: root.settings.showSessionBar
                    && (root.sessionUsages.codex !== null || root.sessionUsages.antigravity !== null)
                visible: hasSession || root.lastUpdate.getTime() > 0
                implicitHeight: Math.max(hasSession ? sessionBadges.implicitHeight : 0,
                    updatedLabel.visible ? updatedLabel.implicitHeight : 0)

                ColumnLayout {
                    id: sessionBadges
                    anchors.left: parent.left
                    anchors.right: updatedLabel.visible ? updatedLabel.left : parent.right
                    anchors.rightMargin: updatedLabel.visible ? Kirigami.Units.smallSpacing : 0
                    anchors.bottom: parent.bottom
                    visible: footer.hasSession
                    spacing: Kirigami.Units.smallSpacing

                    SessionBadge {
                        applicationName: "Codex"
                        usage: root.sessionUsages.codex
                        detailWidth: Math.min(panel.width - Kirigami.Units.smallSpacing * 2, Kirigami.Units.gridUnit * 16)
                    }

                    SessionBadge {
                        applicationName: "Antigravity"
                        usage: root.sessionUsages.antigravity
                        detailWidth: Math.min(panel.width - Kirigami.Units.smallSpacing * 2, Kirigami.Units.gridUnit * 16)
                    }
                }

                PlasmaComponents.Label {
                    id: updatedLabel
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: Math.min(implicitWidth, parent.width)
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    visible: root.lastUpdate.getTime() > 0
                    text: root.tr("Last updated ", "最近更新 ") + Qt.formatTime(root.lastUpdate, "HH:mm:ss")
                    color: root.panelForeground
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.68
                }
            }
        }
    }
}
