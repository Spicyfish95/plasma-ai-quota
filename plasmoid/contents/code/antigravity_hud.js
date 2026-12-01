(() => {
    const HUD_ID = "agy-quota-session-hud";
    const POPOVER_ID = "agy-quota-session-popover";
    let codexTarget = null;
    const metricNodes = new WeakMap();

    function compactTokens(value) {
        if (value === undefined || value === null)
            return "—";
        if (value >= 1e9)
            return Number((value / 1e9).toFixed(2)) + "B";
        if (value >= 1e6)
            return Number((value / 1e6).toFixed(2)) + "M";
        if (value >= 1e3)
            return Number((value / 1e3).toFixed(1)) + "K";
        return String(value);
    }

    function escapeHtml(value) {
        return String(value ?? "").replace(/[&<>"']/g, ch => ({
            "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&#39;",
        }[ch]));
    }

    function appName() {
        return window.__agyQuotaAppName || "Antigravity";
    }

    function isEnglish() {
        if (appName() === "Codex")
            return !(document.documentElement.lang || navigator.language || "").toLowerCase().startsWith("zh");
        try {
            return window.localStorage?.getItem("antigravityHansLang") === "en";
        } catch (_e) {
            return false;
        }
    }

    function mutedTextColor() {
        if (appName() !== "Codex")
            return "var(--muted-foreground, rgba(160, 166, 178, 0.88))";
        try {
            const bg = getComputedStyle(document.body).backgroundColor || "";
            const m = bg.match(/\d+/g);
            if (m && m.length >= 3) {
                const luma = 0.299 * Number(m[0]) + 0.587 * Number(m[1]) + 0.114 * Number(m[2]);
                return luma > 128 ? "rgba(87, 96, 106, 0.9)" : "rgba(160, 166, 178, 0.88)";
            }
        } catch (_e) {}
        return "rgba(110, 118, 129, 0.9)";
    }

    function findCodexTarget() {
        let input = null;
        let lowest = window.innerHeight * 0.45;
        for (const el of document.querySelectorAll('[contenteditable="true"], textarea')) {
            const rect = el.getBoundingClientRect();
            if (rect.width > 120 && rect.height > 14 && rect.bottom > lowest) {
                input = el;
                lowest = rect.bottom;
            }
        }
        if (input && codexTarget?.input === input && codexTarget.after?.parentElement === codexTarget.container
            && codexTarget.container.contains(input) && codexTarget.after.contains(codexTarget.row)
            && codexTarget.row.getBoundingClientRect().height > 0)
            return codexTarget;
        codexTarget = null;
        if (!input)
            return { container: null, inline: false };
        let box = input.parentElement;
        for (let depth = 0; depth < 7 && box && box !== document.body; depth++, box = box.parentElement) {
            let row = null;
            let widest = 0;
            for (const div of box.querySelectorAll("div")) {
                if (div.contains(input) || div.querySelectorAll("button").length < 2)
                    continue;
                const r = div.getBoundingClientRect();
                if (r.width < 220 || r.width <= widest || r.height < 20 || r.height > 64 || r.top < lowest - 14)
                    continue;
                const style = getComputedStyle(div);
                if ((style.display === "flex" || style.display === "inline-flex") && style.flexDirection !== "column") {
                    row = div;
                    widest = r.width;
                }
            }
            if (row) {
                let toolbar = row;
                while (toolbar.parentElement !== box)
                    toolbar = toolbar.parentElement;
                codexTarget = { input, row, container: box, after: toolbar, inline: false };
                return codexTarget;
            }
        }
        codexTarget = { input, container: input.closest("form") || input.parentElement, inline: false };
        return codexTarget;
    }

    function findHudTarget() {
        if (appName() === "Codex")
            return findCodexTarget();
        const footer = document.querySelector(".agy-composer-footer");
        if (footer && footer.firstElementChild)
            return { container: footer.firstElementChild, before: null, inline: true };
        return { container: document.querySelector('[data-testid="agent-input-box"]'), before: null, inline: false };
    }

    function codexTargetChanged(hud, records) {
        if (!codexTarget || !hud)
            return false;
        const { input, container, row, after } = codexTarget;
        if (!container.contains(input) || hud.parentElement !== container)
            return true;
        if (after)
            return hud.previousElementSibling !== after || !after.contains(row);
        // A composer that mounted before its toolbar can acquire buttons later.
        return records.some(record => container.contains(record.target) && !hud.contains(record.target)
            && Array.from(record.addedNodes).some(node => node.matches?.("button") || node.querySelector?.("button")));
    }

    function getPopover() {
        let pop = document.getElementById(POPOVER_ID);
        if (!pop) {
            pop = document.createElement("div");
            pop.id = POPOVER_ID;
            Object.assign(pop.style, {
                position: "fixed",
                zIndex: "2147483647",
                display: "none",
                minWidth: "230px",
                maxWidth: "300px",
                padding: "10px 12px",
                borderRadius: "10px",
                border: "1px solid rgba(255,255,255,0.14)",
                background: "rgba(22, 23, 27, 0.96)",
                color: "#eceff4",
                fontSize: "12px",
                lineHeight: "1.45",
                boxShadow: "0 8px 24px rgba(0,0,0,0.45)",
                backdropFilter: "blur(10px)",
                pointerEvents: "none",
                userSelect: "none",
                fontVariantNumeric: "tabular-nums",
            });
            document.body.appendChild(pop);
        }
        return pop;
    }

    function positionPopover(hud, pop) {
        const rect = hud.getBoundingClientRect();
        pop.style.display = "block";
        const popRect = pop.getBoundingClientRect();
        const left = Math.max(8, Math.min(window.innerWidth - popRect.width - 8,
            rect.left + (rect.width - popRect.width) / 2));
        const top = Math.max(8, rect.top - popRect.height - 10);
        pop.style.left = Math.round(left) + "px";
        pop.style.top = Math.round(top) + "px";
    }

    function renderPopoverContent(pop, usage) {
        if (!usage)
            return;
        const en = isEnglish();
        const parts = [];
        if (usage.turns > 0)
            parts.push(usage.turns + (en ? " turns" : " 轮"));
        if (usage.steps > 0)
            parts.push(usage.steps + (en ? " steps" : " 步"));
        const progressText = parts.join(" ");
        const rate = usage.rate !== null && usage.rate !== undefined
            ? (usage.estimatedRate ? "~" : "") + Number(usage.rate).toFixed(1) + " tok/s"
            : "— tok/s";
        const cache = usage.cacheHit !== null && usage.cacheHit !== undefined
            ? Number((usage.cacheHit * 100).toFixed(1)) + "%"
            : "—";
        const hasCap = usage.capacity > 0;
        const detailRows = [
            ...(progressText ? [[en ? "Progress" : "对话进度", progressText]] : []),
            [en ? "Context" : "上下文", compactTokens(usage.context) + " / " + (hasCap ? (usage.estimatedCapacity ? "~" : "") + compactTokens(usage.capacity) : "—") + " tok"],
            [en ? "Output rate" : "输出速率", rate],
            [en ? "Cache hit" : "缓存命中", cache],
            [en ? "Total tokens" : "累计 Token", compactTokens(usage.total)],
            [en ? "Uncached input" : "未缓存输入", compactTokens(usage.rawInput)],
            [en ? "Cache read" : "缓存读取", compactTokens(usage.cacheRead)],
            [en ? "Cache write" : "缓存写入", compactTokens(usage.cacheWrite)],
            [en ? "Output" : "输出", compactTokens(usage.output)],
        ];
        const headerTitle = en ? appName() + " session tokens" : appName() + " 会话 Token";
        const sessionTitle = usage.title || (en ? "Untitled session" : "未命名会话");
        pop.innerHTML =
            `<div style="font-weight:600;margin-bottom:2px;color:#ffffff;">${escapeHtml(headerTitle)}</div>` +
            `<div style="font-size:11px;color:rgba(200,206,216,0.78);margin-bottom:8px;word-break:break-word;">${escapeHtml(sessionTitle)}</div>` +
            detailRows.map(([k, v]) =>
                `<div style="display:flex;justify-content:space-between;gap:14px;padding:1.5px 0;">` +
                    `<span style="color:rgba(200,206,216,0.8);">${escapeHtml(k)}</span>` +
                    `<span style="font-weight:500;color:#f5f7fa;">${escapeHtml(v)}</span>` +
                `</div>`
            ).join("");
    }

    function codexHasConversation() {
        if (document.querySelector('[data-testid="home-icon"]'))
            return false;
        let input = codexTarget?.input?.isConnected ? codexTarget.input : null;
        if (!input) {
            for (const el of document.querySelectorAll('[contenteditable="true"], textarea')) {
                const r = el.getBoundingClientRect();
                if (r.width > 120 && r.height > 14 && r.bottom > window.innerHeight * 0.45) {
                    input = el;
                    break;
                }
            }
        }
        if (!input)
            return false;
        const inputRect = input.getBoundingClientRect();
        for (const el of document.querySelectorAll("p, pre, blockquote, [class*='markdown'], [class*='prose']")) {
            if (input.contains(el) || el.contains(input))
                continue;
            const r = el.getBoundingClientRect();
            if (r.width > 40 && r.height > 10 && r.left >= inputRect.left - 80 && r.right <= inputRect.right + 80
                && r.top > 40 && r.bottom < inputRect.top - 5)
                return true;
        }
        return false;
    }

    function matchesCurrentConversation(usage) {
        if (!usage)
            return false;
        if (appName() === "Codex")
            return codexHasConversation();
        const path = window.location.pathname || "";
        const match = path.match(/\/c\/([0-9a-f-]{36})/i);
        if (!match)
            return false;
        if (usage.id && match[1].toLowerCase() !== String(usage.id).toLowerCase())
            return false;
        return true;
    }

    function renderHud(usage) {
        if (window !== window.top || !document.body)
            return;
        window.__agyQuotaLastUsage = usage;
        const existing = document.getElementById(HUD_ID);
        if (!usage || !matchesCurrentConversation(usage)) {
            codexTarget = null;
            if (existing)
                existing.remove();
            const pop = document.getElementById(POPOVER_ID);
            if (pop)
                pop.remove();
            return;
        }
        const target = findHudTarget();
        const container = target.container;
        const inlineTarget = target.inline;
        const codex = appName() === "Codex";
        if (!container) {
            existing?.remove();
            document.getElementById(POPOVER_ID)?.remove();
            return;
        }
        let hud = existing;
        if (!hud) {
            hud = document.createElement("div");
            hud.id = HUD_ID;
        }
        if (!hud.dataset.agyHudBound) {
            hud.dataset.agyHudBound = "1";
            hud.addEventListener("pointerenter", () => {
                if (!window.__agyQuotaLastUsage)
                    return;
                const pop = getPopover();
                renderPopoverContent(pop, window.__agyQuotaLastUsage);
                positionPopover(hud, pop);
            });
            hud.addEventListener("pointerleave", () => {
                const pop = document.getElementById(POPOVER_ID);
                if (pop)
                    pop.style.display = "none";
            });
        }
        const layoutMode = codex ? "codex-centered-status" : inlineTarget ? "inline" : "below";
        if (hud.dataset.agyHudMode !== layoutMode) {
            hud.dataset.agyHudMode = layoutMode;
            Object.assign(hud.style, codex ? {
                display: "flex",
                boxSizing: "border-box",
                alignItems: "center",
                justifyContent: "center",
                flexWrap: "wrap",
                flex: "0 0 auto",
                gridColumn: "1 / -1",
                columnGap: "12px",
                rowGap: "4px",
                margin: "4px 0 0",
                padding: "5px 4px 0",
                width: "100%",
                minWidth: "0",
                borderTop: "1px solid color-mix(in srgb, currentColor 18%, transparent)",
                overflow: "visible",
                fontSize: "11px",
                fontVariantNumeric: "tabular-nums",
                lineHeight: "16px",
                userSelect: "none",
                pointerEvents: "auto",
                cursor: "default",
            } : inlineTarget ? {
                display: "inline-flex",
                alignItems: "center",
                justifyContent: "center",
                flexWrap: "nowrap",
                gap: "10px",
                margin: "0 auto",
                padding: "2px 8px",
                minWidth: "0",
                overflow: "hidden",
                borderRadius: "6px",
                fontSize: "11.5px",
                lineHeight: "16px",
                userSelect: "none",
                pointerEvents: "auto",
                cursor: "default",
            } : {
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                flexWrap: "wrap",
                gap: "12px",
                margin: "0",
                padding: "6px 8px 2px",
                minWidth: "0",
                overflow: "visible",
                fontSize: "11.5px",
                lineHeight: "16px",
                userSelect: "none",
                pointerEvents: "auto",
                cursor: "default",
            });
        }
        hud.style.color = mutedTextColor();
        if (target.after) {
            if (hud.parentElement !== container || hud.previousElementSibling !== target.after)
                target.after.after(hud);
        } else if (hud.parentElement !== container) {
            container.appendChild(hud);
        }

        const en = isEnglish();
        const parts = [];
        if (usage.turns > 0)
            parts.push(usage.turns + (en ? " turns" : " 轮"));
        if (usage.steps > 0)
            parts.push(usage.steps + (en ? " steps" : " 步"));
        const progressText = parts.join(" ");
        const rate = usage.rate !== null && usage.rate !== undefined
            ? (usage.estimatedRate ? "~" : "") + Number(usage.rate).toFixed(1) + " tok/s"
            : "— tok/s";
        const leftText = (progressText ? progressText + " · " : "") + rate;

        const total = compactTokens(usage.total) + " tok";
        const cache = usage.cacheHit !== null && usage.cacheHit !== undefined
            ? Number((usage.cacheHit * 100).toFixed(1)) + "%"
            : "—";
        const midText = total + " · " + (en ? "Cache " : "缓存命中 ") + cache;

        const hasCap = usage.capacity > 0;
        const fraction = hasCap ? Math.max(0, Math.min(1, usage.context / usage.capacity)) : 0;
        const pct = hasCap ? (usage.estimatedCapacity ? "~" : "") + Math.round(fraction * 100) + "%" : "—";
        const ringColor = fraction >= 0.85 ? "#ef4444" : fraction >= 0.65 ? "#f59e0b" : "#22c55e";
        const radius = 5.5;
        const circ = 2 * Math.PI * radius;
        const dashOffset = circ * (1 - fraction);

        let nodes = metricNodes.get(hud);
        if (!nodes) {
            const iconStyle = "width:13px;height:13px;flex-shrink:0;opacity:0.78;vertical-align:-2px;";
            const spanStyle = codex
                ? "display:inline-flex;align-items:center;gap:4px;max-width:100%;overflow-wrap:anywhere;"
                : "display:inline-flex;align-items:center;gap:4px;white-space:nowrap;";
            hud.innerHTML =
                `<span style="${spanStyle}">` +
                    `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="${iconStyle}">` +
                        `<path d="M12 14l4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>` +
                    `</svg>` +
                    `<span></span>` +
                `</span>` +
                `<span style="${spanStyle}">` +
                    `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="${iconStyle}">` +
                        `<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14a9 3 0 0 0 18 0V5"/><path d="M3 12a9 3 0 0 0 18 0"/>` +
                    `</svg>` +
                    `<span></span>` +
                `</span>` +
                `<span style="${spanStyle}font-weight:600;">` +
                    `<svg viewBox="0 0 16 16" style="width:14px;height:14px;flex-shrink:0;">` +
                        `<circle cx="8" cy="8" r="${radius}" fill="none" stroke="currentColor" stroke-opacity="0.22" stroke-width="2.2"/>` +
                        `<circle cx="8" cy="8" r="${radius}" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" ` +
                            `stroke-dasharray="${circ.toFixed(2)}" transform="rotate(-90 8 8)"/>` +
                    `</svg>` +
                    `<span></span>` +
                `</span>`;
            nodes = Array.from(hud.children, group => group.lastElementChild);
            metricNodes.set(hud, nodes);
        }
        [leftText, midText, pct].forEach((value, index) => {
            if (nodes[index].textContent !== value)
                nodes[index].textContent = value;
        });
        const contextGroup = nodes[2].parentElement;
        contextGroup.style.color = ringColor;
        const ring = contextGroup.firstElementChild.lastElementChild;
        const offset = dashOffset.toFixed(2);
        if (ring.getAttribute("stroke-dashoffset") !== offset)
            ring.setAttribute("stroke-dashoffset", offset);

        const pop = document.getElementById(POPOVER_ID);
        if (pop?.style.display === "block") {
            if (existing && hud.matches(":hover")) {
                renderPopoverContent(pop, usage);
                positionPopover(hud, pop);
            } else {
                pop.style.display = "none";
            }
        }
    }

    if (!window.__agyQuotaBlurBound) {
        window.__agyQuotaBlurBound = true;
        window.addEventListener("blur", () => {
            const pop = document.getElementById(POPOVER_ID);
            if (pop)
                pop.style.display = "none";
        });
        window.addEventListener("hashchange", () => {
            if (window.__agyQuotaLastUsage && typeof window.__agyQuotaUpdateHud === "function")
                window.__agyQuotaUpdateHud(window.__agyQuotaLastUsage);
        });
    }

    if (window.__agyQuotaHudObserver) {
        window.__agyQuotaHudObserver.disconnect();
        window.__agyQuotaHudObserver = null;
    }
    if (window === window.top && document.body) {
        let remountTimer = 0;
        let lastHref = window.location.href;
        const hudObserver = new MutationObserver(records => {
            if (remountTimer || !window.__agyQuotaLastUsage)
                return;
            const hrefChanged = window.location.href !== lastHref;
            const shouldShow = matchesCurrentConversation(window.__agyQuotaLastUsage);
            const current = document.getElementById(HUD_ID);
            if (!hrefChanged && (shouldShow ? (current && !codexTargetChanged(current, records)) : !current))
                return;
            lastHref = window.location.href;
            remountTimer = setTimeout(() => {
                remountTimer = 0;
                if (window.__agyQuotaHudObserver === hudObserver && window.__agyQuotaLastUsage)
                    window.__agyQuotaUpdateHud(window.__agyQuotaLastUsage);
            }, 120);
        });
        hudObserver.observe(document.body, { childList: true, subtree: true });
        window.__agyQuotaHudObserver = hudObserver;
    }

    if (typeof window.__antigravityZhSetLang === "function" && !window.__antigravityZhSetLang.__agyHudWrapped) {
        const originalSetLang = window.__antigravityZhSetLang;
        const wrappedSetLang = function (lang) {
            const result = originalSetLang.apply(this, arguments);
            if (window.__agyQuotaLastUsage && typeof window.__agyQuotaUpdateHud === "function")
                window.__agyQuotaUpdateHud(window.__agyQuotaLastUsage);
            return result;
        };
        wrappedSetLang.__agyHudWrapped = true;
        window.__antigravityZhSetLang = wrappedSetLang;
    }

    window.__agyQuotaUpdateHud = renderHud;
    if (appName() === "Codex")
        window.__agyQuotaCodexStatusRow = "centered-v6";
    if (window.__agyQuotaLastUsage)
        renderHud(window.__agyQuotaLastUsage);
})();
