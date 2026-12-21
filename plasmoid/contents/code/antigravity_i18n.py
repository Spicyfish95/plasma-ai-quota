import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import struct
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request


DEFAULT_CDP_PORT = 19222
DEFAULT_CODEX_CDP_PORT = 19223
OVERLAY_PATH = Path(__file__).resolve().with_name("antigravity_overlay.js")
HUD_PATH = Path(__file__).resolve().with_name("antigravity_hud.js")
OVERLAY_VERSION_PATH = Path(__file__).resolve().with_name("antigravity_overlay.version")
BUNDLED_TRANSLATIONS_PATH = Path(__file__).resolve().with_name("antigravity_translations.json")
OVERLAY_ENTRY_RE = re.compile(r'^\s*\[(?:\d+,\s*)?("(?:[^"\\]|\\.)+"),\s*("(?:[^"\\]|\\.)+")\]\s*,?\s*$', re.M)
UPSTREAM_RAW = "https://raw.githubusercontent.com/yuexps/Antigravity-Hans/main/"
UPDATE_INTERVAL_SECONDS = 24 * 3600
MAX_WS_FRAME = 64 * 1024 * 1024
LINKS_PATH = Path(__file__).resolve().with_name("antigravity_links.js")
LINKS_VERSION = "links-v2"
OPEN_BINDING = "agyQuotaOpen"


def scan_app_processes(match_substr, binary_names):
    running = False
    uid = os.getuid()
    needle = match_substr.encode("ascii")
    for process in Path("/proc").iterdir():
        if not process.name.isdecimal():
            continue
        try:
            if process.stat().st_uid != uid:
                continue
            raw_bytes = (process / "cmdline").read_bytes()
        except OSError:
            continue
        if needle not in raw_bytes.lower():
            continue
        raw = raw_bytes.decode(errors="replace")
        tokens = [token for token in raw.replace("\0", " ").split() if token]
        if not tokens or match_substr not in tokens[0].lower():
            continue
        if (Path(tokens[0]).name.lower() in binary_names
                and not any(arg.startswith(("--type=", "--import=")) for arg in tokens[1:])):
            running = True
        match = re.search(r"--remote-debugging-port(?:=|\s+)(\d+)", raw)
        if match:
            port = int(match.group(1))
            if 0 < port <= 65535:
                return True, port
    return running, None


def scan_antigravity_processes():
    return scan_app_processes("antigravity", ("antigravity", "antigravity-app"))


def find_cdp_port():
    return scan_antigravity_processes()[1]


def find_codex_cdp_port():
    return scan_app_processes("chatgpt", ("chatgpt",))[1]


def list_targets(port, timeout=1.5):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(f"http://127.0.0.1:{port}/json/list", timeout=timeout) as response:
        data = json.loads(response.read(2_000_000))
    return data if isinstance(data, list) else []


def list_app_targets(default_port, find_port, timeout=0.4):
    try:
        return list_targets(default_port, timeout=timeout)
    except (OSError, ValueError, urllib.error.URLError):
        pass
    port = find_port()
    if port is None or port == default_port:
        return []
    try:
        return list_targets(port, timeout=timeout)
    except (OSError, ValueError, urllib.error.URLError):
        return []


def is_target_page(target):
    if not isinstance(target, dict) or not target.get("webSocketDebuggerUrl"):
        return False
    if target.get("type") not in ("page", "webview", "iframe"):
        return False
    url = str(target.get("url") or "")
    if not url or url.startswith("devtools://"):
        return False
    return (
        "workbench" in url
        or url.startswith((
            "https://127.0.0.1", "https://localhost",
            "http://127.0.0.1", "http://localhost",
            "vscode-file://", "vscode-webview://", "file://",
        ))
    )


def _ws_send_text(sock, text):
    payload = text.encode("utf-8")
    mask = os.urandom(4)
    length = len(payload)
    header = bytearray([0x81])
    if length < 126:
        header.append(0x80 | length)
    elif length < 65536:
        header.append(0x80 | 126)
        header.extend(struct.pack("!H", length))
    else:
        header.append(0x80 | 127)
        header.extend(struct.pack("!Q", length))
    header.extend(mask)
    if length:
        repeated = (mask * (length // 4 + 1))[:length]
        masked = (int.from_bytes(payload, "little") ^ int.from_bytes(repeated, "little")).to_bytes(length, "little")
        sock.sendall(bytes(header) + masked)
    else:
        sock.sendall(bytes(header))


def _ws_recv_text(sock, leftover):
    def read_exact(size):
        while len(leftover) < size:
            chunk = sock.recv(max(4096, size - len(leftover)))
            if not chunk:
                raise OSError("WebSocket closed")
            leftover.extend(chunk)
        result = bytes(leftover[:size])
        del leftover[:size]
        return result

    fragments = bytearray()
    while True:
        first, second = read_exact(2)
        fin = (first & 0x80) != 0
        opcode = first & 0x0F
        masked = (second & 0x80) != 0
        length = second & 0x7F
        if length == 126:
            length = struct.unpack("!H", read_exact(2))[0]
        elif length == 127:
            length = struct.unpack("!Q", read_exact(8))[0]
        if length > MAX_WS_FRAME:
            raise OSError("WebSocket frame too large")
        mask = read_exact(4) if masked else b""
        payload = read_exact(length) if length else b""
        if masked and length:
            repeated = (mask * (length // 4 + 1))[:length]
            payload = (int.from_bytes(payload, "little") ^ int.from_bytes(repeated, "little")).to_bytes(length, "little")
        if opcode == 0x8:
            raise OSError("WebSocket closed by peer")
        if opcode == 0x9:
            sock.sendall(b"\x8a\x80" + os.urandom(4))
            continue
        if opcode in (0x1, 0x0):
            fragments.extend(payload)
            if fin:
                return fragments.decode("utf-8", errors="replace")


def ws_connect(ws_url, timeout=5.0):
    parsed = urllib.parse.urlsplit(ws_url)
    host = parsed.hostname or "127.0.0.1"
    port = parsed.port or 80
    path = parsed.path + (f"?{parsed.query}" if parsed.query else "")
    key = base64.b64encode(os.urandom(16)).decode("ascii")
    request = (
        f"GET {path} HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Upgrade: websocket\r\n"
        f"Connection: Upgrade\r\n"
        f"Sec-WebSocket-Key: {key}\r\n"
        f"Sec-WebSocket-Version: 13\r\n\r\n"
    ).encode("ascii")
    sock = socket.create_connection((host, port), timeout=timeout)
    try:
        sock.settimeout(timeout)
        sock.sendall(request)
        header = b""
        while b"\r\n\r\n" not in header:
            chunk = sock.recv(4096)
            if not chunk:
                raise OSError("Handshake failed")
            header += chunk
            if len(header) > 16384:
                raise OSError("Handshake header too large")
        head, _, trailing = header.partition(b"\r\n\r\n")
        accept = base64.b64encode(
            hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")).digest()
        ).decode("ascii")
        if f"sec-websocket-accept: {accept}".lower() not in head.decode("latin1").lower():
            raise OSError("Invalid WebSocket accept")
    except BaseException:
        sock.close()
        raise
    return sock, bytearray(trailing)


def cdp_eval(ws_url, expressions, timeout=5.0):
    sock, leftover = ws_connect(ws_url, timeout)
    with sock:
        results = []
        for req_id, (method, params) in enumerate(expressions, start=1):
            _ws_send_text(sock, json.dumps({"id": req_id, "method": method, "params": params}))
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                message = json.loads(_ws_recv_text(sock, leftover))
                if message.get("id") == req_id:
                    results.append(message.get("result"))
                    break
        return results


def config_dir():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "plasma-ai-quota"


def parse_version(text):
    return tuple(int(part) for part in re.findall(r"\d+", text))


def read_cached_meta():
    try:
        data = json.loads((config_dir() / "antigravity-overlay" / "meta.json").read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def active_overlay():
    """Return (path, version): the downloaded upstream overlay if newer than the bundled one."""
    bundled = OVERLAY_VERSION_PATH.read_text(encoding="utf-8").strip()
    cached = config_dir() / "antigravity-overlay" / "overlay.js"
    version = str(read_cached_meta().get("version", ""))
    if version and cached.is_file() and parse_version(version) > parse_version(bundled):
        return cached, version
    return OVERLAY_PATH, bundled


def fetch_upstream(name, limit):
    opener = urllib.request.build_opener()
    with opener.open(urllib.request.Request(UPSTREAM_RAW + name, headers={"User-Agent": "plasma-ai-quota"}), timeout=20) as response:
        return response.read(limit)


def valid_overlay(source):
    if len(source) < 100_000 or not source.startswith("(() =>") or "__antigravityZhPatchInstalled" not in source:
        return False
    node = shutil.which("node")
    if node is None:
        return True
    return subprocess.run([node, "--check", "-"], input=source.encode("utf-8"),
                          capture_output=True, timeout=20).returncode == 0


def write_atomic(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    temporary.write_bytes(data)
    os.replace(temporary, path)


def preserved_translations_path():
    return config_dir() / "antigravity-overlay" / "preserved.json"


def load_json_dict(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def extract_overlay_translations(source):
    entries = {}
    for match in OVERLAY_ENTRY_RE.finditer(source):
        try:
            key = json.loads(match.group(1))
            value = json.loads(match.group(2))
        except ValueError:
            continue
        if isinstance(key, str) and isinstance(value, str) and key.strip():
            entries[key.strip()] = value
    return entries


def check_overlay_update(force=False):
    """Check upstream Antigravity-Hans for a newer overlay and cache it. Returns a status dict."""
    meta = read_cached_meta()
    active_path, current = active_overlay()
    if not force and time.time() - float(meta.get("checked_at", 0)) < UPDATE_INTERVAL_SECONDS:
        return {"status": "skipped", "current": current}
    meta_path = config_dir() / "antigravity-overlay" / "meta.json"
    try:
        latest = fetch_upstream("VERSION", 64).decode("utf-8").strip()
        if not re.fullmatch(r"v?\d+(\.\d+)*", latest):
            raise ValueError("bad upstream version")
        if parse_version(latest) <= parse_version(current):
            write_atomic(meta_path, json.dumps({**meta, "checked_at": time.time()}).encode("utf-8"))
            return {"status": "current", "current": current, "latest": latest}
        source = fetch_upstream("resources/antigravity-hans-overlay.js", 5_000_000).decode("utf-8")
        if not valid_overlay(source):
            raise ValueError("invalid upstream overlay")
    except (OSError, ValueError, subprocess.SubprocessError):
        # A failed check also counts, so automatic checks stay at one attempt per interval.
        write_atomic(meta_path, json.dumps({**meta, "checked_at": time.time()}).encode("utf-8"))
        raise
    upstream_keys = {key.lower() for key in extract_overlay_translations(source)}
    local_entries = extract_overlay_translations(active_path.read_text(encoding="utf-8"))
    preserved = {
        key.strip(): value
        for key, value in {**load_json_dict(preserved_translations_path()), **local_entries}.items()
        if isinstance(key, str) and isinstance(value, str) and key.strip() and key.strip().lower() not in upstream_keys
    }
    write_atomic(meta_path.with_name("overlay.js"), source.encode("utf-8"))
    write_atomic(preserved_translations_path(), json.dumps(preserved, ensure_ascii=False, indent=2).encode("utf-8"))
    write_atomic(meta_path, json.dumps({"version": latest, "checked_at": time.time()}).encode("utf-8"))
    return {"status": "updated", "current": current, "latest": latest, "preserved": len(preserved)}


def load_extra_dict():
    return load_json_dict(config_dir() / "antigravity-translations.json")


def build_script(lang, *, force_lang=False):
    overlay = active_overlay()[0].read_text(encoding="utf-8")
    hud = HUD_PATH.read_text(encoding="utf-8")
    links = LINKS_PATH.read_text(encoding="utf-8")
    upstream_keys = {key.lower() for key in extract_overlay_translations(overlay)}
    merged = {}
    for source_dict in (load_json_dict(preserved_translations_path()), load_json_dict(BUNDLED_TRANSLATIONS_PATH)):
        for key, value in source_dict.items():
            if isinstance(key, str) and isinstance(value, str) and key.strip() and key.strip().lower() not in upstream_keys:
                merged[key.strip()] = value
    for key, value in load_extra_dict().items():
        if isinstance(key, str) and isinstance(value, str) and key.strip():
            merged[key.strip()] = value
    custom_pairs = [[key, value] for key, value in merged.items()]
    prelude = (
        f"window.__antigravityZhCustom = {json.dumps(custom_pairs, ensure_ascii=False)};\n"
        # No Hans bridge here: the entry position is only the saved page preference, default title bar.
        "try { const pos = window.localStorage?.getItem('antigravityHansEntryPos'); window.__antigravityHansEntryPos = pos === 'floating' ? 'floating' : 'titlebar'; } catch (_e) { window.__antigravityHansEntryPos = 'titlebar'; }\n"
        + (
            f"try {{ window.localStorage?.setItem('antigravityHansLang', {json.dumps(lang)}); }} catch (_e) {{}}\n"
            if force_lang else
            f"try {{ if (!window.localStorage?.getItem('antigravityHansLang')) window.localStorage?.setItem('antigravityHansLang', {json.dumps(lang)}); }} catch (_e) {{}}\n"
        )
    )
    postlude = (
        f"\nif (typeof window.__antigravityZhSetLang === 'function') window.__antigravityZhSetLang({json.dumps(lang)});\n"
        if force_lang else ""
    )
    return prelude + overlay + "\n" + hud + "\n" + links + postlude


def try_fast_sync(ws_url, hud_expr):
    check = (
        f"(() => {{ if (!window.__antigravityZhPatchInstalled || typeof window.__agyQuotaUpdateHud !== 'function' || window.__agyQuotaLinks !== '{LINKS_VERSION}') return false; {hud_expr} return true; }})()"
        if hud_expr else
        f"Boolean(window.__antigravityZhPatchInstalled && window.__agyQuotaUpdateHud && window.__agyQuotaLinks === '{LINKS_VERSION}')"
    )
    responses = cdp_eval(ws_url, [
        ("Runtime.evaluate", {"expression": check, "returnByValue": True, "silent": True}),
    ], timeout=2.0)
    return bool(responses and isinstance(responses[0], dict)
                and responses[0].get("result", {}).get("value") is True)


def apply_language(port, lang, *, force_lang=False, only_if_missing=False, send_hud=False, usage=None):
    targets = [target for target in list_targets(port) if is_target_page(target)]
    if not targets:
        return 0
    script = None
    hud_expr = (f"window.__agyQuotaUpdateHud({json.dumps(usage, ensure_ascii=False)});"
                if send_hud else None)
    applied = 0
    for target in targets:
        ws_url = target["webSocketDebuggerUrl"]
        try:
            if only_if_missing and try_fast_sync(ws_url, hud_expr):
                applied += 1
                continue
            if script is None:
                script = build_script(lang, force_lang=force_lang)
            commands = [
                ("Page.addScriptToEvaluateOnNewDocument", {"source": script}),
                ("Runtime.evaluate", {"expression": script, "silent": True}),
            ]
            if hud_expr:
                commands.append(("Runtime.evaluate", {"expression": f"if (typeof window.__agyQuotaUpdateHud === 'function') {hud_expr}", "silent": True}))
            cdp_eval(ws_url, commands)
            applied += 1
        except (OSError, ValueError):
            continue
    if applied:
        import antigravity_opener
        antigravity_opener.ensure_running(port)
    return applied


def wait_and_apply(port, lang, timeout=15.0):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            applied = apply_language(port, lang)
            if applied > 0:
                return applied
        except (OSError, ValueError, urllib.error.URLError):
            pass
        time.sleep(0.35)
    return 0


def cdp_user_data_dir():
    # Chromium 136+ ignores --remote-debugging-port when the user data dir is the default one.
    # A symlink to the real dir keeps the same data under a non-default path.
    link = config_dir() / "antigravity-userdata"
    link.parent.mkdir(parents=True, exist_ok=True)
    if not link.is_symlink():
        link.symlink_to(Path.home() / ".config" / "Antigravity")
    return link


def launch_with_cdp(lang, port):
    running, existing_port = scan_antigravity_processes()
    if existing_port is not None:
        subprocess.Popen(["/usr/bin/kstart", "--application", "antigravity"],
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        applied = wait_and_apply(existing_port, lang, timeout=5.0)
        return {"ok": applied > 0, "lang": lang, "port": existing_port, "targets": applied,
                **({} if applied > 0 else {"error": "no_targets"})}
    if running:
        subprocess.Popen(["/usr/bin/kstart", "--application", "antigravity"],
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        return {"ok": False, "error": "restart_needed"}

    executable = "/usr/bin/antigravity"
    if not os.access(executable, os.X_OK):
        return {"ok": False, "error": "antigravity_missing"}
    subprocess.Popen(
        [executable, f"--user-data-dir={cdp_user_data_dir()}",
         "--remote-debugging-address=127.0.0.1", f"--remote-debugging-port={port}"],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    applied = wait_and_apply(port, lang, timeout=15.0)
    return {"ok": applied > 0, "lang": lang, "port": port, "targets": applied,
            **({} if applied > 0 else {"error": "no_targets"})}


def is_codex_target_page(target):
    if not isinstance(target, dict) or not target.get("webSocketDebuggerUrl"):
        return False
    if target.get("type") not in ("page", "webview"):
        return False
    url = str(target.get("url") or "")
    return bool(url) and not url.startswith(("devtools://", "data:", "about:"))


def apply_codex_hud(port, usage):
    targets = [target for target in list_targets(port) if is_codex_target_page(target)]
    if not targets:
        return 0
    hud_expr = f"window.__agyQuotaUpdateHud({json.dumps(usage, ensure_ascii=False)});"
    script = None
    applied = 0
    for target in targets:
        ws_url = target["webSocketDebuggerUrl"]
        try:
            fast = ("(() => { if (window.__agyQuotaCodexStatusRow !== 'centered-v7' || "
                    "typeof window.__agyQuotaUpdateHud !== 'function') return false; "
                    f"{hud_expr} return true; }})()")
            responses = cdp_eval(ws_url, [
                ("Runtime.evaluate", {"expression": fast, "returnByValue": True, "silent": True}),
            ], timeout=2.0)
            if responses and isinstance(responses[0], dict) and responses[0].get("result", {}).get("value") is True:
                applied += 1
                continue
            if script is None:
                script = "window.__agyQuotaAppName = 'Codex';\n" + HUD_PATH.read_text(encoding="utf-8")
            cdp_eval(ws_url, [
                ("Page.addScriptToEvaluateOnNewDocument", {"source": script}),
                ("Runtime.evaluate", {"expression": script, "silent": True}),
                ("Runtime.evaluate", {"expression": f"if (typeof window.__agyQuotaUpdateHud === 'function') {hud_expr}", "silent": True}),
            ])
            applied += 1
        except (OSError, ValueError):
            continue
    return applied


def main():
    parser = argparse.ArgumentParser(description="Launch Antigravity with live EN/ZH UI switching")
    parser.add_argument("action", choices=("launch", "set", "ensure", "hud", "codex-hud", "update"))
    parser.add_argument("lang", nargs="?", choices=("zh", "en"), default="zh")
    parser.add_argument("--port", type=int, default=DEFAULT_CDP_PORT)
    parser.add_argument("--usage", help="JSON session usage payload for in-app HUD")
    parser.add_argument("--force", action="store_true", help="check upstream even if checked recently")
    parser.add_argument("--request-id", help=argparse.SUPPRESS)
    args = parser.parse_args()

    try:
        if args.action == "codex-hud":
            port = find_codex_cdp_port()
            if port is None:
                result = {"ok": False, "error": "no_cdp"}
            else:
                usage = json.loads(args.usage) if args.usage else None
                applied = apply_codex_hud(port, usage)
                result = {"ok": applied > 0, "port": port, "targets": applied,
                          **({} if applied > 0 else {"error": "no_targets"})}
        elif args.action == "update":
            result = {"ok": True, **check_overlay_update(args.force)}
            port = find_cdp_port()
            if result["status"] == "updated" and port is not None:
                apply_language(port, args.lang)
        elif args.action == "launch":
            result = launch_with_cdp(args.lang, args.port)
        else:
            port = find_cdp_port()
            if port is None:
                result = {"ok": False, "error": "no_cdp"}
            elif args.action == "set":
                applied = apply_language(port, args.lang, force_lang=True)
                result = {"ok": applied > 0, "lang": args.lang, "port": port, "targets": applied,
                          **({} if applied > 0 else {"error": "no_targets"})}
            elif args.action == "ensure":
                applied = apply_language(port, args.lang, only_if_missing=True)
                result = {"ok": applied > 0, "lang": args.lang, "port": port, "targets": applied,
                          **({} if applied > 0 else {"error": "no_targets"})}
            else:
                usage = json.loads(args.usage) if args.usage else None
                applied = apply_language(port, args.lang, only_if_missing=True, send_hud=True, usage=usage)
                result = {"ok": applied > 0, "lang": args.lang, "port": port, "targets": applied,
                          **({} if applied > 0 else {"error": "no_targets"})}
    except (OSError, ValueError, urllib.error.URLError, subprocess.SubprocessError):
        result = {"ok": False, "error": "update_error" if args.action == "update" else "cdp_error"}
    print(json.dumps(result, ensure_ascii=True))


if __name__ == "__main__":
    main()
