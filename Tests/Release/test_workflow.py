"""Check the real workflow's triggers, privileges and release dependencies."""
import json
from pathlib import Path
import subprocess
import unittest

WORKFLOW = Path(__file__).resolve().parents[2] / ".github/workflows/checks.yml"
RELEASE = ("github.event_name == 'push' && github.ref_type == 'tag' "
           "&& github.repository == 'tidus4400/Paint4Mac'")


def load_workflow(path):
    # Use the system Ruby YAML parser so clean Mac runners need no pip install.
    return json.loads(subprocess.check_output([
        "/usr/bin/ruby", "-ryaml", "-rjson", "-e",
        "puts JSON.generate(YAML.load_file(ARGV[0]))", str(path),
    ]))


class WorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workflow = load_workflow(WORKFLOW)
        cls.jobs = cls.workflow["jobs"]

    def test_only_release_tag_pushes_enable_scanning_and_signing(self):
        # YAML 1.1 parsers can read the key 'on' as a boolean.
        events = self.workflow.get("on", self.workflow.get("true"))
        self.assertEqual(events["push"], {"branches": ["**"], "tags": ["v*.*.*"]})
        self.assertIn("pull_request", events)
        self.assertNotIn("if", self.jobs["build"])
        for job in ("codeql", "sign"):
            self.assertEqual(self.jobs[job]["if"], RELEASE)

    def test_codeql_analyzes_every_language_on_the_checked_out_commit(self):
        scan = self.jobs["codeql"]
        self.assertCountEqual(scan["strategy"]["matrix"]["include"], [
            {"language": "actions", "runner": "ubuntu-latest", "mode": "none"},
            {"language": "python", "runner": "ubuntu-latest", "mode": "none"},
            {"language": "swift", "runner": "macos-15", "mode": "manual"},
        ])
        self.assertFalse(scan["strategy"]["fail-fast"])
        checkout, init, build, analyze = scan["steps"]
        self.assertTrue(checkout["uses"].startswith("actions/checkout@"))
        self.assertNotIn("ref", checkout["with"])
        self.assertTrue(init["uses"].startswith("github/codeql-action/init@"))
        self.assertEqual(init["with"]["languages"], "${{ matrix.language }}")
        self.assertEqual(init["with"]["build-mode"], "${{ matrix.mode }}")
        self.assertEqual(build["if"], "matrix.language == 'swift'")
        self.assertIn("swift build --arch arm64", build["run"])
        self.assertTrue(analyze["uses"].startswith("github/codeql-action/analyze@"))
        self.assertIs(analyze["with"]["wait-for-processing"], True)
        self.assertNotIn("if", analyze)

    def test_release_fails_closed(self):
        self.assertCountEqual(self.jobs["sign"]["needs"], ["build", "codeql"])
        self.assertEqual(self.jobs["verify-release"]["needs"], "sign")
        self.assertCountEqual(self.jobs["publish"]["needs"], ["verify-release", "codeql"])
        for name in ("verify-release", "publish"):
            self.assertNotIn("if", self.jobs[name])  # Require implicit success().
        for job in self.jobs.values():
            self.assertNotIn("continue-on-error", job)
            for step in job.get("steps", []):
                self.assertNotIn("continue-on-error", step)

    def test_both_architectures_are_tested_before_and_after_signing(self):
        for name in ("build", "verify-release"):
            job = self.jobs[name]
            self.assertCountEqual(job["strategy"]["matrix"]["include"], [
                {"target": "Intel", "runner": "macos-15-intel"},
                {"target": "AppleSilicon", "runner": "macos-15"},
            ])
            self.assertIn("Scripts/test-package.sh", json.dumps(job["steps"]))

    def test_tap_notification_passes_only_the_named_secret_after_publication(self):
        notify = self.jobs["homebrew"]
        self.assertEqual(notify, {
            "needs": "publish",
            "permissions": {},
            "uses": "./.github/workflows/dispatch-tap.yml",
            "secrets": {"HOMEBREW_TAP_DISPATCH": "${{ secrets.HOMEBREW_TAP_DISPATCH }}"},
        })

    def test_manual_retry_uses_the_same_dispatch_and_secret_mapping(self):
        retry = load_workflow(WORKFLOW.with_name("homebrew.yml"))
        self.assertEqual(set(retry.get("on", retry.get("true"))), {"workflow_dispatch"})
        self.assertEqual(retry["permissions"], {})
        self.assertEqual(retry["jobs"]["notify"], {
            key: value for key, value in self.jobs["homebrew"].items() if key != "needs"
        })

    def test_dispatch_requires_the_protected_environment_token(self):
        child = load_workflow(WORKFLOW.with_name("dispatch-tap.yml"))
        self.assertEqual(child["permissions"], {})
        events = child.get("on", child.get("true"))
        self.assertEqual(events, {"workflow_call": {
            "secrets": {"HOMEBREW_TAP_DISPATCH": {"required": True}},
        }})
        job = child["jobs"]["notify"]
        self.assertEqual(job["environment"], "homebrew-tap")
        self.assertIn("github.ref_type == 'tag'", job["if"])
        self.assertIn("github.ref == 'refs/heads/main'", job["if"])
        trigger, = job["steps"]
        self.assertEqual(trigger["env"], {"GH_TOKEN": "${{ secrets.HOMEBREW_TAP_DISPATCH }}"})
        self.assertIn("gh workflow run update.yml --repo tidus4400/homebrew-tap --ref main", trigger["run"])
        self.assertNotIn("${{", trigger["run"])
        self.assertIn("exit 1", trigger["run"])
        self.assertNotIn("exit 0", trigger["run"])

    def test_only_signing_gets_signing_credentials_and_only_publish_writes_releases(self):
        self.assertEqual(self.workflow["permissions"], {"contents": "read"})
        signing = self.jobs["sign"]
        self.assertEqual(signing["environment"], "macos-signing")
        secrets = ("BUILD_CERTIFICATE_BASE64", "P12_PASSWORD", "APPLE_API_KEY_BASE64",
                   "APPLE_API_KEY_ID", "APPLE_API_ISSUER_ID")
        step, = [s for s in signing["steps"] if s.get("run") == "Scripts/sign-release.sh"]
        self.assertEqual(step["env"], {key: "${{ secrets." + key + " }}" for key in secrets})
        self.assertNotIn("env", signing)
        for other in signing["steps"]:
            if other is not step:
                self.assertNotIn("secrets.", json.dumps(other))
        for name, job in self.jobs.items():
            if name != "sign":
                self.assertNotIn("environment", job)
                for key in secrets:
                    self.assertNotIn("secrets." + key, json.dumps(job))
            if name not in ("sign", "homebrew"):
                self.assertNotIn("secrets.", json.dumps(job))
            self.assertEqual(job.get("permissions", {}).get("contents") == "write",
                             name == "publish")
        self.assertEqual(self.jobs["codeql"]["permissions"]["security-events"], "write")
