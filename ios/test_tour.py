from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().with_name("add_tour.py")


class TestTour(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.project = Path(folder.name) / "project.godot"
        self.original = b"[application]\nname=game\n\n[pofuduk]\nads_mode=off\n\n[display]\n"
        self.project.write_bytes(self.original)

    def run_script(self, mode, tour, status):
        result = subprocess.run(
            [sys.executable, str(SCRIPT), "--mode", mode, "--tour", tour],
            cwd=self.project.parent, capture_output=True)
        self.assertEqual(result.returncode, status, result.stderr)

    def test_check(self):
        self.run_script("check", "true", 0)
        self.assertEqual(self.project.read_bytes(), self.original.replace(
            b"[pofuduk]\n", b"[pofuduk]\ntour=true\ntour_title_s=360\ntour_view_s=60\n"))

    def test_missing_section(self):
        self.project.write_bytes(b"[application]\r\n")
        self.run_script("check", "true", 0)
        self.assertEqual(self.project.read_bytes(), b"[application]\r\n\r\n[pofuduk]\r\ntour=true\r\ntour_title_s=360\r\ntour_view_s=60\r\n")

    def test_save_before_game(self):
        autoload = (b'[autoload]\r\nGame="*res://scripts/game.gd"\r\n'
                    b'Ads="*res://scripts/ads.gd"\r\n[pofuduk]\r\n')
        self.project.write_bytes(autoload)
        self.run_script("check", "true", 0)
        self.assertEqual(self.project.read_bytes(), autoload.replace(
            b'Game=', b'TourSave="*res://scripts/tour.gd"\r\nGame=') + b"tour=true\r\ntour_title_s=360\r\ntour_view_s=60\r\n")

    def test_disabled(self):
        for mode in ("check", "release"):
            self.run_script(mode, "false", 0)
            self.assertEqual(self.project.read_bytes(), self.original)

    def test_rejected(self):
        for mode in ("release", "store", "other"):
            self.run_script(mode, "true", 1)
            self.assertEqual(self.project.read_bytes(), self.original)

    def test_existing_setting(self):
        self.run_script("check", "true", 0)
        self.run_script("release", "false", 1)


if __name__ == "__main__":
    unittest.main()
