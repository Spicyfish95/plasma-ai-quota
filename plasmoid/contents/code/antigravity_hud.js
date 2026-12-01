(() => {
    const HUD_ID = "agy-quota-session-hud";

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

    function isEnglish() {
        try {
            return window.localStorage?.getItem("antigravityHansLang") === "en";
        } catch (_e) {
            return false;
        }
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
            if (!usage && existing)
                existing.remove();
            return;
        }
        let hud = existing;
        if (!hud) {
            hud = document.createElement("div");
            hud.id = HUD_ID;
        }
        Object.assign(hud.style, inlineTarget ? {
            display: "inline-flex",
            alignItems: "center",
            justifyContent: "center",
            flexWrap: "nowrap",
            gap: "10px",
            margin: "0 auto",
            padding: "0 8px",
            minWidth: "0",
            overflow: "hidden",
            fontSize: "11.5px",
            lineHeight: "16px",
            color: "var(--muted-foreground, rgba(160, 166, 178, 0.88))",
            userSelect: "none",
            pointerEvents: "auto",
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
        });
        if (hud.parentElement !== container)
            container.appendChild(hud);

        const en = isEnglish();
        const parts = [];
        if (usage.turns > 0)
            parts.push(usage.turns + (en ? " turns" : " 轮"));
        if (usage.steps > 0)
            parts.push(usage.steps + (en ? " steps" : " 步"));
        const rate = usage.rate !== null && usage.rate !== undefined
            ? (usage.estimatedRate ? "~" : "") + Number(usage.rate).toFixed(1) + " tok/s"
            : "— tok/s";
        const leftText = (parts.length ? parts.join(" ") + " · " : "") + rate;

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

        const tipLines = [
            (en ? "Context: " : "上下文：") + compactTokens(usage.context) + " / " + (hasCap ? (usage.estimatedCapacity ? "~" : "") + compactTokens(usage.capacity) : "—") + " tok",
            (en ? "Total: " : "累计 Token：") + compactTokens(usage.total),
            (en ? "Uncached input: " : "未缓存输入：") + compactTokens(usage.rawInput),
            (en ? "Cache read: " : "缓存读取：") + compactTokens(usage.cacheRead),
            (en ? "Cache write: " : "缓存写入：") + compactTokens(usage.cacheWrite),
            (en ? "Output: " : "输出：") + compactTokens(usage.output),
        ];
        hud.title = tipLines.join("\n");

        const iconStyle = "width:13px;height:13px;flex-shrink:0;opacity:0.78;vertical-align:-2px;";
        const spanStyle = "display:inline-flex;align-items:center;gap:4px;white-space:nowrap;";
        hud.innerHTML =
            `<span style="${spanStyle}">` +
                `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="${iconStyle}">` +
                    `<path d="M12 14l4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>` +
                `</svg>` +
                `<span>${leftText}</span>` +
            `</span>` +
            `<span style="${spanStyle}">` +
                `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="${iconStyle}">` +
                    `<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14a9 3 0 0 0 18 0V5"/><path d="M3 12a9 3 0 0 0 18 0"/>` +
                `</svg>` +
                `<span>${midText}</span>` +
            `</span>` +
            `<span style="${spanStyle}color:${ringColor};font-weight:600;">` +
                `<svg viewBox="0 0 16 16" style="width:14px;height:14px;flex-shrink:0;">` +
                    `<circle cx="8" cy="8" r="${radius}" fill="none" stroke="currentColor" stroke-opacity="0.22" stroke-width="2.2"/>` +
                    `<circle cx="8" cy="8" r="${radius}" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" ` +
                        `stroke-dasharray="${circ.toFixed(2)}" stroke-dashoffset="${dashOffset.toFixed(2)}" transform="rotate(-90 8 8)"/>` +
                `</svg>` +
                `<span>${pct}</span>` +
            `</span>`;
    }

    window.__agyQuotaUpdateHud = renderHud;
    if (window.__agyQuotaLastUsage)
        renderHud(window.__agyQuotaLastUsage);
})();
