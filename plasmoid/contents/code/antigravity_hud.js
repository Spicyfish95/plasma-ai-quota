(() => {
    const HUD_ID = "agy-quota-session-hud";
    const POPOVER_ID = "agy-quota-session-popover";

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

    function isEnglish() {
        try {
            return window.localStorage?.getItem("antigravityHansLang") === "en";
        } catch (_e) {
            return false;
        }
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
        const headerTitle = en ? "Antigravity session tokens" : "Antigravity 会话 Token";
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

    function renderHud(usage) {
        if (window !== window.top || !document.body)
            return;
        window.__agyQuotaLastUsage = usage;
        const footer = document.querySelector(".agy-composer-footer");
        const inlineTarget = footer && footer.firstElementChild ? footer.firstElementChild : null;
        const container = inlineTarget || document.querySelector('[data-testid="agent-input-box"]');
        const existing = document.getElementById(HUD_ID);
        if (!usage || !container) {
            const pop = document.getElementById(POPOVER_ID);
            if (!usage) {
                if (existing)
                    existing.remove();
                if (pop)
                    pop.remove();
            } else if (pop) {
                pop.style.display = "none";
            }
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
        hud.removeAttribute("title");
        const layoutMode = inlineTarget ? "inline" : "below";
        if (hud.dataset.agyHudMode !== layoutMode) {
            hud.dataset.agyHudMode = layoutMode;
            Object.assign(hud.style, inlineTarget ? {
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
                color: "var(--muted-foreground, rgba(160, 166, 178, 0.88))",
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
                color: "var(--muted-foreground, rgba(160, 166, 178, 0.88))",
                userSelect: "none",
                pointerEvents: "auto",
                cursor: "default",
            });
        }
        if (hud.parentElement !== container)
            container.appendChild(hud);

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

        const pop = document.getElementById(POPOVER_ID);
        if (pop && pop.style.display === "block") {
            renderPopoverContent(pop, usage);
            positionPopover(hud, pop);
        }

        const iconStyle = "width:13px;height:13px;flex-shrink:0;opacity:0.78;vertical-align:-2px;";
        const spanStyle = "display:inline-flex;align-items:center;gap:4px;white-space:nowrap;";
        hud.innerHTML =
            `<span style="${spanStyle}">` +
                `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="${iconStyle}">` +
                    `<path d="M12 14l4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>` +
                `</svg>` +
                `<span>${escapeHtml(leftText)}</span>` +
            `</span>` +
            `<span style="${spanStyle}">` +
                `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="${iconStyle}">` +
                    `<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14a9 3 0 0 0 18 0V5"/><path d="M3 12a9 3 0 0 0 18 0"/>` +
                `</svg>` +
                `<span>${escapeHtml(midText)}</span>` +
            `</span>` +
            `<span style="${spanStyle}color:${ringColor};font-weight:600;">` +
                `<svg viewBox="0 0 16 16" style="width:14px;height:14px;flex-shrink:0;">` +
                    `<circle cx="8" cy="8" r="${radius}" fill="none" stroke="currentColor" stroke-opacity="0.22" stroke-width="2.2"/>` +
                    `<circle cx="8" cy="8" r="${radius}" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" ` +
                        `stroke-dasharray="${circ.toFixed(2)}" stroke-dashoffset="${dashOffset.toFixed(2)}" transform="rotate(-90 8 8)"/>` +
                `</svg>` +
                `<span>${escapeHtml(pct)}</span>` +
            `</span>`;
    }

    if (!window.__agyQuotaBlurBound) {
        window.__agyQuotaBlurBound = true;
        window.addEventListener("blur", () => {
            const pop = document.getElementById(POPOVER_ID);
            if (pop)
                pop.style.display = "none";
        });
    }

    if (!window.__agyQuotaHudObserver && window === window.top && document.body) {
        let remountTimer = 0;
        const hudObserver = new MutationObserver(() => {
            if (remountTimer || !window.__agyQuotaLastUsage)
                return;
            const current = document.getElementById(HUD_ID);
            if (current && current.isConnected)
                return;
            remountTimer = setTimeout(() => {
                remountTimer = 0;
                if (window.__agyQuotaLastUsage && !document.getElementById(HUD_ID)?.isConnected
                    && typeof window.__agyQuotaUpdateHud === "function")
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
    if (window.__agyQuotaLastUsage)
        renderHud(window.__agyQuotaLastUsage);
})();
