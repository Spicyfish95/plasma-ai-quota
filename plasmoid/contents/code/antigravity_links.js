(() => {
    const VERSION = "links-v2";
    if (window.__agyQuotaLinks === VERSION)
        return;
    window.__agyQuotaLinksCleanup?.();
    window.__agyQuotaLinks = VERSION;
    // Other pages (e.g. web previews) are only marked as synced; their links stay untouched.
    if (!window.electronNative)
        return;

    const MENU_ID = "agy-quota-link-menu";
    const TARGET_SELECTOR = "button[data-uri], a[href]";

    function isEnglish() {
        try {
            return window.localStorage?.getItem("antigravityHansLang") === "en";
        } catch (_e) {
            return false;
        }
    }

    function tr(zh, en) {
        return isEnglish() ? en : zh;
    }

    // Returns {kind: "file" | "web", url} for elements that point outside the app, otherwise null.
    function linkOf(target) {
        const el = target instanceof Element ? target.closest(TARGET_SELECTOR) : null;
        if (!el)
            return null;
        const raw = el.dataset?.uri || el.getAttribute("href") || "";
        if (/^file:\/\//i.test(raw))
            return { kind: "file", url: raw };
        if (/^https?:\/\//i.test(raw))
            return { kind: "web", url: raw };
        return null;
    }

    function post(action, url) {
        if (typeof window.agyQuotaOpen === "function") {
            window.agyQuotaOpen(JSON.stringify({ action, url }));
            return;
        }
        // Helper process not attached: fall back to what the app itself exposes.
        const native = window.electronNative;
        if (url.startsWith("file:")) {
            native?.revealInFilePicker?.(url);
        } else {
            native?.openExternal?.(url);
        }
    }

    function open(link) {
        if (link.kind === "web")
            window.electronNative?.openExternal ? window.electronNative.openExternal(link.url) : post("open", link.url);
        else
            post("open", link.url);
    }

    function closeMenu() {
        document.getElementById(MENU_ID)?.remove();
    }

    function showMenu(link, x, y) {
        closeMenu();
        const menu = document.createElement("div");
        menu.id = MENU_ID;
        menu.setAttribute("data-agy-hans-ui", "");
        menu.setAttribute("role", "menu");
        menu.style.cssText = "position:fixed;z-index:2147483647;min-width:180px;padding:4px;border-radius:8px;"
            + "font:13px/1.4 system-ui,sans-serif;box-shadow:0 6px 24px rgba(0,0,0,.28);"
            + "background:light-dark(#fff,#2a2b2e);color:light-dark(#202124,#e8eaed);"
            + "border:1px solid light-dark(#dadce0,#4a4c50);color-scheme:light dark;";
        const items = link.kind === "file"
            ? [
                [tr("使用默认应用打开", "Open with default app"), () => post("open", link.url)],
                [tr("在文件管理器中打开", "Reveal in file manager"), () => post("reveal", link.url)],
            ]
            : [
                [tr("在默认浏览器中打开", "Open in default browser"), () => open(link)],
                [tr("复制链接", "Copy link"), () => navigator.clipboard?.writeText(link.url)],
            ];
        for (const [label, run] of items) {
            const row = document.createElement("div");
            row.setAttribute("role", "menuitem");
            row.textContent = label;
            row.style.cssText = "padding:6px 12px;border-radius:5px;cursor:default;white-space:nowrap;";
            row.onmouseenter = () => { row.style.background = "light-dark(#e8f0fe,#3c4a63)"; };
            row.onmouseleave = () => { row.style.background = ""; };
            row.onclick = event => { event.stopPropagation(); closeMenu(); run(); };
            menu.appendChild(row);
        }
        document.body.appendChild(menu);
        const box = menu.getBoundingClientRect();
        menu.style.left = Math.max(4, Math.min(x, window.innerWidth - box.width - 4)) + "px";
        menu.style.top = Math.max(4, Math.min(y, window.innerHeight - box.height - 4)) + "px";
    }

    function onClick(event) {
        if (event.button !== 0 || !(event.ctrlKey || event.metaKey))
            return;
        const link = linkOf(event.target);
        if (!link)
            return;
        event.preventDefault();
        event.stopPropagation();
        event.stopImmediatePropagation();
        open(link);
    }

    function onContextMenu(event) {
        const link = linkOf(event.target);
        if (!link) {
            closeMenu();
            return;
        }
        event.preventDefault();
        event.stopPropagation();
        showMenu(link, event.clientX, event.clientY);
    }

    function onDismiss(event) {
        if (!event.target.closest?.("#" + MENU_ID))
            closeMenu();
    }

    function onKey(event) {
        if (event.key === "Escape")
            closeMenu();
    }

    document.addEventListener("click", onClick, true);
    document.addEventListener("contextmenu", onContextMenu, true);
    document.addEventListener("mousedown", onDismiss, true);
    document.addEventListener("keydown", onKey, true);
    window.addEventListener("blur", closeMenu);

    window.__agyQuotaLinksCleanup = () => {
        document.removeEventListener("click", onClick, true);
        document.removeEventListener("contextmenu", onContextMenu, true);
        document.removeEventListener("mousedown", onDismiss, true);
        document.removeEventListener("keydown", onKey, true);
        window.removeEventListener("blur", closeMenu);
        closeMenu();
        delete window.__agyQuotaLinks;
    };
})();
