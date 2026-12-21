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

    def overlay_with(self, entries):
        lines = "".join(f'    ["{k}", "{v}"],\n' for k, v in entries)
        return FAKE.replace("})();\n", f"const phrases = [\n{lines}];\n}})();\n")

    def test_update_preserves_local_only_translations_until_upstream_adds_them(self):
        local = self.overlay_with([("Local Only", "仅本地"), ("Shared", "本地共享")])
        upstream_v1 = self.overlay_with([("Shared", "上游共享")])
        upstream_v2 = self.overlay_with([("Shared", "上游共享"), ("Local Only", "上游补充")])
        local_path = Path(self.dir.name) / "local_overlay.js"
        local_path.write_text(local, encoding="utf-8")
        with patch.object(i18n, "OVERLAY_PATH", local_path):
            with self.upstream("v99.0.0", upstream_v1):
                result = i18n.check_overlay_update(force=True)
            self.assertEqual(result["preserved"], 1)
            preserved = i18n.load_json_dict(i18n.preserved_translations_path())
            self.assertEqual(preserved, {"Local Only": "仅本地"})
            script_v1 = i18n.build_script("zh")
            self.assertIn('["Local Only", "仅本地"]', script_v1)
            self.assertNotIn('["Shared", "本地共享"]', script_v1)

            with self.upstream("v100.0.0", upstream_v2):
                result2 = i18n.check_overlay_update(force=True)
            self.assertEqual(result2["preserved"], 0)
            self.assertEqual(i18n.load_json_dict(i18n.preserved_translations_path()), {})
            self.assertNotIn('["Local Only", "仅本地"]', i18n.build_script("zh"))

    def test_bundled_skipped_when_upstream_has_key_and_user_overrides_all(self):
        user_file = Path(self.dir.name) / "plasma-ai-quota" / "antigravity-translations.json"
        user_file.parent.mkdir(parents=True, exist_ok=True)
        user_file.write_text(json.dumps({"Custom Flags": "我的标志"}, ensure_ascii=False), encoding="utf-8")
        upstream = self.overlay_with([("Filter plugins", "上游筛选")])
        with self.upstream("v99.0.0", upstream):
            i18n.check_overlay_update(force=True)
        script = i18n.build_script("zh")
        self.assertIn('["Custom Flags", "我的标志"]', script)
        self.assertNotIn('["Custom Flags", "自定义标志"]', script)
        self.assertNotIn('["Filter plugins", "筛选插件"]', script)
        self.assertIn('["Read page", "读取页面"]', script)


if __name__ == "__main__":
    unittest.main()
