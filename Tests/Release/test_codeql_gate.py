"""Check the release gate using in-memory GitHub Actions responses."""
from contextlib import redirect_stdout
from datetime import datetime, timezone
from io import StringIO
import unittest
from unittest.mock import patch

from Scripts.codeql_gate import check, describe, wait


REPO = "tidus4400/Paint4Mac"
SHA = "0e1fc02cc75d88e50ad3743bdc142bbca5110505"
OTHER_SHA = "1" * 40


def workflow(**changes):
    return {
        "id": 27438052116,
        "name": "Push on main",
        "path": "dynamic/github-code-scanning/codeql",
        "event": "dynamic",
        "head_branch": "main",
        "head_repository": {"full_name": REPO},
        "head_sha": SHA,
        "run_attempt": 1,
        "status": "completed",
        "conclusion": "success",
        **changes,
    }


def analyses(run):
    return [
        {
            "name": f"Analyze ({language})",
            "run_id": run["id"],
            "head_sha": run["head_sha"],
            "run_attempt": run["run_attempt"],
            "status": "completed",
            "conclusion": "success",
        }
        for language in ("actions", "python", "swift")
    ]


def evaluate(runs, jobs=None, *, run_count=None, job_count=None):
    base = f"repos/{REPO}/actions/runs"

    def get(endpoint):
        path = endpoint.partition("?")[0]
        if path == base:
            return {"total_count": len(runs) if run_count is None else run_count, "workflow_runs": runs}
        for run in runs:
            if path == f"{base}/{run['id']}/jobs":
                entries = analyses(run) if jobs is None else jobs
                return {"total_count": len(entries) if job_count is None else job_count, "jobs": entries}
        raise AssertionError(f"Unexpected endpoint {endpoint}")

    # Keep simulated pass messages and fixture URLs out of real release logs.
    with redirect_stdout(StringIO()):
        return check(REPO, SHA, get)


class CodeQLGateTests(unittest.TestCase):
    def test_completed_matching_run_and_all_three_analyses_pass(self):
        self.assertIs(evaluate([workflow()]), True)
        self.assertIs(evaluate([workflow(run_attempt=2)]), True)

    def test_waits_until_matching_run_is_available(self):
        self.assertIs(evaluate([]), False)
        for mismatch in [
            {"head_sha": OTHER_SHA},
            {"path": ".github/workflows/checks.yml"},
            {"event": "pull_request"},
            {"head_branch": "feature"},
            {"head_repository": {"full_name": "someone/Paint4Mac"}},
            {"head_repository": None},
        ]:
            with self.subTest(mismatch=mismatch):
                self.assertIs(evaluate([workflow(**mismatch)]), False)

    def test_newest_matching_run_wins_regardless_of_order(self):
        old = workflow(id=27438052115, conclusion="failure")
        unrelated = workflow(id=27438052117, head_branch="feature", conclusion="failure")
        self.assertIs(evaluate([old, workflow(), unrelated]), True)

    def test_old_success_cannot_bypass_pending_analysis(self):
        for status in ("queued", "in_progress"):
            with self.subTest(status=status):
                pending = workflow(id=27438052117, status=status, conclusion=None)
                self.assertIs(evaluate([workflow(), pending]), False)

    def test_old_success_cannot_bypass_unsuccessful_completion(self):
        for conclusion in ("failure", "cancelled", "timed_out", "skipped", "neutral", None):
            with self.subTest(conclusion=conclusion), self.assertRaises(RuntimeError):
                latest = workflow(id=27438052117, conclusion=conclusion)
                evaluate([latest, workflow()])

    def test_each_language_is_required_even_if_other_jobs_succeed(self):
        run = workflow()
        for index, job in enumerate(analyses(run)):
            with self.subTest(absent=job["name"]), self.assertRaises(RuntimeError):
                jobs = analyses(run)
                jobs[index]["name"] = "Upload results"
                evaluate([run], jobs)
            for conclusion in ("skipped", "failure", "cancelled"):
                with self.subTest(job=job["name"], conclusion=conclusion), self.assertRaises(RuntimeError):
                    jobs = analyses(run)
                    jobs[index]["conclusion"] = conclusion
                    evaluate([run], jobs)

    def test_jobs_must_be_complete_and_match_the_current_run_and_attempt(self):
        run = workflow(run_attempt=2)
        for mismatch in [
            {"run_id": run["id"] - 1},
            {"head_sha": OTHER_SHA},
            {"run_attempt": 1},
            {"status": "in_progress", "conclusion": None},
            {"conclusion": None},
        ]:
            with self.subTest(mismatch=mismatch), self.assertRaises(RuntimeError):
                jobs = analyses(run)
                jobs[2].update(mismatch)
                evaluate([run], jobs)

    def test_progress_reports_the_running_step_and_elapsed_time(self):
        job = analyses(workflow())[2]
        now = datetime(2026, 12, 16, 20, 52, 33, tzinfo=timezone.utc)
        self.assertIn("success", describe(job, now))
        job.update(status="queued", conclusion=None)
        self.assertIn("queued", describe(job, now))
        job.update(status="in_progress", steps=[
            {"name": "Checkout repository", "status": "completed"},
            {"name": "Autobuild", "status": "in_progress", "started_at": "2026-12-16T20:38:03Z"},
        ])
        self.assertEqual(describe(job, now), "Analyze (swift) — Autobuild (14m 30s)")

    def test_wait_rechecks_pending_scan_and_accepts_success(self):
        with patch("Scripts.codeql_gate.check", side_effect=[False, True]) as poll, \
                patch("Scripts.codeql_gate.time.sleep") as sleep, redirect_stdout(StringIO()):
            wait(REPO, SHA, timeout=600)
        self.assertEqual(poll.call_count, 2)
        sleep.assert_called_once_with(30)

    def test_pending_scan_blocks_the_final_one_shot_check(self):
        with patch("Scripts.codeql_gate.check", return_value=False), \
                patch("Scripts.codeql_gate.time.sleep") as sleep, self.assertRaises(RuntimeError):
            wait(REPO, SHA, timeout=0)
        sleep.assert_not_called()

    def test_partial_run_listing_could_hide_a_newer_result(self):
        with self.assertRaises(RuntimeError):
            evaluate([workflow()], run_count=2)

    def test_incomplete_job_listing_cannot_pass(self):
        run = workflow()
        with self.assertRaises(RuntimeError):
            evaluate([run], [])
        with self.assertRaises(RuntimeError):
            evaluate([run], analyses(run), job_count=4)
