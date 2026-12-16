"""Report project code only from SwiftPM's LLVM coverage export."""
import json
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parents[1]
files = json.loads(pathlib.Path(sys.argv[1]).read_text())["data"][0]["files"]
print("## Test coverage\n\n| Source | Lines hit | Coverage |\n|---|---:|---:|")
for entry in sorted(files, key=lambda value: value["filename"]):
    path = pathlib.Path(entry["filename"])
    if root / "Sources" not in path.parents:
        continue
    lines = entry["summary"]["lines"]
    print(f"| {path.name} | {lines['covered']}/{lines['count']} | {lines['percent']:.1f}% |")
