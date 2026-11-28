from contextlib import closing
import json
from pathlib import Path
import sqlite3
import time
from uuid import UUID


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
    return {"context": latest_input + latest_write + latest_read, "capacity": capacity or reference,
            "estimatedCapacity": not capacity and reference is not None,
            "total": total_input + output, "rawInput": raw_input, "output": output,
            "cacheRead": cache_read, "cacheWrite": cache_write,
            "cacheHit": cache_read / total_input if total_input else None,
            "rate": sum(value for value, _ in timed) / sum(duration for _, duration in timed) if timed else None}


def open_readonly(path):
    database = sqlite3.connect(f"{path.as_uri()}?mode=ro", uri=True, timeout=0.2)
    deadline = time.monotonic() + 1
    database.set_progress_handler(lambda: time.monotonic() > deadline, 1000)
    return closing(database)


def latest_session(directory):
    with open_readonly(directory / "conversation_summaries.db") as database:
        candidate = database.execute(
            "SELECT conversation_id, title FROM conversation_summaries WHERE parent_conversation_id = '' "
            "AND step_count > 0 ORDER BY not_fully_idle DESC, last_modified_time DESC LIMIT 1"
        ).fetchone()
    if candidate is None:
        return None
    identity, title = candidate
    path = directory / "conversations" / f"{UUID(identity)}.db"
    with open_readonly(path) as database:
        usage = summarize(database)
    if usage is not None:
        usage["title"] = (title or "").strip()
    return usage


if __name__ == "__main__":
    try:
        result = latest_session(Path.home() / ".gemini" / "antigravity")
    except (OSError, ValueError, sqlite3.Error):
        result = None
    print(json.dumps(result, allow_nan=False))
