from contextlib import closing
from hashlib import blake2s
import json
import os
from pathlib import Path
import re
import sqlite3
from stat import S_ISREG
import time
import urllib.error
from uuid import UUID

import antigravity_i18n


def varint(data, offset):
    value = 0
    for shift in range(0, 70, 7):
        if offset >= len(data):
            break
        byte = data[offset]
        offset += 1
        value |= (byte & 127) << shift
        if byte < 128:
            return value, offset
    raise ValueError("Invalid varint")


def fields(data):
    offset = 0
    while offset < len(data):
        tag, offset = varint(data, offset)
        wire = tag & 7
        if wire == 0:
            value, offset = varint(data, offset)
            yield tag >> 3, value
        elif wire == 2:
            length, offset = varint(data, offset)
            end = offset + length
            if end > len(data):
                raise ValueError("Truncated field")
            yield tag >> 3, data[offset:end]
            offset = end
        elif wire in (1, 5):
            offset += 8 if wire == 1 else 4
        else:
            raise ValueError("Unsupported wire type")


def message(value):
    return dict(fields(value)) if isinstance(value, (bytes, memoryview)) else {}


def count(value):
    return value if type(value) is int and 0 <= value < 2**53 else 0


def tokens(value):
    usage = message(value)
    return tuple(count(usage.get(field)) for field in (2, 3, 4, 5))


def seconds(value):
    parts = message(value)
    return count(parts.get(1)) + count(parts.get(2)) / 1e9


def generation_records(database):
    for (data,) in database.execute("SELECT data FROM gen_metadata WHERE length(data) <= 262144 ORDER BY idx"):
        try:
            indices = []
            model = {}
            execution = None
            for field, value in fields(memoryview(data)):
                if field == 1:
                    model = message(value)
                elif field == 4:
                    execution = value
                elif field == 2 and isinstance(value, int):
                    indices.append(value)
                elif field == 2:
                    offset = 0
                    while offset < len(value):
                        index, offset = varint(value, offset)
                        indices.append(index)
            start = message(model.get(9))
            capacity = count(message(start.get(10)).get(4))
            model_id = model.get(19)
            reference = 200_000 if isinstance(model_id, memoryview) and bytes(model_id[:32]).startswith((b"gemini-", b"claude-")) else None
            duration = seconds(model[11]) + seconds(model[12]) if 11 in model and 12 in model else 0
            usage = tokens(model.get(4))
            if any(usage):
                for index in indices:
                    yield index, execution, usage, capacity, reference, duration
        except ValueError:
            continue


def summarize(database):
    requests = {}
    models = {}
    for index, data in database.execute(
        "SELECT idx, metadata FROM steps WHERE step_type = 15 AND length(metadata) <= 262144 ORDER BY idx"
    ):
        try:
            step = message(memoryview(data))
            usage = tokens(step.get(9))
            if any(usage):
                start = seconds(step.get(32)) or seconds(step.get(1))
                end = seconds(step.get(7)) or seconds(step.get(8))
                duration = end - start if end > start > 0 else 0
                capacity = count(message(step.get(24)).get(4))
                requests[index] = (step.get(12), usage, capacity, None, duration)
                models[index] = count(message(step.get(9)).get(1))
        except ValueError:
            continue
    if not requests:
        return None

    for index, execution, usage, capacity, reference, duration in generation_records(database):
        if index in requests:
            previous_execution, previous_usage, previous_capacity, previous_reference, previous_duration = requests[index]
            if previous_usage == usage and (not execution or not previous_execution or execution == previous_execution):
                requests[index] = (previous_execution, usage, capacity or previous_capacity,
                                   reference or previous_reference, duration or previous_duration)

    raw_input, output, cache_write, cache_read = map(sum, zip(*(record[1] for record in requests.values())))
    total_input = raw_input + cache_write + cache_read
    timed = [(usage[1], duration) for _, usage, _, _, duration in requests.values() if duration > 0]
    latest = next(reversed(requests))
    _, (latest_input, _, latest_write, latest_read), capacity, reference, _ = requests[latest]
    if not capacity and not reference and models[latest]:
        reference = next((record[2] or record[3] for index, record in reversed(requests.items())
                          if models[index] == models[latest] and (record[2] or record[3])), None)
    total_steps, total_turns = database.execute(
        "SELECT COUNT(*), COALESCE(SUM(CASE WHEN step_type = 14 THEN 1 ELSE 0 END), 0) FROM steps"
    ).fetchone()
    return {"context": latest_input + latest_write + latest_read, "capacity": capacity or reference,
            "estimatedCapacity": not capacity and reference is not None,
            "turns": count(total_turns), "steps": count(total_steps),
            "total": total_input + output, "rawInput": raw_input, "output": output,
            "cacheRead": cache_read, "cacheWrite": cache_write,
            "cacheHit": cache_read / total_input if total_input else None,
            "rate": sum(value for value, _ in timed) / sum(duration for _, duration in timed) if timed else None}


def open_readonly(path):
    database = sqlite3.connect(f"{path.as_uri()}?mode=ro", uri=True, timeout=0.2)
    deadline = time.monotonic() + 1
    database.set_progress_handler(lambda: time.monotonic() > deadline, 1000)
    return closing(database)


def file_version(path):
    try:
        stat = path.stat()
    except (FileNotFoundError, NotADirectoryError):
        return None
    if not S_ISREG(stat.st_mode):
        return None
    return stat.st_ino, stat.st_size, stat.st_mtime_ns


def candidate_identity(path, title, *, sqlite=False):
    version = file_version(path)
    if version is None:
        return None
    wal = file_version(path.with_name(path.name + "-wal")) if sqlite else None
    return str(path), title, version, wal


def pick_session(candidates, read, known_revision, *, sqlite=False):
    entries = []
    fingerprint = blake2s(digest_size=12)
    for path, title in candidates:
        identity = candidate_identity(path, title, sqlite=sqlite)
        if identity is None:
            continue
        fingerprint.update(repr(identity).encode() + b"\0")
        revision = "session:" + fingerprint.hexdigest()
        if revision == known_revision:
            return {"unchanged": True}
        entries.append((path, title, revision))

    empty_revision = "empty:" + fingerprint.hexdigest()
    if empty_revision == known_revision:
        return {"unchanged": True}

    retry = False
    for path, title, revision in entries:
        try:
            usage = read(path)
        except (OSError, ValueError, sqlite3.Error):
            retry = True
            continue
        if usage is not None:
            usage = dict(usage, title=title)
            return usage if known_revision is None else {"revision": "" if retry else revision, "usage": usage}
    return None if known_revision is None else {"revision": "" if retry else empty_revision, "usage": None}


def read_antigravity_usage(path):
    with open_readonly(path) as database:
        usage = summarize(database)
    if usage is not None:
        usage["id"] = path.stem
    return usage


def antigravity_candidates(directory, rows):
    for identity, title in rows:
        try:
            conversation = UUID(identity)
        except (TypeError, ValueError):
            continue
        yield directory / "conversations" / f"{conversation}.db", (title or "").strip()


def active_antigravity_id():
    try:
        port = antigravity_i18n.find_cdp_port()
        if port is None:
            return None
        for target in antigravity_i18n.list_targets(port, timeout=0.5):
            if not antigravity_i18n.is_target_page(target):
                continue
            match = re.search(r"/c/([0-9a-f-]{36})", str(target.get("url") or ""), re.IGNORECASE)
            if match:
                return match.group(1)
    except (OSError, ValueError, urllib.error.URLError):
        pass
    return None


def active_codex_title():
    try:
        port = antigravity_i18n.find_codex_cdp_port()
        if port is None:
            return None
        for target in antigravity_i18n.list_targets(port, timeout=0.5):
            if not antigravity_i18n.is_codex_target_page(target):
                continue
            title = str(target.get("title") or "").strip()
            if title:
                return title
    except (OSError, ValueError, urllib.error.URLError):
        pass
    return None


def latest_session(directory, known_revision=None, active_id=None):
    active_uuid = None
    if active_id:
        try:
            active_uuid = str(UUID(active_id))
        except (TypeError, ValueError):
            active_uuid = None
    with open_readonly(directory / "conversation_summaries.db") as database:
        if active_uuid:
            candidates = database.execute(
                "SELECT conversation_id, title FROM conversation_summaries "
                "WHERE conversation_id = ? OR (parent_conversation_id = '' AND killed = 0 AND step_count > 0) "
                "ORDER BY CASE WHEN conversation_id = ? THEN 0 ELSE 1 END, "
                "not_fully_idle DESC, last_modified_time DESC LIMIT 20",
                (active_uuid, active_uuid),
            ).fetchall()
        else:
            candidates = database.execute(
                "SELECT conversation_id, title FROM conversation_summaries WHERE parent_conversation_id = '' "
                "AND killed = 0 AND step_count > 0 ORDER BY not_fully_idle DESC, last_modified_time DESC LIMIT 20"
            ).fetchall()
    return pick_session(
        antigravity_candidates(directory, candidates),
        read_antigravity_usage, known_revision, sqlite=True,
    )


def codex_token_usage(info):
    total = info["total_token_usage"]
    last = info["last_token_usage"]
    input_tokens = count(total.get("input_tokens"))
    output_tokens = count(total.get("output_tokens"))
    cached = total.get("cached_input_tokens")
    written = total.get("cache_write_input_tokens")
    cache_read = min(input_tokens, count(cached))
    cache_write = min(input_tokens - cache_read, count(written))
    return {"context": count(last.get("input_tokens")) + count(last.get("output_tokens")),
            "capacity": count(info.get("model_context_window")), "estimatedCapacity": False,
            "total": input_tokens + output_tokens, "rawInput": input_tokens - cache_read - cache_write,
            "cacheRead": cache_read if cached is not None else None,
            "cacheWrite": cache_write if written is not None else None, "output": output_tokens,
            "cacheHit": cache_read / input_tokens if input_tokens and cached is not None else None}


def codex_rollout_usage(stream, state=None):
    saved = state or {}
    reading = saved.get("usage") or {}
    previous_output = reading.get("output")
    turns = reading.get("turns", 0)
    steps = reading.get("steps", 0)
    rate = reading.get("rate")
    turn = saved.get("turn")
    turn_output = saved.get("turnOutput", 0)
    info = None
    for line in stream:
        if state is not None and not line.endswith(b"\n"):
            # The writer may still be appending this record.
            stream.seek(-len(line), os.SEEK_CUR)
            break
        if b'"token_count"' not in line and b'"task_started"' not in line and b'"task_complete"' not in line:
            continue
        try:
            event = json.loads(line)
        except (ValueError, RecursionError):
            continue
        if not isinstance(event, dict) or event.get("type") != "event_msg":
            continue
        payload = event.get("payload")
        if not isinstance(payload, dict):
            continue
        kind = payload.get("type")
        if kind == "task_started":
            turn = payload.get("turn_id")
            turn_output = 0
            turns += 1
        elif kind == "task_complete":
            duration = count(payload.get("duration_ms"))
            first_token = count(payload.get("time_to_first_token_ms"))
            if turn and turn == payload.get("turn_id") and duration and turn_output:
                elapsed = duration - first_token if first_token < duration else duration
                rate = turn_output * 1000 / elapsed
            turn = None
        elif kind == "token_count":
            usage = payload.get("info")
            if not isinstance(usage, dict):
                continue
            total = usage.get("total_token_usage")
            last = usage.get("last_token_usage")
            if not isinstance(total, dict) or not isinstance(last, dict):
                continue
            steps += 1
            info = usage
            output = count(total.get("output_tokens"))
            if turn:
                turn_output += (output - previous_output if previous_output is not None and output >= previous_output
                                else count(last.get("output_tokens")))
            previous_output = output
    if info is not None:
        reading = codex_token_usage(info)
    if not reading:
        return None
    reading = dict(reading, turns=turns, steps=steps, rate=rate, estimatedRate=rate is not None)
    if state is not None:
        state.update(usage=reading, turn=turn, turnOutput=turn_output)
    return reading


def cursor_boundary(stream, offset):
    start = max(0, offset - 64)
    stream.seek(start)
    return blake2s(stream.read(offset - start), digest_size=12).hexdigest()


def read_codex_usage(path, cursor=None):
    with path.open("rb") as stream:
        if cursor is None:
            return codex_rollout_usage(stream)
        stat = os.fstat(stream.fileno())
        identity = f"{stat.st_dev}:{stat.st_ino}"
        offset = cursor.get("offset", 0)
        if not (cursor.get("file") == identity and 0 < offset <= stat.st_size
                and (stat.st_size > cursor["size"] or stat.st_mtime_ns == cursor["mtime"])
                and cursor_boundary(stream, offset) == cursor["boundary"]):
            stream.seek(0)
            cursor.clear()
        result = codex_rollout_usage(stream, cursor)
        offset = stream.tell()
        cursor.update(file=identity, offset=offset, size=stat.st_size, mtime=stat.st_mtime_ns,
                      boundary=cursor_boundary(stream, offset))
        return result


def codex_session(home, known_revision=None, cursor=None, active_title=None):
    with open_readonly(home / "state_5.sqlite") as database:
        columns = {column[1] for column in database.execute("PRAGMA table_info(threads)")}
        name_column = "name" if "name" in columns else "NULL"
        order = "updated_at DESC, updated_at_ms DESC" if "updated_at_ms" in columns else "updated_at DESC"
        params = ()
        if active_title:
            match_expr = "(name = ? OR title = ?)" if "name" in columns else "title = ?"
            params = (active_title, active_title) if "name" in columns else (active_title,)
            order = f"CASE WHEN {match_expr} THEN 0 ELSE 1 END, {order}"
        candidates = database.execute(
            f"SELECT rollout_path, title, {name_column} FROM threads WHERE archived = 0 AND agent_role IS NULL "
            """AND source NOT LIKE '%"subagent"%' """
            f"ORDER BY {order} LIMIT 20",
            params,
        ).fetchall()
    next_cursor = {}

    def read(path):
        # A newer empty candidate must not discard the selected session's cursor.
        next_cursor.clear()
        next_cursor.update(cursor or {})
        return read_codex_usage(path, next_cursor)

    result = pick_session(
        ((Path(path), (name or "").strip() or (title or "").strip()) for path, title, name in candidates if path),
        read if known_revision is not None else read_codex_usage, known_revision,
    )
    if known_revision is not None and result.get("usage"):
        result["cursor"] = json.dumps(next_cursor, separators=(",", ":"))
    return result


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="Read local AI session statistics")
    parser.add_argument("provider", nargs="?", choices=("codex", "antigravity"), default="antigravity")
    parser.add_argument("--poll", help=argparse.SUPPRESS)
    parser.add_argument("--cursor", help=argparse.SUPPRESS)
    parser.add_argument("--title", help=argparse.SUPPRESS)
    parser.add_argument("--request-id", help=argparse.SUPPRESS)
    args = parser.parse_args()

    try:
        if args.provider == "codex":
            title = active_codex_title() or (args.title or "").strip() or None
            result = codex_session(
                Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex").expanduser(),
                args.poll, json.loads(args.cursor) if args.cursor else None, active_title=title,
            )
        else:
            result = latest_session(
                Path.home() / ".gemini" / "antigravity", args.poll, active_id=active_antigravity_id(),
            )
    except (OSError, ValueError, sqlite3.Error):
        result = None
    print(json.dumps(result, allow_nan=False))
