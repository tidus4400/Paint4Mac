#!/usr/bin/env python3
"""Check the bundle version and emit just its dated changelog entry."""
import datetime
import pathlib
import plistlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[1]
with (root / "Resources/Info.plist").open("rb") as source:
    version = plistlib.load(source)["CFBundleShortVersionString"]
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
    sys.exit("Expected a three-part macOS version.")
if len(sys.argv) > 1 and sys.argv[1:] != ["v" + version]:
    sys.exit(f"Expected tag v{version} to match Resources/Info.plist.")

log = (root / "CHANGELOG.md").read_text(encoding="utf-8")
sections = re.split(r"^## ", log, flags=re.MULTILINE)[1:]
if not sections or sections[0].splitlines()[0] != "Unreleased":
    sys.exit("Keep an Unreleased section at the top of CHANGELOG.md.")
entries = [s for s in sections if s.startswith(f"[{version}] ")]
if len(entries) != 1 or entries[0] != sections[1]:
    sys.exit(f"Expected one entry for {version} as the newest release.")
heading, _, body = entries[0].partition("\n")
if not re.fullmatch(rf"\[{re.escape(version)}\] - [0-9]{{4}}-[0-9]{{2}}-[0-9]{{2}}", heading):
    sys.exit("Use a dated changelog heading, for example ## [0.1.0] - 2026-12-16.")
datetime.date.fromisoformat(heading.split(" - ")[1])
body = re.split(r"^\[[^\]]+\]: ", body, maxsplit=1, flags=re.MULTILINE)[0].strip()
if not re.search(r"^- \S", body, re.MULTILINE):
    sys.exit("Add release notes to CHANGELOG.md before publishing.")
print(body)
