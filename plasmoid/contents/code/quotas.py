import argparse
import concurrent.futures
from datetime import datetime
import json
import math
import os
from pathlib import Path
import re
import selectors
import shutil
import signal
import ssl
import stat
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request


class QuotaError(Exception):
    pass


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, stream, code, message, headers, new_url):
        return None


def number(value):
    if isinstance(value, bool):
        return None
    try:
        result = float(value)
    except (TypeError, ValueError, OverflowError):
        return None
    return result if math.isfinite(result) else None


def text(value):
    if isinstance(value, str):
        return value.strip()[:160]
    if number(value) is not None:
        return str(value)[:160]
    return ""


def reset_time(value):
    numeric = number(value)
    if numeric is not None:
        return numeric if 0 < numeric < 253402300800 else None
    if isinstance(value, str):
        try:
            parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
            return parsed.timestamp() if parsed.tzinfo is not None else None
        except (ValueError, OverflowError, OSError):
            pass
    return None


def row(label, *, remaining=None, value="", reset=None):
    return {"label": label, "remaining": remaining, "value": value, "reset": reset_time(reset)}


def balance_row(label, amount, currency="", reset=None):
    return {**row(label, reset=reset), "balance": amount, "currency": currency}


def percent(value):
    return round(max(0, min(100, value)), 2)


def get(data, *parts):
    for part in parts:
        if isinstance(data, dict):
            data = data.get(part)
        elif isinstance(data, list) and re.fullmatch(r"[0-9]{1,6}", part):
            index = int(part)
            data = data[index] if index < len(data) else None
        else:
            return None
    return data


def request_json(url, headers, *, body=None, local=False, timeout=6):
    handlers = [NoRedirect()]
    if local:
        handlers += [urllib.request.ProxyHandler({}),
                     urllib.request.HTTPSHandler(context=ssl._create_unverified_context())]
    opener = urllib.request.build_opener(*handlers)
    request = urllib.request.Request(url, data=body, headers=headers)
    try:
        with opener.open(request, timeout=timeout) as response:
            payload = response.read(2_000_001)
    except urllib.error.HTTPError as error:
        error.close()
        if error.code in (401, 403):
            raise QuotaError("unauthorized") from None
        raise QuotaError(f"HTTP {error.code}") from None
    except (OSError, ValueError, UnicodeError):
        raise QuotaError("connection") from None
    if len(payload) > 2_000_000:
        raise QuotaError("invalid_response")
    try:
        return json.loads(payload)
    except (ValueError, RecursionError):
        raise QuotaError("invalid_response") from None


def codex_environment():
    environment = os.environ.copy()
    proxies = urllib.request.getproxies_environment()
    if proxies.get("https") or proxies.get("all"):
        return environment
    resolver = shutil.which("proxy")
    if not resolver:
        return environment
    try:
        result = subprocess.run([resolver, "https://chatgpt.com/backend-api/wham/usage"],
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                text=True, timeout=3, check=True)
    except (OSError, subprocess.SubprocessError):
        return environment
    for route in result.stdout.split():
        if route == "direct://":
            break
        parsed = urllib.parse.urlsplit(route)
        if parsed.scheme in ("http", "https", "socks5", "socks5h") and parsed.hostname:
            environment["HTTPS_PROXY"] = route
            break
    return environment


def codex_rpc(executable):
    environment = codex_environment()
    deadline = time.monotonic() + 12
    try:
        process = subprocess.Popen([executable, "app-server"], stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=environment)
    except OSError:
        raise QuotaError("codex_missing") from None
    buffer = b""
    try:
        with selectors.DefaultSelector() as selector:
            selector.register(process.stdout, selectors.EVENT_READ)

            def send(message):
                process.stdin.write(json.dumps({"jsonrpc": "2.0", **message}).encode() + b"\n")
                process.stdin.flush()

            def result_for(request_id):
                nonlocal buffer
                while time.monotonic() < deadline:
                    line, separator, rest = buffer.partition(b"\n")
                    if separator:
                        buffer = rest
                        try:
                            message = json.loads(line)
                        except (ValueError, RecursionError):
                            continue
                        if get(message, "id") == request_id:
                            if "result" in message:
                                return message["result"]
                            diagnostic = text(get(message, "error", "message")).lower()
                            if any(word in diagnostic for word in ("auth", "login", "sign", "chatgpt", "api key")):
                                raise QuotaError("codex_login")
                            raise QuotaError("codex_rpc")
                        continue
                    if not selector.select(max(0, deadline - time.monotonic())):
                        break
                    chunk = os.read(process.stdout.fileno(), 65536)
                    if not chunk or len(buffer) + len(chunk) > 2_000_000:
                        raise QuotaError("codex_rpc")
                    buffer += chunk
                raise QuotaError("timeout")

            send({"id": 1, "method": "initialize", "params": {
                "clientInfo": {"name": "plasma_ai_quota", "title": "Plasma AI Quota", "version": "0.2.0"},
            }})
            result_for(1)
            send({"method": "initialized"})
            send({"id": 2, "method": "account/read", "params": {"refreshToken": False}})
            if get(result_for(2), "account", "type") != "chatgpt":
                raise QuotaError("inactive")
            send({"id": 3, "method": "account/rateLimits/read"})
            return result_for(3)
    except OSError:
        raise QuotaError("codex_rpc") from None
    finally:
        if process.poll() is None:
            process.kill()
        process.wait()
        process.stdin.close()
        process.stdout.close()


def codex_rows(payload):
    legacy = get(payload, "rateLimits")
    buckets = get(payload, "rateLimitsByLimitId")
    buckets = dict(buckets) if isinstance(buckets, dict) else {}
    main_id = text(get(legacy, "limitId")) or "codex"
    if isinstance(legacy, dict):
        buckets.setdefault(main_id, legacy)
    rows = []
    for bucket_id, bucket in sorted(buckets.items(), key=lambda pair: (pair[0] != main_id, pair[0])):
        name = text(get(bucket, "limitName")) or bucket_id
        for key, fallback in (("primary", "codex_primary"), ("secondary", "codex_secondary")):
            window = get(bucket, key)
            used = number(get(window, "usedPercent"))
            if used is None:
                continue
            rows.append({**row(fallback, remaining=percent(100 - used), reset=get(window, "resetsAt")),
                         "minutes": number(get(window, "windowDurationMins")),
                         "bucket": "" if bucket_id == "codex" else name, "labelKey": True})
    credits = get(legacy, "credits") or get(buckets, main_id, "credits")
    balance = text(get(credits, "balance"))
    if get(credits, "unlimited") is True:
        rows.append({**row("codex_credits"), "labelKey": True, "valueKey": "unlimited"})
    elif balance:
        rows.append({**row("codex_credits", value=balance), "labelKey": True})
    return rows


def codex_usage():
    executable = shutil.which("codex")
    if not executable and os.access("/usr/lib/chatgpt/resources/codex", os.X_OK):
        executable = "/usr/lib/chatgpt/resources/codex"
    if not executable:
        raise QuotaError("inactive")
    rows = codex_rows(codex_rpc(executable))
    home = Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex").expanduser()
    return rows + codex_local_usage_rows(home, time.time())


USAGE_KEYS = ("num_model_requests", "input_tokens", "output_tokens", "input_cached_tokens")
CODEX_TOKEN_FIELDS = ("input_tokens", "output_tokens", "cached_input_tokens")


def usage_rows(totals):
    return [{**row(metric, value=f"{totals[metric]:,}"), "labelKey": True, "usage24h": True, "count": totals[metric]}
            for metric in USAGE_KEYS if metric in totals]


def codex_local_usage_rows(home, now):
    cutoff = now - 86400
    totals = dict.fromkeys(USAGE_KEYS, 0)
    seen = set()
    has_cache = False
    for folder in ("sessions", "archived_sessions"):
        for path in (home / folder).rglob("rollout-*.jsonl"):
            try:
                if path.name in seen or path.stat().st_mtime < cutoff:
                    continue
                with path.open(encoding="utf-8", errors="replace") as stream:
                    seen.add(path.name)
                    previous = None
                    for line in stream:
                        if '"token_count"' not in line:
                            continue
                        try:
                            event = json.loads(line)
                        except (ValueError, RecursionError):
                            continue
                        if get(event, "type") != "event_msg" or get(event, "payload", "type") != "token_count":
                            continue
                        info = get(event, "payload", "info")
                        current = tuple(get(info, "total_token_usage", field) for field in CODEX_TOKEN_FIELDS)
                        if any(type(value) is not int or value < 0 for value in current[:2]):
                            continue
                        cache_present = type(current[2]) is int and current[2] >= 0
                        current = (*current[:2], current[2] if cache_present else 0)
                        if current == previous:
                            continue
                        if previous is not None and all(value >= old for value, old in zip(current, previous)):
                            delta = tuple(value - old for value, old in zip(current, previous))
                        else:
                            last = tuple(get(info, "last_token_usage", field) for field in CODEX_TOKEN_FIELDS)
                            delta = tuple(min(value, total) if type(value) is int and value >= 0 else 0
                                          for value, total in zip(last, current))
                        previous = current
                        stamp = reset_time(get(event, "timestamp"))
                        if stamp is None or not cutoff <= stamp <= now or not any(delta):
                            continue
                        totals["num_model_requests"] += 1
                        for metric, amount in zip(USAGE_KEYS[1:], delta):
                            totals[metric] += amount
                        has_cache = has_cache or cache_present
            except OSError:
                continue
    if not totals["num_model_requests"]:
        return []
    if not has_cache:
        del totals["input_cached_tokens"]
    return usage_rows(totals)


def flags(arguments):
    result = {}
    for index, argument in enumerate(arguments):
        if not argument.startswith("--"):
            continue
        key, separator, value = argument.partition("=")
        if separator:
            result[key] = value
        elif index + 1 < len(arguments) and not arguments[index + 1].startswith("--"):
            result[key] = arguments[index + 1]
    return result


def process_ports(process):
    inodes = set()
    for descriptor in (process / "fd").iterdir():
        try:
            link = os.readlink(descriptor)
        except OSError:
            continue
        if link.startswith("socket:["):
            inodes.add(link[8:-1])
    ports = set()
    for table in ("tcp", "tcp6"):
        try:
            connections = (process / "net" / table).read_text().splitlines()
        except OSError:
            continue
        for connection in connections[1:]:
            fields = connection.split()
            if len(fields) > 9 and fields[3] == "0A" and fields[9] in inodes:
                ports.add(int(fields[1].split(":")[1], 16))
    return sorted(ports)


def antigravity_hubs():
    directory = Path.home() / ".gemini" / "antigravity" / "daemon"
    hubs = {}
    for path in directory.glob("hub_*.json"):
        try:
            descriptor = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
            with os.fdopen(descriptor, "rb") as stream:
                mode = os.fstat(stream.fileno())
                if not stat.S_ISREG(mode.st_mode) or mode.st_uid != os.getuid() or mode.st_mode & 0o077:
                    continue
                hub = json.loads(stream.read(16385))
            pid = get(hub, "pid")
            token = get(hub, "csrfToken")
            if type(pid) is not int or pid <= 0 or not isinstance(token, str) or not re.fullmatch(r"[!-~]{1,512}", token):
                continue
            endpoints = hubs.setdefault(pid, [])
            for scheme in ("https", "http"):
                port = get(hub, scheme + "Port")
                if type(port) is int and 0 < port <= 65535:
                    endpoints.append((scheme, port, token))
        except (OSError, ValueError, RecursionError):
            continue
    return hubs


def antigravity_endpoints():
    endpoints = []
    hubs = antigravity_hubs()
    processes = sorted(Path("/proc").iterdir(), key=lambda path: int(path.name) if path.name.isdecimal() else 0,
                       reverse=True)
    for process in processes:
        if not process.name.isdecimal():
            continue
        try:
            if process.stat().st_uid != os.getuid():
                continue
            arguments = (process / "cmdline").read_bytes().decode(errors="replace").split("\0")
            binary = Path(arguments[0].lower())
            options = flags(arguments[1:])
            app_data = options.get("--app_data_dir", "").lower()
            desktop = (binary.name.startswith("language_server") and
                       (any("antigravity" in part for part in binary.parts[:-1]) or "antigravity" in app_data))
            cli = binary.name in ("agy", "antigravity-cli", "antigravity_cli")
            token = options.get("--csrf_token", "")
            if not cli and not (desktop and (token or int(process.name) in hubs)):
                continue
            ports = process_ports(process)
        except (OSError, ValueError):
            continue
        if desktop:
            endpoints.extend(endpoint for endpoint in hubs.get(int(process.name), []) if endpoint[1] in ports)
        if token or cli:
            for port in ports:
                endpoints.extend((scheme, port, token) for scheme in ("https", "http"))
    return list(dict.fromkeys(endpoints))


def antigravity_rows(payload):
    code = get(payload, "code")
    if code is not None and str(code).lower() not in ("0", "ok", "success"):
        return []
    summary = get(payload, "response") or get(payload, "summary") or payload
    groups = get(summary, "groups")
    rows = []
    if isinstance(groups, list):
        for group in groups:
            name = text(get(group, "displayName") or get(group, "name"))
            buckets = get(group, "buckets")
            if not isinstance(buckets, list):
                continue
            group_rows = []
            for bucket in buckets:
                fraction = number(get(bucket, "remainingFraction"))
                if fraction is None:
                    fraction = number(get(bucket, "remaining", "remainingFraction"))
                if fraction is None or get(bucket, "disabled") is True:
                    continue
                label = text(get(bucket, "displayName") or get(bucket, "name") or
                             get(bucket, "bucketId") or get(bucket, "id"))
                metric = row(label or name or "Antigravity", remaining=percent(fraction * 100),
                             reset=get(bucket, "resetTime"))
                if name:
                    metric["quotaGroup"] = name
                group_rows.append(metric)
            rows.extend(sorted(group_rows, key=lambda metric: not re.search(
                r"\b(?:five[\s_-]*hour|5[\s_-]*h(?:our)?)\b", metric["label"], re.IGNORECASE)))
    if rows:
        return rows
    models = get(payload, "userStatus", "cascadeModelConfigData", "clientModelConfigs")
    if not isinstance(models, list):
        models = get(payload, "clientModelConfigs")
    seen = set()
    for model in models if isinstance(models, list) else []:
        label = text(get(model, "label") or get(model, "modelOrAlias", "model"))
        identity = text(get(model, "modelOrAlias", "model")) or label
        quota = get(model, "quotaInfo")
        fraction = number(get(quota, "remainingFraction"))
        if label and fraction is not None and identity not in seen:
            seen.add(identity)
            rows.append(row(label, remaining=percent(fraction * 100), reset=get(quota, "resetTime")))
    return rows


def antigravity_usage():
    endpoints = antigravity_endpoints()
    if not endpoints:
        raise QuotaError("antigravity_unavailable")
    deadline = time.monotonic() + 12
    metadata = {"metadata": {"ideName": "antigravity", "extensionName": "antigravity",
                             "ideVersion": "unknown", "locale": "en"}}
    reachable = False
    for scheme, port, token in endpoints:
        base = f"{scheme}://127.0.0.1:{port}/exa.language_server_pb.LanguageServerService/"
        headers = {"Content-Type": "application/json", "Connect-Protocol-Version": "1"}
        if token:
            headers["X-Codeium-Csrf-Token"] = token
        def read(method, body):
            return request_json(base + method, headers, body=json.dumps(body).encode(), local=True,
                                timeout=min(1.75, max(0.1, deadline - time.monotonic())))

        if time.monotonic() >= deadline:
            break
        try:
            status = read("GetUserStatus", metadata)
        except QuotaError as error:
            reachable |= str(error) == "unauthorized"
            continue
        reachable = True
        user = get(status, "userStatus")
        model_rows = antigravity_rows(status)
        if not user or not (get(user, "email") or get(user, "planStatus", "planInfo", "planName")
                            or get(user, "userTier", "id") or get(user, "userTier", "name") or model_rows):
            continue
        for method, body in (("RetrieveUserQuotaSummary", {"forceRefresh": True}),
                             ("GetCommandModelConfigs", metadata)):
            try:
                rows = antigravity_rows(read(method, body))
            except QuotaError:
                rows = []
            if rows or model_rows:
                return rows or model_rows
        raise QuotaError("no_quota")
    raise QuotaError("inactive" if reachable else "antigravity_unavailable")


PRESETS = {
    "deepseek": "https://api.deepseek.com/user/balance",
    "openrouter": "https://openrouter.ai/api/v1/credits",
    "openai": "https://api.openai.com/v1/organization/usage/completions",
}


def provider_key(provider, directory):
    environment = provider.get("key_env", "")
    credential_file = provider.get("key_file", "")
    if not isinstance(environment, str) or not isinstance(credential_file, str):
        raise QuotaError("config_invalid")
    environment = environment.strip()
    credential_file = credential_file.strip()
    if environment and credential_file:
        raise QuotaError("config_invalid")
    if "api_key" in provider:
        key = provider["api_key"]
    elif environment:
        key = os.environ.get(environment, "").strip()
    elif credential_file:
        try:
            key = (directory / Path(credential_file).expanduser()).read_text().strip()
        except (OSError, RuntimeError, UnicodeError):
            raise QuotaError("key_missing") from None
    else:
        return ""
    if not isinstance(key, str) or not key or any(ord(character) < 33 or ord(character) > 126 for character in key):
        raise QuotaError("key_missing")
    return key


def custom_rows(provider, payload):
    metrics = provider.get("metrics")
    if not isinstance(metrics, list) or not metrics:
        raise QuotaError("config_invalid")
    rows = []
    balance_aliases = set()
    for metric in metrics[:30]:
        path = get(metric, "path")
        if not isinstance(path, str) or not path:
            raise QuotaError("config_invalid")
        raw = get(payload, *path.split("."))
        value = number(raw)
        if value is None:
            continue
        label = text(metric.get("label")) or path
        scale = number(metric.get("scale", 1))
        if scale is None or not math.isfinite(value * scale):
            raise QuotaError("config_invalid")
        value *= scale
        unit = text(metric.get("unit"))
        maximum = text(metric.get("limit_path"))
        limit = number(get(payload, *maximum.split("."))) if maximum else None
        reset = text(metric.get("reset_path"))
        reset_value = get(payload, *reset.split(".")) if reset else None
        field = path.split(".")[-1].lower()
        parent = path.rpartition(".")[0]
        is_balance = field in ("balance", "total_balance", "credit_balance", "remaining_balance", "available_balance")
        if not maximum and (is_balance
                            or unit.upper() in ("CNY", "RMB", "USD", "EUR", "GBP", "JPY", "¥", "$", "€", "£")):
            balance = balance_row(label, value, unit, reset_value)
            if is_balance and label in ("Balance", "Available", path):
                balance.update(label="api_balance", labelKey=True)
            rows.append((balance, None))
            if is_balance:
                balance_aliases.add((parent, value, unit, reset_time(reset_value)))
            continue
        alias = (parent, value, unit, reset_time(reset_value)) if field == "remaining" and not maximum else None
        rows.append((row(label, value=f"{value:,.6f}".rstrip("0").rstrip(".") + (f" {unit}" if unit else ""),
                         remaining=percent(value / limit * 100) if limit and limit > 0 else None,
                         reset=reset_value), alias))
    return [metric for metric, alias in rows if alias not in balance_aliases]


def api_url(provider):
    kind = provider.get("type", "custom")
    if kind not in ("custom", *PRESETS):
        raise QuotaError("config_invalid")
    url = PRESETS.get(kind) or provider.get("url")
    if not isinstance(url, str) or not url or any(character.isspace() or ord(character) < 32 for character in url):
        raise QuotaError("config_invalid")
    try:
        parsed = urllib.parse.urlsplit(url)
        port = parsed.port
        if parsed.scheme != "https" or not parsed.hostname or parsed.username or parsed.password:
            raise QuotaError("https_required")
        if parsed.fragment or port == 0:
            raise QuotaError("config_invalid")
    except ValueError:
        raise QuotaError("config_invalid") from None
    return url


def openai_usage_rows(payload):
    buckets = get(payload, "data")
    if not isinstance(buckets, list) or get(payload, "has_more") is True:
        raise QuotaError("invalid_response")
    totals = dict.fromkeys(USAGE_KEYS[:3], 0)
    for bucket in buckets:
        results = get(bucket, "results")
        if not isinstance(results, list):
            raise QuotaError("invalid_response")
        for entry in results:
            for metric in USAGE_KEYS[:3]:
                amount = get(entry, metric)
                if type(amount) is not int or amount < 0:
                    raise QuotaError("invalid_response")
                totals[metric] += amount
            cached = get(entry, "input_cached_tokens")
            if type(cached) is int and cached >= 0:
                totals["input_cached_tokens"] = totals.get("input_cached_tokens", 0) + cached
    return usage_rows(totals)


def api_usage(provider, key):
    kind = provider.get("type", "custom")
    url = api_url(provider)
    if kind != "custom" and not key:
        raise QuotaError("key_missing")
    headers = {"Accept": "application/json"}
    if key:
        headers["Authorization"] = f"Bearer {key}"
    if kind == "openai":
        now = int(time.time())
        query = urllib.parse.urlencode({"start_time": now - 86400, "end_time": now,
                                        "bucket_width": "1h", "limit": 25})
        return openai_usage_rows(request_json(f"{url}?{query}", headers))
    payload = request_json(url, headers)
    if kind == "deepseek":
        balances = get(payload, "balance_infos")
        return [{**balance_row("api_balance", number(get(item, "total_balance")), text(get(item, "currency"))), "labelKey": True}
                for item in balances if number(get(item, "total_balance")) is not None] if isinstance(balances, list) else []
    if kind == "openrouter":
        total = number(get(payload, "data", "total_credits"))
        spent = number(get(payload, "data", "total_usage"))
        if total is None or spent is None:
            return []
        remaining = total - spent
        return [{**balance_row("api_balance", remaining, "USD"), "labelKey": True}] if math.isfinite(remaining) else []
    return custom_rows(provider, payload)


def load_providers(path):
    try:
        document = json.loads(path.read_text())
    except FileNotFoundError:
        return []
    except (OSError, ValueError, RecursionError):
        raise QuotaError("config_invalid") from None
    providers = get(document, "providers")
    if not isinstance(providers, list) or len(providers) > 16:
        raise QuotaError("config_invalid")
    ids = set()
    for entry in providers:
        identity = get(entry, "id")
        if not isinstance(identity, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,60}", identity) or identity in ids:
            raise QuotaError("config_invalid")
        ids.add(identity)
    return providers


def snapshot(identity, name, fetch):
    provider = {"id": identity, "name": name, "rows": []}
    try:
        provider["rows"] = fetch()[:80]
        if not provider["rows"]:
            raise QuotaError("no_quota")
    except QuotaError as error:
        provider["error"] = str(error)
    except Exception:
        provider["error"] = "invalid_response"
    provider["timestamp"] = int(time.time())
    return provider


def main():
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    parser = argparse.ArgumentParser(description="Read AI quotas and print one JSON snapshot")
    parser.add_argument("--config", type=Path, default=config_home / "plasma-ai-quota" / "providers.json")
    parser.add_argument("--no-codex", action="store_true")
    parser.add_argument("--no-antigravity", action="store_true")
    parser.add_argument("--active", help="JSON array of provider IDs to refresh")
    parser.add_argument("--list-only", action="store_true", help="List enabled API providers without querying them")
    args = parser.parse_args()
    signal.alarm(35)
    tasks = []
    active = None
    if args.active is not None:
        try:
            selected = json.loads(args.active)
        except ValueError:
            parser.error("--active must be a JSON array of provider IDs")
        if not isinstance(selected, list) or any(not isinstance(identity, str) for identity in selected):
            parser.error("--active must be a JSON array of provider IDs")
        active = set(selected)
    if not args.list_only and not args.no_codex and (active is None or "codex" in active):
        tasks.append(("codex", "Codex", codex_usage))
    if not args.list_only and not args.no_antigravity and (active is None or "antigravity" in active):
        tasks.append(("antigravity", "Antigravity", antigravity_usage))
    config_error = ""
    result = []
    try:
        for provider in load_providers(args.config):
            if provider.get("enabled", True) is False:
                continue
            identity = f"api:{provider['id']}"
            if active is not None and identity not in active:
                continue
            name = text(provider.get("name")) or provider["id"]
            if args.list_only:
                result.append({"id": identity, "name": name, "rows": [], "timestamp": 0})
                continue
            try:
                api_url(provider)
                key = provider_key(provider, args.config.parent)
                if not key and provider.get("type", "custom") != "custom":
                    raise QuotaError("key_missing")
                if provider.get("type", "custom") == "custom" and not provider.get("metrics"):
                    raise QuotaError("config_invalid")
            except QuotaError as error:
                result.append({"id": identity, "name": name, "rows": [], "timestamp": 0, "error": str(error)})
                continue
            tasks.append((identity, name, lambda entry=provider, token=key: api_usage(entry, token)))
    except QuotaError as error:
        config_error = str(error)
    if tasks:
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
            pending = [executor.submit(snapshot, *task) for task in tasks]
            result.extend(future.result() for future in pending)
    print(json.dumps({"providers": result, "configError": config_error},
                     ensure_ascii=True, allow_nan=False))


if __name__ == "__main__":
    main()
