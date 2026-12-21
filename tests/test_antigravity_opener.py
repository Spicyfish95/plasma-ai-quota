import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "plasmoid" / "contents" / "code"))
import antigravity_opener as opener


class OpenerTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.file = Path(self.dir.name) / "中 文.md"
        self.file.write_text("x")

    def tearDown(self):
        self.dir.cleanup()

    def test_local_path_decodes_and_validates(self):
        url = self.file.as_uri()
        self.assertEqual(opener.local_path(url), self.file)
        self.assertIsNone(opener.local_path(url + ".missing"))
        self.assertIsNone(opener.local_path("https://example.com/a"))
        self.assertIsNone(opener.local_path("file://remote-host" + self.file.as_posix()))
        desktop = Path(self.dir.name) / "a.desktop"
        desktop.write_text("")
        self.assertIsNone(opener.local_path(desktop.as_uri()))

    def test_open_uses_default_app_then_falls_back_to_reveal(self):
        payload = json.dumps({"action": "open", "url": self.file.as_uri()})
        with patch.object(opener, "quiet", return_value=True) as quiet, patch.object(opener, "reveal") as reveal:
            opener.handle(payload)
        quiet.assert_called_once_with(["xdg-open", str(self.file)])
        reveal.assert_not_called()
        with patch.object(opener, "quiet", return_value=False), patch.object(opener, "reveal") as reveal:
            opener.handle(payload)
        reveal.assert_called_once_with(self.file)

    def test_reveal_action_and_invalid_payload(self):
        with patch.object(opener, "quiet") as quiet, patch.object(opener, "reveal") as reveal:
            opener.handle(json.dumps({"action": "reveal", "url": self.file.as_uri()}))
            opener.handle(json.dumps({"action": "open", "url": "file:///does/not/exist"}))
            opener.handle("[]")
        reveal.assert_called_once_with(self.file)
        quiet.assert_not_called()

    def test_reveal_falls_back_to_parent_folder(self):
        with patch.object(opener, "quiet", side_effect=[False, True]) as quiet:
            opener.reveal(self.file)
        self.assertEqual(quiet.call_args_list[1].args[0], ["xdg-open", str(self.file.parent)])


if __name__ == "__main__":
    unittest.main()
