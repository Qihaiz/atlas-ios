#!/usr/bin/env python3
"""Verify exported, named XCTest screenshot evidence exists for each lane."""
import argparse
import json
from pathlib import Path
import sys


def check(directory, required):
    root = Path(directory)
    pngs = list(root.rglob("*.png"))
    manifests = list(root.rglob("*.json"))
    text = "\n".join(path.read_text(errors="replace") for path in manifests)
    text += "\n" + "\n".join(str(path.relative_to(root)) for path in pngs)
    issues = []
    if not pngs:
        issues.append("No PNG attachments exported from XCTest result")
    for marker in required:
        if marker not in text:
            issues.append(f"Missing named XCTest screenshot: {marker}")
    valid = 0
    for path in pngs:
        with path.open("rb") as file:
            if file.read(8) != b"\x89PNG\r\n\x1a\n":
                issues.append("Invalid PNG attachment: " + path.name)
            else:
                valid += 1
    if valid < len(required):
        issues.append("Fewer actual screenshots than required capture checkpoints")
    return {"status": "passed" if not issues else "failed", "png_count": valid, "required": required, "issues": issues}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", required=True)
    parser.add_argument("--compact", action="store_true")
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    markers = ["atlas-large-text-editor", "atlas-large-data-search"] if args.compact else [
        "atlas-empty-home", "atlas-name-only-account", "atlas-name-only-asset",
        "atlas-linked-identity", "atlas-delete-undo", "atlas-relaunch-records",
        "atlas-large-text-editor", "atlas-large-data-search",
    ]
    report = check(args.directory, markers)
    Path(args.output).write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    sys.exit(main())
