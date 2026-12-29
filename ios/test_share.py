import hashlib
import os
import plistlib
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

import add_share as share


class Trial(unittest.TestCase):
    def setUp(self):
        self.cfg = Path("export_presets.cfg").read_text()
        folder = tempfile.TemporaryDirectory(dir=".")
        self.addCleanup(folder.cleanup)
        previous = Path.cwd()
        os.chdir(folder.name)
        self.addCleanup(os.chdir, previous)
        self.preset = Path("export_presets.cfg")
        self.preset.write_text(self.cfg)
        self.zip = Path("share-dl") / share.ARCHIVE
        self.zip.parent.mkdir()
        home = patch.object(Path, "home", return_value=Path.cwd())
        home.start()
        self.addCleanup(home.stop)
        self.env = {"SHARE": "trial"}

    def archive(self, extra="res/addons/script.gd"):
        with zipfile.ZipFile(self.zip, "w") as archive:
            archive.writestr(extra, "ignored")
            for item in share.ITEMS:
                suffix = "/ios-arm64/binary" if item.endswith("xcframework") else ""
                archive.writestr(share.PREFIX + item + suffix, "fake")
        return patch.object(share, "DIGEST", hashlib.sha256(self.zip.read_bytes()).hexdigest())

    def test_off(self):
        share.prepare({})
        share.prepare({"SHARE": "off"})
        self.assertEqual(self.preset.read_text(), self.cfg)
        self.assertFalse(Path("ios").exists())

    def test_trial(self):
        with self.archive():
            share.prepare(self.env)
        self.assertEqual(sorted(p.name for p in Path("ios/plugins").iterdir()), sorted(share.ITEMS))
        self.assertFalse(Path("addons").exists())
        options = self.preset.read_text().split("[preset.1.options]")[1]
        self.assertIn("plugins/SharePlugin=true", options)
        self.assertIn(share.NOTICE, options)
        path = Path("Info.plist")
        path.write_bytes(plistlib.dumps({"NSPhotoLibraryUsageDescription": share.NOTICE}))
        share.add_only(path)
        self.assertEqual(plistlib.loads(path.read_bytes()), {"NSPhotoLibraryAddUsageDescription": share.NOTICE})

    def test_rejections(self):
        self.archive()
        with self.assertRaises(ValueError):
            share.prepare(self.env)
        with self.archive():
            with self.assertRaises(ValueError):
                share.prepare(dict(self.env, STORE_BUILD="true"))
            self.preset.write_text(self.cfg.replace("platform=", "other="))
            with self.assertRaises(ValueError):
                share.prepare(self.env)
        self.preset.write_text(self.cfg)
        with self.archive(share.PREFIX + "../outside"):
            with self.assertRaises(ValueError):
                share.prepare(self.env)
        self.assertFalse(Path("ios").exists())


if __name__ == "__main__":
    unittest.main()
