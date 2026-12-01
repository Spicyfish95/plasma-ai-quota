import json
from pathlib import Path
import sqlite3
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "plasmoid/contents/code"))
import session_usage as sessions


def event(kind, **fields):
    return json.dumps({"type": "event_msg", "payload": {"type": kind, **fields}}).encode() + b"\n"


def tokens(total, last):
    return event("token_count", info={"total_token_usage": {"input_tokens": 100, "output_tokens": total},
                                      "last_token_usage": {"input_tokens": 50, "output_tokens": last}})


class CodexSessionTest(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.log = self.home / "history.jsonl"
        self.db = sqlite3.connect(self.home / "state_5.sqlite")
        self.addCleanup(self.db.close)
        self.db.execute("CREATE TABLE threads(rollout_path, title, archived, agent_role, source, updated_at)")
        self.add_thread(self.log, 1)
        self.log.write_bytes(event("task_started", turn_id="a") + tokens(20, 20))

    def add_thread(self, path, timestamp):
        self.db.execute("INSERT INTO threads VALUES (?, ?, 0, NULL, 'cli', ?)", (str(path), path.stem, timestamp))
        self.db.commit()

    def poll(self, previous=None):
        previous = previous or {}
        return sessions.codex_session(self.home, previous.get("revision", ""), json.loads(previous.get("cursor", "{}")))

    def test_long_log_and_partial_append(self):
        complete = event("task_complete", turn_id="b", duration_ms=2000, time_to_first_token_ms=500)
        with self.log.open("ab") as out:
            out.write((b'{"note":"' + b'x' * 2000 + b'"}\n') * 2300)
            out.write(event("task_started", turn_id="b") + tokens(50, 30) + event("token_count", info="unavailable"))
            offset = out.tell()
            out.write(complete[:20])
        first = self.poll()
        self.assertEqual((first["usage"]["turns"], first["usage"]["steps"]), (2, 2))
        self.assertEqual(json.loads(first["cursor"])["offset"], offset)
        self.assertEqual(self.poll(first), {"unchanged": True})
        with self.log.open("ab") as out:
            out.write(complete[20:])
        starts = []
        parse = sessions.codex_rollout_usage

        def track(stream, state):
            starts.append(stream.tell())
            return parse(stream, state)

        with patch.object(sessions, "codex_rollout_usage", track):
            second = self.poll(first)
        self.assertEqual(starts, [offset])
        self.assertEqual(second["usage"]["rate"], 20)
        self.assertEqual(second["usage"], sessions.codex_session(self.home))

    def test_replaced_and_rewritten_logs(self):
        result = self.poll()
        for index, mode in enumerate(("truncate", "regrow", "replace"), start=1):
            path = self.home / "replacement" if mode == "replace" else self.log
            path.write_bytes(tokens(index, index) + b"{}\n" * (100 if mode == "regrow" else 0))
            if path != self.log:
                path.replace(self.log)
            result = self.poll(result)
            self.assertEqual(result["usage"], sessions.codex_session(self.home))
            self.assertEqual((result["usage"]["turns"], result["usage"]["steps"]), (0, 1))

    def test_newer_candidate(self):
        first = self.poll()
        other = self.home / "recent.jsonl"
        other.touch()
        self.add_thread(other, 2)
        fallback = self.poll(first)
        self.assertEqual(first["usage"], fallback["usage"])
        other.write_bytes(tokens(4, 4))
        selected = self.poll(fallback)
        self.assertEqual((selected["usage"]["title"], selected["usage"]["output"]), ("recent", 4))

    def test_switch_active_title(self):
        other = self.home / "recent.jsonl"
        other.write_bytes(tokens(4, 4))
        self.add_thread(other, 2)
        latest = self.poll()
        self.assertEqual((latest["usage"]["title"], latest["usage"]["output"]), ("recent", 4))
        switched = sessions.codex_session(
            self.home, latest["revision"], json.loads(latest["cursor"]), active_title="history",
        )
        self.assertEqual((switched["usage"]["title"], switched["usage"]["output"]), ("history", 20))
        same = sessions.codex_session(
            self.home, switched["revision"], json.loads(switched["cursor"]), active_title="history",
        )
        self.assertEqual(same, {"unchanged": True})
        back = sessions.codex_session(
            self.home, switched["revision"], json.loads(switched["cursor"]), active_title="recent",
        )
        self.assertEqual((back["usage"]["title"], back["usage"]["output"]), ("recent", 4))


if __name__ == "__main__":
    unittest.main()
