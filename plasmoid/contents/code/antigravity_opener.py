"""Open files from Antigravity's conversation on request of the injected links script.

The page calls the CDP binding ``agyQuotaOpen``; this helper listens for it and runs the
system opener. It lives only while Antigravity's debug port is reachable.
"""
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import threading
import time
import urllib.parse

import antigravity_i18n as i18n

LOCK_PATH = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp") / "plasma-ai-quota-opener.lock"
IDLE_EXIT_SECONDS = 30


def local_path(url):
    parts = urllib.parse.urlsplit(url)
    if parts.scheme != "file" or parts.netloc not in ("", "localhost"):
        return None
    path = Path(urllib.parse.unquote(parts.path))
    if not path.exists() or path.suffix == ".desktop":
        return None
    return path


def quiet(command, timeout=10):
    return subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                          stderr=subprocess.DEVNULL, timeout=timeout).returncode == 0


def reveal(path):
    items = f"['{path.resolve().as_uri()}']"
    shown = quiet(["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1",
                   "--object-path", "/org/freedesktop/FileManager1",
                   "--method", "org.freedesktop.FileManager1.ShowItems", items, ""])
    if not shown:
        quiet(["xdg-open", str(path if path.is_dir() else path.parent)])


def handle(payload):
    request = json.loads(payload)
    if not isinstance(request, dict):
        return
    path = local_path(str(request.get("url") or ""))
    if path is None:
        return
    if request.get("action") == "reveal":
        reveal(path)
    elif not quiet(["xdg-open", str(path)]):
        # No application is associated with this file: show it in the file manager instead.
        reveal(path)


def serve_target(ws_url, rejected, target_id):
    sock, leftover = i18n.ws_connect(ws_url)
    with sock:
        def call(req_id, method, params):
            i18n._ws_send_text(sock, json.dumps({"id": req_id, "method": method, "params": params}))
            while True:
                message = json.loads(i18n._ws_recv_text(sock, leftover))
                if message.get("id") == req_id:
                    return message.get("result")

        first_party = call(1, "Runtime.evaluate", {"expression": "Boolean(window.electronNative)", "returnByValue": True})
        if not (first_party or {}).get("result", {}).get("value"):
            rejected.add(target_id)
            return
        call(2, "Runtime.addBinding", {"name": i18n.OPEN_BINDING})
        sock.settimeout(None)
        while True:
            message = json.loads(i18n._ws_recv_text(sock, leftover))
            params = message.get("params") or {}
            if message.get("method") == "Runtime.bindingCalled" and params.get("name") == i18n.OPEN_BINDING:
                try:
                    handle(params.get("payload") or "{}")
                except (ValueError, OSError, subprocess.SubprocessError):
                    pass


def serve_quietly(ws_url, rejected, target_id):
    try:
        serve_target(ws_url, rejected, target_id)
    except (OSError, ValueError):
        pass


def run(port):
    lock = LOCK_PATH.open("w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return
    attached = {}
    rejected = set()
    idle_since = time.monotonic()
    while time.monotonic() - idle_since < IDLE_EXIT_SECONDS:
        try:
            targets = [t for t in i18n.list_targets(port) if i18n.is_target_page(t)]
        except (OSError, ValueError):
            targets = []
        if targets:
            idle_since = time.monotonic()
        for target in targets:
            thread = attached.get(target["id"])
            if target["id"] not in rejected and (thread is None or not thread.is_alive()):
                thread = threading.Thread(target=serve_quietly, daemon=True,
                                          args=(target["webSocketDebuggerUrl"], rejected, target["id"]))
                attached[target["id"]] = thread
                thread.start()
        time.sleep(2)


def is_running():
    with LOCK_PATH.open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            return True
        return False


def ensure_running(port):
    if is_running():
        return
    subprocess.Popen([sys.executable, "-B", str(Path(__file__).resolve()), str(port)],
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     start_new_session=True)


if __name__ == "__main__":
    run(int(sys.argv[1]))
