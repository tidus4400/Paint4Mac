"""Check release failures in an isolated copy without touching a tag or credential."""
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name in ("Resources", "Scripts"):
            (self.root / name).mkdir()
        self.script = self.root / "Scripts/release-notes.py"
        shutil.copy(ROOT / "Scripts/release-notes.py", self.script)
        (self.root / "Resources/Info.plist").write_bytes(
            plistlib.dumps({"CFBundleShortVersionString": "1.2.3"})
        )
        self.changelog = self.root / "CHANGELOG.md"
        self.notes = "## Unreleased\n\n## [1.2.3] - 2026-01-19\n\n- Current\n\n## [1.2.2] - 2026-01-02\n- Previous\n"

    def check_notes(self, text, tag="v1.2.3", valid=False):
        self.changelog.write_text(text, encoding="utf-8")
        result = subprocess.run([sys.executable, self.script, tag], capture_output=True, text=True)
        if valid:
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), "- Current")
        else:
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, "")

    def test_only_the_requested_release_is_published(self):
        self.check_notes(self.notes.replace("## Unreleased", "## Unreleased\n- Future"), valid=True)

    def test_wrong_version_and_duplicate_entries_fail(self):
        self.check_notes(self.notes, "v1.2.4")
        self.check_notes(self.notes.replace("[1.2.2]", "[1.2.3]"))
        self.check_notes(self.notes.replace("## Unreleased", "## [1.2.4]"))

    def test_date_and_release_notes_are_required(self):
        self.check_notes(self.notes.replace("2026-01-19", "2026-02-31"))
        self.check_notes(self.notes.replace("- Current", ""))
        self.check_notes(self.notes.replace("## [1.2.3]", "## [1.2.4] - 2026-02-10\n\n## [1.2.3]"))

    def test_build_and_verification_reject_invalid_architectures(self):
        for command in (["Scripts/build.sh", "Universal"], ["Scripts/verify-app.sh", "fake", "arm64"]):
            result = subprocess.run(command, cwd=ROOT, capture_output=True)
            self.assertEqual(result.returncode, 2)
