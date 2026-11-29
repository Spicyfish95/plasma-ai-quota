import fcntl
from http.server import BaseHTTPRequestHandler, HTTPServer
import hmac
import json
import os
from pathlib import Path
import secrets
import signal
import subprocess
import sys
import tempfile
import time
import urllib.parse
import uuid

from quotas import (PRESETS, QuotaError, api_url, api_usage, custom_rows, get, load_providers,
                    number, provider_key, request_json)


PRESET_HOSTS = {
    'openai.com': 'openai', 'api.openai.com': 'openai', 'platform.openai.com': 'openai',
    'deepseek.com': 'deepseek', 'api.deepseek.com': 'deepseek', 'openrouter.ai': 'openrouter',
}

QUOTA_PATHS = ('/v1/usage', '/api/v1/usage', '/user/balance', '/v1/balance',
               '/api/v1/credits', '/user/quota', '/api/usage')

METRIC_FIELDS = {
    'remaining': ('Remaining', ''), 'remaining_quota': ('Remaining quota', ''),
    'balance': ('Balance', ''), 'total_balance': ('Balance', ''),
    'total_credits': ('Total credits', ''), 'total_usage': ('Usage', ''),
    'used_quota': ('Used quota', ''), 'total_tokens': ('Total tokens', 'tokens'),
    'input_tokens': ('Input tokens', 'tokens'), 'output_tokens': ('Output tokens', 'tokens'),
}


def discovered_metrics(payload):
    metrics = []
    for prefix in ('', 'data.'):
        for field, (label, unit) in METRIC_FIELDS.items():
            path = prefix + field
            if number(get(payload, *path.split('.'))) is not None:
                metrics.append({'path': path, 'label': label, 'unit': unit})
    if not metrics:
        for prefix in ('', 'data.'):
            for field in ('quota', 'remain_quota', 'available_balance'):
                path = prefix + field
                if number(get(payload, *path.split('.'))) is not None:
                    metrics.append({'path': path, 'label': 'Available', 'unit': ''})
    balances = get(payload, 'balance_infos')
    if isinstance(balances, list):
        for index, item in enumerate(balances[:10]):
            if number(get(item, 'total_balance')) is not None:
                currency = get(item, 'currency')
                unit = currency if isinstance(currency, str) and currency.isascii() and currency.isalpha() and len(currency) == 3 else ''
                metrics.append({'path': f'balance_infos.{index}.total_balance', 'label': 'Balance', 'unit': unit})
    return metrics[:30]


def resolve_address(path, change, *, discover=True):
    if change.get('type') != 'custom':
        return change, None
    address = change['url'].strip()
    if not address:
        raise QuotaError('config_invalid')
    if '://' not in address:
        address = 'https://' + address
    change = dict(change, url=address)
    parsed = urllib.parse.urlsplit(api_url(change))
    change['name'] = change.get('name') or parsed.hostname
    if parsed.path not in ('', '/') or parsed.query:
        return change, None
    preset = PRESET_HOSTS.get(parsed.hostname) if parsed.port in (None, 443) else None
    if preset:
        return dict(change, type=preset, url=PRESETS[preset], metrics=[]), None
    if not discover:
        return change, None

    saved = next((entry for entry in load_providers(path) if entry['id'] == change.get('id')), None)
    key = provider_key(draft_entry(change, saved), path.parent)
    headers = {'Accept': 'application/json'}
    if key:
        headers['Authorization'] = f'Bearer {key}'
    deadline = time.monotonic() + 12
    auth_failed = False
    usage_authenticated = False
    connection_failed = True
    for candidate in QUOTA_PATHS:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            break
        url = urllib.parse.urlunsplit(('https', parsed.netloc, candidate, '', ''))
        try:
            payload = request_json(url, headers, timeout=min(1.8, remaining))
        except QuotaError as error:
            auth_failed |= str(error) == 'unauthorized'
            connection_failed &= str(error) == 'connection'
            continue
        connection_failed = False
        usage_authenticated |= candidate.endswith('/usage')
        metrics = discovered_metrics(payload)
        rows = custom_rows({'metrics': metrics}, payload) if metrics else []
        if rows:
            return dict(change, url=url, metrics=metrics), len(rows)
    if usage_authenticated:
        raise QuotaError('no_quota')
    if auth_failed:
        raise QuotaError('unauthorized')
    raise QuotaError('connection' if connection_failed else 'discovery_failed')


def public_entry(entry):
    fields = ('id', 'name', 'type', 'enabled', 'url', 'metrics')
    return {key: entry[key] for key in fields if key in entry} | {
        'hasKey': any(entry.get(key) for key in ('api_key', 'key_env', 'key_file')),
    }


def validate_provider(change):
    api_url(change)
    if change.get('type') == 'custom':
        metrics = change.get('metrics')
        if not isinstance(metrics, list) or not 1 <= len(metrics) <= 30 or any(
            not isinstance(metric, dict) or not isinstance(metric.get('path'), str) or not metric['path'].strip()
            for metric in metrics
        ):
            raise QuotaError('config_invalid')


def draft_entry(change, saved):
    entry = dict(saved or {})
    key = change.get('newKey', '')
    if (public_entry(entry)['hasKey'] and not key and not change.get('clearKey')
            and api_url(entry) != api_url(change)):
        raise QuotaError('key_missing')
    entry.update({field: change[field] for field in ('name', 'type', 'enabled', 'url', 'metrics')})
    if key or change.get('clearKey'):
        for field in ('api_key', 'key_file', 'key_env'):
            entry.pop(field, None)
    if key:
        entry['api_key'] = provider_key({'api_key': key}, Path('.'))
    return entry


def write_config(path, entries):
    prefix = f'.{path.name}-write-'
    # The caller holds the config lock, so these drafts belong to interrupted writes.
    for draft in path.parent.glob(f'{prefix}*.tmp'):
        if draft.is_file():
            draft.unlink(missing_ok=True)
    with tempfile.NamedTemporaryFile(mode='w', dir=path.parent, prefix=prefix,
                                     suffix='.tmp', delete=False) as output:
        temporary = Path(output.name)
        try:
            json.dump({'providers': entries}, output, ensure_ascii=False, indent=2)
            output.write('\n')
            output.close()
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)


def edit(path, action, change):
    identity = change.get('id')
    if action == 'save':
        if not change.get('name', '').strip():
            raise QuotaError('config_invalid')
        validate_provider(change)
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    descriptor = os.open(path.with_suffix('.lock'), os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(descriptor, 'r+') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        entries = load_providers(path)
        index = next((index for index, entry in enumerate(entries) if entry['id'] == identity), None)
        if identity and index is None:
            raise QuotaError('config_invalid')
        if action == 'remove':
            if index is None:
                raise QuotaError('config_invalid')
            del entries[index]
        else:
            entry = draft_entry(change, entries[index] if index is not None else {'id': uuid.uuid4().hex})
            if entry['enabled'] and entry['type'] != 'custom' and not provider_key(entry, path.parent):
                raise QuotaError('key_missing')
            if index is None:
                if len(entries) >= 16:
                    raise QuotaError('provider_limit')
                entries.append(entry)
            else:
                entries[index] = entry
        write_config(path, entries)
        return entries


def detect(path, change):
    change, matched = resolve_address(path, change)
    validate_provider(change)
    if matched is None:
        identity = change.get('id')
        saved = next((entry for entry in load_providers(path) if entry['id'] == identity), None)
        entry = draft_entry(change, saved)
        rows = api_usage(entry, provider_key(entry, path.parent))
        if not rows:
            raise QuotaError('no_quota')
        matched = len(rows)
    return {'matched': matched, 'resolved': {field: change[field] for field in ('name', 'type', 'url', 'metrics')}}


def respond(path, action, change):
    try:
        if action == 'reveal':
            entry = next((entry for entry in load_providers(path) if entry['id'] == change.get('id')), None)
            if entry is None:
                raise QuotaError('config_invalid')
            return {'key': provider_key(entry, path.parent), 'id': entry['id']}
        if action == 'detect':
            if change.get('offline'):
                raise QuotaError('config_invalid')
            return detect(path, change)
        if action == 'list':
            entries = load_providers(path)
        elif action == 'save':
            change, _ = resolve_address(path, change, discover=not change.get('offline'))
            entries = edit(path, action, change)
        elif action == 'remove':
            entries = edit(path, action, change)
        else:
            raise QuotaError('config_invalid')
        return {'entries': [public_entry(entry) for entry in entries]}
    except QuotaError as error:
        return {'error': str(error)}
    except (OSError, ValueError, TypeError, KeyError, AttributeError, RecursionError):
        return {'error': 'config_invalid'}


def serve_once(path):
    token = secrets.token_urlsafe(32)

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            if not hmac.compare_digest(self.path.encode('utf-8'), f'/{token}'.encode('utf-8')):
                self.send_error(404)
                return
            self.server.used = True
            try:
                size = int(self.headers.get('Content-Length', '0'))
                if not 0 < size <= 128000:
                    raise ValueError()
                request = json.loads(self.rfile.read(size))
                action = request['action']
                if action not in ('save', 'detect', 'reveal'):
                    raise ValueError()
                result = respond(path, action, request['change'])
            except (ValueError, KeyError, TypeError, RecursionError):
                result = {'error': 'config_invalid'}
            payload = json.dumps(result, ensure_ascii=True).encode()
            self.send_response(200)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Cache-Control', 'no-store')
            self.send_header('Content-Length', str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, *args):
            pass

    signal.alarm(20)
    with HTTPServer(('127.0.0.1', 0), Handler) as server:
        server.used = False
        print(json.dumps({'port': server.server_port, 'token': token}), flush=True)
        while not server.used:
            server.handle_request()


def main():
    config_home = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config')
    path = config_home / 'plasma-ai-quota' / 'providers.json'
    try:
        action = sys.argv[1]
        if action == 'serve':
            serve_once(path)
            return
        if action == 'start':
            helper = subprocess.Popen([sys.executable, '-B', __file__, 'serve'], stdout=subprocess.PIPE,
                                      stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL,
                                      start_new_session=True)
            with helper.stdout:
                result = json.loads(helper.stdout.readline())
        elif action == 'remove':
            result = respond(path, action, json.loads(sys.argv[2]))
        else:
            result = respond(path, 'list', {})
    except (OSError, ValueError, TypeError, KeyError, IndexError):
        result = {'error': 'config_invalid'}
    print(json.dumps(result, ensure_ascii=True))


if __name__ == '__main__':
    main()
