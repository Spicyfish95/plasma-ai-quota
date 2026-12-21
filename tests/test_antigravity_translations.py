import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "plasmoid" / "contents" / "code"))
import antigravity_i18n as i18n


class AntigravityTranslationsTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        patcher = patch.dict("os.environ", {"XDG_CONFIG_HOME": self.dir.name})
        patcher.start()
        self.addCleanup(patcher.stop)
        self.addCleanup(self.dir.cleanup)

    def test_build_script_uses_local_overlay_and_bundled_translations(self):
        script = i18n.build_script("zh")
        self.assertIn("__antigravityZhPatchInstalled", script)
        self.assertIn('["Custom Flags", "自定义标志"]', script)
        self.assertIn("installChromeI18nHook", script)

    def test_user_translations_override_bundled(self):
        user_file = Path(self.dir.name) / "plasma-ai-quota" / "antigravity-translations.json"
        user_file.parent.mkdir(parents=True, exist_ok=True)
        user_file.write_text(json.dumps({"Custom Flags": "我的标志", "Local Extra": "额外词条"}, ensure_ascii=False), encoding="utf-8")
        script = i18n.build_script("zh")
        self.assertIn('["Custom Flags", "我的标志"]', script)
        self.assertNotIn('["Custom Flags", "自定义标志"]', script)
        self.assertIn('["Local Extra", "额外词条"]', script)
        self.assertIn('["Read page", "读取页面"]', script)


if __name__ == "__main__":
    unittest.main()
