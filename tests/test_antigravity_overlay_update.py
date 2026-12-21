import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "plasmoid" / "contents" / "code"))
import antigravity_i18n as i18n

FAKE = "(() => {\n// __antigravityZhPatchInstalled\n" + "/* pad */\n" * 20000 + "})();\n"


class OverlayUpdateTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        patcher = patch.dict("os.environ", {"XDG_CONFIG_HOME": self.dir.name})
        patcher.start()
        self.addCleanup(patcher.stop)
        self.addCleanup(self.dir.cleanup)
        self.bundled = i18n.OVERLAY_VERSION_PATH.read_text().strip()

    def upstream(self, version, source=FAKE):
        return patch.object(i18n, "fetch_upstream", side_effect=lambda name, limit: (version if name == "VERSION" else source).encode())

    def test_bundled_used_until_newer_download(self):
        self.assertEqual(i18n.active_overlay(), (i18n.OVERLAY_PATH, self.bundled))
        with self.upstream("v99.0.0"):
            result = i18n.check_overlay_update(force=True)
        self.assertEqual((result["status"], result["latest"]), ("updated", "v99.0.0"))
        path, version = i18n.active_overlay()
        self.assertEqual(version, "v99.0.0")
        self.assertEqual(path.read_text(), FAKE)
        self.assertIn(FAKE, i18n.build_script("zh"))

    def test_same_version_only_records_check_and_is_rate_limited(self):
        with self.upstream(self.bundled) as fetch:
            self.assertEqual(i18n.check_overlay_update(force=True)["status"], "current")
            self.assertEqual(i18n.check_overlay_update()["status"], "skipped")
        self.assertEqual(fetch.call_count, 1)
        self.assertEqual(i18n.active_overlay()[0], i18n.OVERLAY_PATH)

    def test_invalid_download_is_rejected(self):
        with self.upstream("v99.0.0", "alert(1)"), self.assertRaises(ValueError):
            i18n.check_overlay_update(force=True)
        self.assertEqual(i18n.active_overlay()[0], i18n.OVERLAY_PATH)
        with self.upstream("not-a-version"), self.assertRaises(ValueError):
            i18n.check_overlay_update(force=True)

    def test_failed_check_counts_toward_interval_but_force_retries(self):
        with patch.object(i18n, "fetch_upstream", side_effect=OSError("offline")):
            with self.assertRaises(OSError):
                i18n.check_overlay_update()
            self.assertEqual(i18n.check_overlay_update()["status"], "skipped")
            with self.assertRaises(OSError):
                i18n.check_overlay_update(force=True)

    def test_stale_cache_ignored_after_bundled_upgrade(self):
        cache = Path(self.dir.name) / "plasma-ai-quota" / "antigravity-overlay"
        cache.mkdir(parents=True)
        (cache / "overlay.js").write_text(FAKE)
        (cache / "meta.json").write_text(json.dumps({"version": "v0.0.1"}))
        self.assertEqual(i18n.active_overlay()[0], i18n.OVERLAY_PATH)


if __name__ == "__main__":
    unittest.main()
