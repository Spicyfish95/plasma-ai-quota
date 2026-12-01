(() => {
    const INIT_LANG = __INIT_LANG__;
    const EXTRA_DICT = __EXTRA_DICT__;
    const STORAGE_LANG = "agy_i18n_lang";
    const STORAGE_POS = "agy_i18n_pos";

    const EXACT = new Map([
        // Top menus & common actions
        ["File", "文件"],
        ["Edit", "编辑"],
        ["Selection", "选择"],
        ["View", "查看"],
        ["Go", "转到"],
        ["Run", "运行"],
        ["Terminal", "终端"],
        ["Help", "帮助"],
        ["Settings", "设置"],
        ["Preferences", "首选项"],
        ["Extensions", "扩展"],
        ["Plugins", "插件"],
        ["Plugins Manager", "插件管理"],
        ["Marketplace", "应用市场"],
        ["Search", "搜索"],
        ["Explorer", "资源管理器"],
        ["Source Control", "源代码管理"],
        ["Run and Debug", "运行和调试"],
        ["Problems", "问题"],
        ["Output", "输出"],
        ["Debug Console", "调试控制台"],
        ["Ports", "端口"],
        ["Notifications", "通知"],
        ["Accounts", "账户"],
        ["Manage", "管理"],
        ["Sign In", "登录"],
        ["Sign in", "登录"],
        ["Sign Out", "退出登录"],
        ["Sign out", "退出登录"],
        ["Log In", "登录"],
        ["Log Out", "退出登录"],
        ["Cancel", "取消"],
        ["Close", "关闭"],
        ["Save", "保存"],
        ["Save All", "全部保存"],
        ["Apply", "应用"],
        ["Confirm", "确认"],
        ["Continue", "继续"],
        ["Proceed", "继续"],
        ["Retry", "重试"],
        ["Refresh", "刷新"],
        ["Reload", "重新加载"],
        ["Reset", "重置"],
        ["Delete", "删除"],
        ["Remove", "移除"],
        ["Rename", "重命名"],
        ["Copy", "复制"],
        ["Copied", "已复制"],
        ["Paste", "粘贴"],
        ["Cut", "剪切"],
        ["Undo", "撤销"],
        ["Redo", "重做"],
        ["Accept", "接受"],
        ["Accept All", "全部接受"],
        ["Reject", "拒绝"],
        ["Reject All", "全部拒绝"],
        ["Allow", "允许"],
        ["Allow Once", "仅允许一次"],
        ["Always Allow", "始终允许"],
        ["Deny", "拒绝"],
        ["Approve", "批准"],
        ["Approve All", "全部批准"],
        ["Dismiss", "忽略"],
        ["Skip", "跳过"],
        ["Stop", "停止"],
        ["Pause", "暂停"],
        ["Resume", "继续"],
        ["Back", "返回"],
        ["Next", "下一步"],
        ["Done", "完成"],
        ["Open", "打开"],
        ["Open Folder", "打开文件夹"],
        ["Open File", "打开文件"],
        ["New File", "新建文件"],
        ["New Folder", "新建文件夹"],
        ["New Window", "新建窗口"],
        ["New Terminal", "新建终端"],
        ["Clear", "清空"],
        ["Clear All", "全部清空"],
        ["Show More", "显示更多"],
        ["Show Less", "收起"],
        ["Learn More", "了解更多"],
        ["Learn more", "了解更多"],
        ["Documentation", "文档"],
        ["Feedback", "反馈"],
        ["Report Issue", "报告问题"],
        ["Check for Updates", "检查更新"],
        ["Update Available", "有可用更新"],
        ["Restart to Update", "重启以更新"],

        // Antigravity Agent / Conversation UI
        ["New Conversation", "新建对话"],
        ["New Chat", "新建对话"],
        ["Start a new conversation", "开始新对话"],
        ["Conversations", "对话列表"],
        ["Recent Conversations", "最近对话"],
        ["History", "历史记录"],
        ["Chat History", "对话历史"],
        ["Search conversations", "搜索对话"],
        ["Search conversations...", "搜索对话..."],
        ["Ask anything", "输入任何问题"],
        ["Ask anything...", "输入任何问题..."],
        ["Ask Antigravity", "向 Antigravity 提问"],
        ["Ask Antigravity...", "向 Antigravity 提问..."],
        ["Message Antigravity", "给 Antigravity 发消息"],
        ["Type a message...", "输入消息..."],
        ["Send", "发送"],
        ["Send message", "发送消息"],
        ["Attach", "添加附件"],
        ["Attach files", "添加文件"],
        ["Add Context", "添加上下文"],
        ["Mention", "引用"],
        ["Model", "模型"],
        ["Models", "模型"],
        ["Select Model", "选择模型"],
        ["Select a model", "选择模型"],
        ["Mode", "模式"],
        ["Planning", "规划模式"],
        ["Fast", "快速模式"],
        ["Auto", "自动"],
        ["Agent", "智能体"],
        ["Agent Manager", "智能体管理"],
        ["Inbox", "收件箱"],
        ["Workspaces", "工作区"],
        ["Workspace", "工作区"],
        ["Playground", "演练场"],
        ["Artifacts", "产物"],
        ["Artifact", "产物"],
        ["Implementation Plan", "实施计划"],
        ["Walkthrough", "完成说明"],
        ["Task", "任务"],
        ["Tasks", "任务列表"],
        ["Task List", "任务列表"],
        ["Thinking", "思考中"],
        ["Thinking...", "思考中..."],
        ["Thought Process", "思考过程"],
        ["Working", "处理中"],
        ["Working...", "处理中..."],
        ["Generating...", "生成中..."],
        ["Running", "运行中"],
        ["Running...", "运行中..."],
        ["Completed", "已完成"],
        ["Failed", "已失败"],
        ["Cancelled", "已取消"],
        ["Canceled", "已取消"],
        ["Pending", "等待中"],
        ["Queued", "排队中"],
        ["Waiting for approval", "等待批准"],
        ["Waiting for review", "等待审阅"],
        ["Needs Review", "待审阅"],
        ["Review Changes", "审阅更改"],
        ["Review", "审阅"],
        ["Changes", "更改"],
        ["Diff", "差异"],
        ["View Diff", "查看差异"],
        ["Open Diff", "打开差异"],
        ["Revert", "撤销更改"],
        ["Undo Changes", "撤销更改"],
        ["Keep Changes", "保留更改"],
        ["Apply Changes", "应用更改"],
        ["Run Command", "运行命令"],
        ["Command", "命令"],
        ["Terminal Output", "终端输出"],
        ["Show Output", "显示输出"],
        ["Hide Output", "隐藏输出"],
        ["Browser", "浏览器"],
        ["Open Browser", "打开浏览器"],
        ["Screenshot", "截图"],
        ["Skills", "技能"],
        ["Rules", "规则"],
        ["Workflows", "工作流"],
        ["MCP Servers", "MCP 服务器"],
        ["Customizations", "自定义配置"],
        ["Automations", "自动化"],
        ["Schedule", "定时任务"],
        ["Quota", "配额"],
        ["Usage", "用量"],
        ["Context", "上下文"],
        ["Context Window", "上下文窗口"],
        ["Compact", "压缩上下文"],
        ["Export", "导出"],
        ["Archive", "归档"],
        ["Unarchive", "取消归档"],
        ["Pin", "置顶"],
        ["Unpin", "取消置顶"],
        ["Star", "收藏"],
        ["Unstar", "取消收藏"],
        ["No conversations yet", "暂无对话"],
        ["No results found", "未找到结果"],
        ["Loading...", "加载中..."],
        ["Connecting...", "连接中..."],
        ["Disconnected", "已断开连接"],
        ["Connected", "已连接"],
        ["Enabled", "已启用"],
        ["Disabled", "已禁用"],
        ["Default", "默认"],
        ["Always", "始终"],
        ["Never", "从不"],
        ["Ask", "每次询问"],
        ["Review Policy", "审阅策略"],
        ["Terminal Execution Policy", "终端执行策略"],
        ["Browser Policy", "浏览器策略"],
        ["Sandbox", "沙箱"],
        ["General", "常规"],
        ["Appearance", "外观"],
        ["Theme", "主题"],
        ["Keyboard Shortcuts", "键盘快捷键"],
        ["About", "关于"],
    ]);

    if (EXTRA_DICT && typeof EXTRA_DICT === "object") {
        for (const [key, value] of Object.entries(EXTRA_DICT)) {
            if (typeof key === "string" && typeof value === "string" && key.trim())
                EXACT.set(key.trim(), value);
        }
    }

    const PATTERNS = [
        [/^(\d+)\s+files?\s+changed$/i, "$1 个文件已更改"],
        [/^(\d+)\s+changes?$/i, "$1 处更改"],
        [/^(\d+)\s+results?$/i, "$1 条结果"],
        [/^(\d+)\s+errors?$/i, "$1 个错误"],
        [/^(\d+)\s+warnings?$/i, "$1 个警告"],
        [/^(\d+)\s+seconds?\s+ago$/i, "$1 秒前"],
        [/^(\d+)\s+minutes?\s+ago$/i, "$1 分钟前"],
        [/^(\d+)\s+hours?\s+ago$/i, "$1 小时前"],
        [/^(\d+)\s+days?\s+ago$/i, "$1 天前"],
        [/^Step\s+(\d+)\s+of\s+(\d+)$/i, "第 $1 / $2 步"],
        [/^Thought for\s+(.+)$/i, "已思考 $1"],
        [/^Worked for\s+(.+)$/i, "已处理 $1"],
    ];

    const PATTERN_START = /^[0-9]|^(?:Step|Thought|Worked)\s/i;
    const SKIP_TAGS = new Set(["SCRIPT", "STYLE", "NOSCRIPT", "SVG", "CODE", "PRE", "TEXTAREA", "CANVAS", "IFRAME"]);
    const SKIP_SELECTOR = ".monaco-editor,.xterm,.terminal-wrapper,[contenteditable='true'],[data-agy-i18n-skip]";
    const ATTRS = ["placeholder", "title", "aria-label"];

    const originals = new WeakMap();
    const processedText = new WeakMap();
    const attrOriginals = new WeakMap();
    const processedAttr = new WeakMap();
    const pendingNodes = new Set();
    let rafId = 0;
    let observer = null;
    let currentLang = INIT_LANG;

    try {
        const saved = localStorage.getItem(STORAGE_LANG);
        if (!INIT_LANG && (saved === "zh" || saved === "en"))
            currentLang = saved;
    } catch (e) {}
    if (currentLang !== "zh" && currentLang !== "en")
        currentLang = "zh";

    function lookup(text) {
        const trimmed = text.trim();
        if (!trimmed || trimmed.length > 160)
            return null;
        const direct = EXACT.get(trimmed);
        if (direct !== undefined)
            return text.replace(trimmed, direct);
        if (!PATTERN_START.test(trimmed))
            return null;
        for (let i = 0; i < PATTERNS.length; i++) {
            const [regex, replacement] = PATTERNS[i];
            if (regex.test(trimmed))
                return text.replace(trimmed, trimmed.replace(regex, replacement));
        }
        return null;
    }

    function shouldSkipElement(el) {
        if (!el || el.nodeType !== 1)
            return true;
        if (SKIP_TAGS.has(el.tagName))
            return true;
        if (el.id === "agy-i18n-pill")
            return true;
        return typeof el.closest === "function" && el.closest(SKIP_SELECTOR) !== null;
    }

    function translateTextNode(node) {
        const value = node.nodeValue;
        if (currentLang === "en") {
            const orig = originals.get(node);
            if (orig !== undefined && value !== orig)
                node.nodeValue = orig;
            processedText.delete(node);
            return;
        }
        if (!value || processedText.get(node) === value)
            return;
        if (shouldSkipElement(node.parentElement)) {
            processedText.set(node, value);
            return;
        }
        const translated = lookup(value);
        if (translated !== null && translated !== value) {
            originals.set(node, value);
            node.nodeValue = translated;
            processedText.set(node, translated);
        } else {
            processedText.set(node, value);
        }
    }

    function translateAttrs(el) {
        if (currentLang === "en") {
            const saved = attrOriginals.get(el);
            if (saved) {
                for (let i = 0; i < ATTRS.length; i++) {
                    const attr = ATTRS[i];
                    if (saved[attr] !== undefined && el.getAttribute(attr) !== saved[attr])
                        el.setAttribute(attr, saved[attr]);
                }
            }
            processedAttr.delete(el);
            return;
        }
        if (shouldSkipElement(el))
            return;
        let seen = processedAttr.get(el);
        let saved = attrOriginals.get(el);
        for (let i = 0; i < ATTRS.length; i++) {
            const attr = ATTRS[i];
            const val = el.getAttribute(attr);
            if (val === null)
                continue;
            if (seen && seen[attr] === val)
                continue;
            const translated = lookup(val);
            if (!seen) {
                seen = {};
                processedAttr.set(el, seen);
            }
            if (translated !== null && translated !== val) {
                if (!saved) {
                    saved = {};
                    attrOriginals.set(el, saved);
                }
                saved[attr] = val;
                el.setAttribute(attr, translated);
                seen[attr] = translated;
            } else {
                seen[attr] = val;
            }
        }
    }

    function processSubtree(root) {
        if (!root)
            return;
        if (root.nodeType === 3) {
            translateTextNode(root);
            return;
        }
        if (root.nodeType !== 1 || shouldSkipElement(root))
            return;
        translateAttrs(root);
        const walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
            acceptNode(node) {
                if (node.nodeType === 1) {
                    if (SKIP_TAGS.has(node.tagName) || node.id === "agy-i18n-pill")
                        return NodeFilter.FILTER_REJECT;
                    if (node.classList && (node.classList.contains("monaco-editor")
                        || node.classList.contains("xterm") || node.classList.contains("terminal-wrapper")))
                        return NodeFilter.FILTER_REJECT;
                    if (node.isContentEditable)
                        return NodeFilter.FILTER_REJECT;
                }
                return NodeFilter.FILTER_ACCEPT;
            }
        });
        let node;
        while ((node = walker.nextNode())) {
            if (node.nodeType === 3)
                translateTextNode(node);
            else
                translateAttrs(node);
        }
    }

    function flushQueue() {
        rafId = 0;
        if (currentLang !== "zh") {
            pendingNodes.clear();
            return;
        }
        for (const node of pendingNodes) {
            if (node.isConnected)
                processSubtree(node);
        }
        pendingNodes.clear();
    }

    function scheduleFlush() {
        if (!rafId)
            rafId = requestAnimationFrame(flushQueue);
    }

    function startObserver() {
        if (observer || !document.body)
            return;
        observer = new MutationObserver((mutations) => {
            if (currentLang !== "zh")
                return;
            for (let i = 0; i < mutations.length; i++) {
                const m = mutations[i];
                if (m.type === "characterData") {
                    if (m.target && processedText.get(m.target) !== m.target.nodeValue)
                        pendingNodes.add(m.target);
                } else if (m.type === "childList") {
                    for (let j = 0; j < m.addedNodes.length; j++)
                        pendingNodes.add(m.addedNodes[j]);
                }
            }
            if (pendingNodes.size > 0)
                scheduleFlush();
        });
        observer.observe(document.body, { childList: true, subtree: true, characterData: true });
    }

    function stopObserver() {
        if (observer) {
            observer.disconnect();
            observer = null;
        }
        pendingNodes.clear();
        if (rafId) {
            cancelAnimationFrame(rafId);
            rafId = 0;
        }
    }

    function updatePill() {
        const pill = document.getElementById("agy-i18n-pill");
        if (!pill)
            return;
        pill.textContent = currentLang === "zh" ? "中文" : "EN";
        pill.title = currentLang === "zh" ? "点击切换为英文（可拖动）" : "Click to switch to Chinese (draggable)";
    }

    function mountPill() {
        if (window !== window.top || !document.body || document.getElementById("agy-i18n-pill"))
            return;
        const pill = document.createElement("button");
        pill.id = "agy-i18n-pill";
        pill.type = "button";
        Object.assign(pill.style, {
            position: "fixed",
            right: "14px",
            bottom: "14px",
            zIndex: "2147483647",
            minWidth: "40px",
            height: "26px",
            padding: "0 9px",
            borderRadius: "13px",
            border: "1px solid rgba(255,255,255,0.18)",
            background: "rgba(24,25,29,0.82)",
            color: "#f2f4f8",
            fontSize: "12px",
            fontWeight: "600",
            lineHeight: "24px",
            cursor: "grab",
            backdropFilter: "blur(8px)",
            userSelect: "none",
            boxShadow: "0 2px 8px rgba(0,0,0,0.32)",
            touchAction: "none",
        });
        function clampPos(left, top) {
            const maxLeft = Math.max(4, window.innerWidth - (pill.offsetWidth || 44) - 4);
            const maxTop = Math.max(4, window.innerHeight - (pill.offsetHeight || 28) - 4);
            return { left: Math.max(4, Math.min(maxLeft, left)), top: Math.max(4, Math.min(maxTop, top)) };
        }
        try {
            const pos = JSON.parse(localStorage.getItem(STORAGE_POS) || "null");
            if (pos && Number.isFinite(pos.left) && Number.isFinite(pos.top)) {
                const clamped = clampPos(pos.left, pos.top);
                pill.style.right = "auto";
                pill.style.bottom = "auto";
                pill.style.left = clamped.left + "px";
                pill.style.top = clamped.top + "px";
            }
        } catch (e) {}

        let dragging = false;
        let moved = false;
        let startX = 0, startY = 0, origLeft = 0, origTop = 0;

        pill.addEventListener("pointerdown", (e) => {
            if (e.button !== 0)
                return;
            dragging = true;
            moved = false;
            const rect = pill.getBoundingClientRect();
            startX = e.clientX;
            startY = e.clientY;
            origLeft = rect.left;
            origTop = rect.top;
            pill.style.cursor = "grabbing";
            pill.setPointerCapture(e.pointerId);
        });
        pill.addEventListener("pointermove", (e) => {
            if (!dragging)
                return;
            const dx = e.clientX - startX;
            const dy = e.clientY - startY;
            if (!moved && dx * dx + dy * dy < 16)
                return;
            moved = true;
            const clamped = clampPos(origLeft + dx, origTop + dy);
            pill.style.right = "auto";
            pill.style.bottom = "auto";
            pill.style.left = clamped.left + "px";
            pill.style.top = clamped.top + "px";
        });
        pill.addEventListener("pointerup", (e) => {
            if (!dragging)
                return;
            dragging = false;
            pill.style.cursor = "grab";
            if (moved) {
                try {
                    const rect = pill.getBoundingClientRect();
                    localStorage.setItem(STORAGE_POS, JSON.stringify({ left: Math.round(rect.left), top: Math.round(rect.top) }));
                } catch (err) {}
                return;
            }
            setLang(currentLang === "zh" ? "en" : "zh");
        });
        window.addEventListener("resize", () => {
            if (pill.style.left && pill.style.left !== "auto") {
                const rect = pill.getBoundingClientRect();
                const clamped = clampPos(rect.left, rect.top);
                pill.style.left = clamped.left + "px";
                pill.style.top = clamped.top + "px";
            }
        });

        document.body.appendChild(pill);
        updatePill();
    }

    function setLang(lang) {
        const next = lang === "en" ? "en" : "zh";
        currentLang = next;
        try {
            localStorage.setItem(STORAGE_LANG, next);
        } catch (e) {}
        if (next === "en") {
            stopObserver();
            if (document.body)
                processSubtree(document.body);
        } else {
            if (document.body)
                processSubtree(document.body);
            startObserver();
        }
        updatePill();
        return next;
    }

    function boot() {
        mountPill();
        setLang(currentLang);
    }

    if (window.__agyI18n) {
        window.__agyI18n.setLang(currentLang);
        return;
    }
    window.__agyI18n = {
        setLang,
        getLang: () => currentLang,
    };

    if (document.readyState === "loading")
        document.addEventListener("DOMContentLoaded", boot, { once: true });
    else
        boot();
})();
