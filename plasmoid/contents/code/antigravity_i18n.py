import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import socket
import struct
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request


DEFAULT_CDP_PORT = 19222
OVERLAY_PATH = Path(__file__).resolve().with_name("antigravity_overlay.js")


def scan_antigravity_processes():
    running = False
    for process in Path("/proc").iterdir():
        if not process.name.isdecimal():
            continue
        try:
            if process.stat().st_uid != os.getuid():
                continue
            arguments = (process / "cmdline").read_bytes().decode(errors="replace").split("\0")
        except OSError:
            continue
        if not arguments or "antigravity" not in arguments[0].lower():
            continue
        binary = Path(arguments[0]).name.lower()
        if binary == "antigravity":
            running = True
        for index, arg in enumerate(arguments[1:], start=1):
            if arg.startswith("--remote-debugging-port="):
                port = arg.split("=", 1)[1]
                if port.isdecimal() and 0 < int(port) <= 65535:
                    return True, int(port)
            elif arg == "--remote-debugging-port" and index + 1 < len(arguments):
                port = arguments[index + 1]
                if port.isdecimal() and 0 < int(port) <= 65535:
                    return True, int(port)
    return running, None


def find_cdp_port():
    return scan_antigravity_processes()[1]


def list_targets(port, timeout=1.5):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(f"http://127.0.0.1:{port}/json/list", timeout=timeout) as response:
        data = json.loads(response.read(2_000_000))
    return data if isinstance(data, list) else []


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
        or url.startswith(("vscode-file://", "vscode-webview://", "file://", "http://127.0.0.1", "http://localhost"))
    )


def _recv_exact(sock, size):
    chunks = bytearray()
    while len(chunks) < size:
        chunk = sock.recv(size - len(chunks))
        if not chunk:
            raise OSError("WebSocket closed")
        chunks.extend(chunk)
    return bytes(chunks)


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
    masked = bytes(byte ^ mask[index & 3] for index, byte in enumerate(payload))
    sock.sendall(bytes(header) + masked)


def _ws_recv_text(sock):
    while True:
        first, second = _recv_exact(sock, 2)
        opcode = first & 0x0F
        masked = (second & 0x80) != 0
        length = second & 0x7F
        if length == 126:
            length = struct.unpack("!H", _recv_exact(sock, 2))[0]
        elif length == 127:
            length = struct.unpack("!Q", _recv_exact(sock, 8))[0]
        mask = _recv_exact(sock, 4) if masked else b""
        payload = _recv_exact(sock, length) if length else b""
        if masked:
            payload = bytes(byte ^ mask[index & 3] for index, byte in enumerate(payload))
        if opcode == 0x8:
            raise OSError("WebSocket closed by peer")
        if opcode == 0x9:
            sock.sendall(b"\x8a\x80" + os.urandom(4))
            continue
        if opcode in (0x1, 0x0):
            return payload.decode("utf-8", errors="replace")


def cdp_eval(ws_url, expressions, timeout=3.0):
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

    with socket.create_connection((host, port), timeout=timeout) as sock:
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
        accept = base64.b64encode(
            hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")).digest()
        ).decode("ascii")
        if f"sec-websocket-accept: {accept}".lower() not in header.decode("latin1").lower():
            raise OSError("Invalid WebSocket accept")

        for req_id, (method, params) in enumerate(expressions, start=1):
            _ws_send_text(sock, json.dumps({"id": req_id, "method": method, "params": params}))
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                message = json.loads(_ws_recv_text(sock))
                if message.get("id") == req_id:
                    break


def load_extra_dict():
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    custom_path = config_home / "plasma-ai-quota" / "antigravity-translations.json"
    try:
        data = json.loads(custom_path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def build_script(lang):
    template = OVERLAY_PATH.read_text(encoding="utf-8")
    return (
        template
        .replace("__INIT_LANG__", json.dumps(lang))
        .replace("__EXTRA_DICT__", json.dumps(load_extra_dict(), ensure_ascii=False))
    )


def apply_language(port, lang):
    targets = [target for target in list_targets(port) if is_target_page(target)]
    if not targets:
        return 0
    script = build_script(lang)
    applied = 0
    for target in targets:
        ws_url = target["webSocketDebuggerUrl"]
        try:
            cdp_eval(ws_url, [
                ("Page.addScriptToEvaluateOnNewDocument", {"source": script}),
                ("Runtime.evaluate", {"expression": script, "silent": True}),
            ])
            applied += 1
        except (OSError, ValueError):
            continue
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


def launch_with_cdp(lang, port):
    running, existing_port = scan_antigravity_processes()
    if existing_port is not None:
        subprocess.Popen(["/usr/bin/kstart", "--application", "antigravity"],
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        applied = wait_and_apply(existing_port, lang, timeout=5.0)
        return {"ok": True, "lang": lang, "port": existing_port, "targets": applied}
    if running:
        subprocess.Popen(["/usr/bin/kstart", "--application", "antigravity"],
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         start_new_session=True)
        return {"ok": False, "error": "restart_needed"}

    executable = "/usr/bin/antigravity"
    if not os.access(executable, os.X_OK):
        return {"ok": False, "error": "antigravity_missing"}
    subprocess.Popen(
        [executable, "--remote-debugging-address=127.0.0.1", f"--remote-debugging-port={port}"],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    applied = wait_and_apply(port, lang, timeout=15.0)
    return {"ok": True, "lang": lang, "port": port, "targets": applied}


def main():
    parser = argparse.ArgumentParser(description="Launch Antigravity with live EN/ZH UI switching")
    parser.add_argument("action", choices=("launch", "set"))
    parser.add_argument("lang", choices=("zh", "en"))
    parser.add_argument("--port", type=int, default=DEFAULT_CDP_PORT)
    parser.add_argument("--request-id", help=argparse.SUPPRESS)
    args = parser.parse_args()

    try:
        if args.action == "launch":
            result = launch_with_cdp(args.lang, args.port)
        else:
            port = find_cdp_port()
            if port is None:
                result = {"ok": False, "error": "no_cdp"}
            else:
                applied = apply_language(port, args.lang)
                result = {"ok": applied > 0, "lang": args.lang, "port": port, "targets": applied,
                          **({} if applied > 0 else {"error": "no_targets"})}
    except (OSError, ValueError, urllib.error.URLError):
        result = {"ok": False, "error": "cdp_error"}
    print(json.dumps(result, ensure_ascii=True))


if __name__ == "__main__":
    main()
