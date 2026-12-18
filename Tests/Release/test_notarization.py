"""Exercise the actual release script with local stand-ins for Apple services."""
import base64
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[2]

# A ticket changes the bytes of a product. Require the app ticket before
# making a disk image and a distinct disk ticket before hashing the downloads.
TOOLS = r'''#!/bin/bash
set -euo pipefail
case "${0##*/}" in
    security)
        case "$1" in
            find-identity) echo '1) 0123456789ABCDEF0123456789ABCDEF01234567 "Developer ID Application: Test"' ;;
            unlock-keychain) touch unlocked ;;
            lock-keychain) rm unlocked ;;
        esac ;;
    codesign)
        [[ $1 == --verify || -f unlocked ]] ;;
    hdiutil)
        if [[ $1 == create ]]; then
            while [[ $1 != -srcfolder ]]; do shift; done
            cat "$2/Paint4Mac.app/ticket" > "${!#}"
        fi ;;
    xcrun)
        [[ ! -e unlocked ]]
        case "$1 $2" in
            "notarytool submit")
                [[ -s "$3" && "$4" == --key && "$(cat "$5")" == fake-private-key ]]
                [[ "$6" == --key-id && "$7" == key-id && "$8" == --issuer && "$9" == issuer-id ]]
                echo "${3##*/}" >> submissions
                printf '{"id":"%s"}\n' "${3##*/}" ;;
            "notarytool wait")
                if [[ $3 == "$FAIL_AT" ]]; then
                    if [[ $RESULT == timeout ]]; then exit 1; fi
                    if [[ $RESULT == missing ]]; then echo '{}'; exit 0; fi
                    printf '{"status":"%s"}\n' "$RESULT"
                else
                    echo '{"status":"Accepted"}'
                fi ;;
            "notarytool log") echo "log for $3" ;;
            "stapler staple")
                case "$3" in
                    *.app) echo app > "$3/ticket" ;;
                    *.dmg) echo disk >> "$3" ;;
                    *) exit 1 ;;
                esac ;;
            "stapler validate")
                [[ $3 != "$BAD_TICKET" ]] ;;
            *) exit 1 ;;
        esac ;;
    *) exit 1 ;;
esac
'''


class NotarizationTests(unittest.TestCase):
    def release(self, success=False, **settings):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        scripts = root / "Scripts"
        scripts.mkdir()
        shutil.copy(ROOT / "Scripts/sign-release.sh", scripts)
        (scripts / "verify-app.sh").symlink_to("/usr/bin/true")
        for target in ("Intel", "AppleSilicon"):
            app = root / "build" / target / "Paint4Mac.app"
            app.mkdir(parents=True)
            (app / "target").write_text(target)
        for name in ("security", "codesign", "xcrun", "hdiutil"):
            tool = scripts / name
            tool.write_text(TOOLS)
            tool.chmod(0o700)
        runner = root / "runner"
        runner.mkdir()
        env = {
            "PATH": f"{scripts}:/usr/bin:/bin", "RUNNER_TEMP": str(runner),
            "BUILD_CERTIFICATE_BASE64": "ZHVtbXk=", "P12_PASSWORD": "fake",
            "APPLE_API_KEY_BASE64": base64.b64encode(b"fake-private-key").decode(),
            "APPLE_API_KEY_ID": "key-id", "APPLE_API_ISSUER_ID": "issuer-id",
            "FAIL_AT": "", "RESULT": "", "BAD_TICKET": "", **settings,
        }
        result = subprocess.run(["Scripts/sign-release.sh"], cwd=root, env=env,
                                text=True, capture_output=True)
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        self.assertEqual(list(runner.iterdir()), [])
        self.assertNotIn("fake-private-key", result.stdout + result.stderr)
        self.assertEqual((root / "dist/SHA256SUMS.txt").exists(), success)
        return root, result.stderr

    def test_submits_four_archives_and_hashes_only_finished_packages(self):
        root, _ = self.release(success=True)
        dist = root / "dist"
        files = []
        for target in ("Intel", "AppleSilicon"):
            base = "Paint4Mac-" + target
            files.extend([base + ".zip", base + ".dmg"])
            with zipfile.ZipFile(dist / (base + ".zip")) as archive:
                self.assertEqual(archive.read("Paint4Mac.app/ticket"), b"app\n")
                self.assertEqual(archive.read("Paint4Mac.app/target"), target.encode())
            self.assertEqual((dist / (base + ".dmg")).read_text(), "app\ndisk\n")
        self.assertEqual((root / "submissions").read_text().splitlines(), files)
        self.assertCountEqual([p.name for p in dist.iterdir()], files + ["SHA256SUMS.txt"])
        subprocess.run(["shasum", "-a", "256", "-c", "SHA256SUMS.txt"], cwd=dist, check=True)

    def test_requires_explicit_acceptance_and_reports_the_failed_submission(self):
        for result in ("Invalid", "Rejected", "In Progress", "missing", "timeout"):
            with self.subTest(result=result):
                root, errors = self.release(FAIL_AT="Paint4Mac-Intel.zip", RESULT=result)
                self.assertIn("log for Paint4Mac-Intel.zip", errors)
                self.assertFalse((root / "build/Intel/Paint4Mac.app/ticket").exists())
        root, errors = self.release(FAIL_AT="Paint4Mac-AppleSilicon.dmg", RESULT="Invalid")
        self.assertIn("log for Paint4Mac-AppleSilicon.dmg", errors)
        self.assertFalse((root / "dist/Paint4Mac-AppleSilicon.zip").exists())

    def test_missing_credentials_or_invalid_tickets_stop_the_release(self):
        for secret in ("APPLE_API_KEY_BASE64", "APPLE_API_KEY_ID", "APPLE_API_ISSUER_ID"):
            with self.subTest(secret=secret):
                root, _ = self.release(**{secret: ""})
                self.assertFalse((root / "submissions").exists())
        for product in ("build/Intel/Paint4Mac.app", "dist/Paint4Mac-Intel.dmg"):
            with self.subTest(product=product):
                root, _ = self.release(BAD_TICKET=product)
                self.assertFalse((root / "dist/Paint4Mac-Intel.zip").exists())
