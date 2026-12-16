"""Require GitHub's default CodeQL analysis of the release commit on main."""
import argparse
import json
import os
import subprocess
import sys
import time

CODEQL_PATH = "dynamic/github-code-scanning/codeql"
REQUIRED = {"Analyze (actions)", "Analyze (python)", "Analyze (swift)"}


def github(endpoint):
    return json.loads(subprocess.check_output(["gh", "api", endpoint], timeout=30))


def complete_list(response, key):
    entries = response[key]
    if len(entries) != response["total_count"]:
        raise RuntimeError(f"Incomplete GitHub response for {key}")
    return entries


def check(repo, sha, get):
    # The default CodeQL setup scans main. A tag has its own Actions run, but
    # the commit to sign must have a successful scan on the original branch.
    base = f"repos/{repo}/actions/runs"
    response = get(f"{base}?branch=main&event=dynamic&head_sha={sha}&per_page=100")
    runs = [
        run for run in complete_list(response, "workflow_runs")
        if run["path"] == CODEQL_PATH and run["event"] == "dynamic"
        and run["head_branch"] == "main" and run["head_sha"] == sha
        and (run["head_repository"] or {}).get("full_name") == repo
    ]
    if not runs:
        return False

    # Never use an older green result while a replacement scan is pending.
    run = max(runs, key=lambda item: item["id"])
    if run["status"] != "completed":
        return False
    run_id = run["id"]
    link = f"https://github.com/{repo}/actions/runs/{run_id}"
    if run["conclusion"] != "success":
        raise RuntimeError(f"CodeQL ended with {run['conclusion']} for {sha} ({link})")

    jobs = complete_list(get(f"{base}/{run_id}/jobs?filter=latest&per_page=100"), "jobs")
    missing = REQUIRED.difference(job["name"] for job in jobs)
    if missing:
        raise RuntimeError(f"Missing CodeQL analyses {sorted(missing)} ({link})")
    for job in jobs:
        if (job["run_id"] != run_id or job["run_attempt"] != run["run_attempt"]
                or job["head_sha"] != sha or job["status"] != "completed"
                or job["conclusion"] != "success"):
            raise RuntimeError(f"No matching successful result for {job['name']} ({link})")
    print(f"CodeQL passed for {sha} ({link}, attempt {run['run_attempt']})")
    return True


def wait(repo, sha, timeout):
    deadline = time.monotonic() + timeout
    while not check(repo, sha, github):
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise RuntimeError(f"No completed CodeQL scan on main for {sha} within {timeout}s")
        print(f"Waiting for CodeQL on main for {sha} ({int(remaining)}s left)", flush=True)
        time.sleep(min(30, remaining))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timeout", type=int, default=3600, help="Seconds to wait, 0 to check once")
    args = parser.parse_args()
    try:
        wait(os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_SHA"], args.timeout)
    except (RuntimeError, subprocess.SubprocessError, KeyError, ValueError) as error:
        sys.exit(f"CodeQL gate blocked release. {error}")
