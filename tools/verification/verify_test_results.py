#!/usr/bin/env python3
"""Fail closed when required XCTest cases did not actually pass.

Consumes the complete xcodebuild log, not the tail printed by an old workflow.
The fixed required list prevents deleting a core test to make the gate pass;
source discovery additionally requires every current XCTest method to execute.
"""
import argparse
import json
from pathlib import Path
import re
import sys

CASE = re.compile(r"Test Case '-\[(?:\w+\.)?(\w+) (test\w+)\]' (passed|failed|skipped)")
DECLARATION = re.compile(r"\bclass\s+(\w+)\s*:\s*XCTestCase\b|\bfunc\s+(test\w+)\s*\(")


def declared_tests(paths):
    tests = set()
    for directory in paths:
        for source in sorted(Path(directory).rglob("*.swift")):
            current_class = None
            for match in DECLARATION.finditer(source.read_text()):
                if match.group(1):
                    current_class = match.group(1)
                elif current_class:
                    tests.add(f"{current_class}/{match.group(2)}")
    return tests


def verify(log, required):
    outcomes = {}
    for class_name, method, outcome in CASE.findall(log):
        outcomes.setdefault(f"{class_name}/{method}", []).append(outcome)
    issues = []
    if "** TEST SUCCEEDED **" not in log:
        issues.append("xcodebuild did not report TEST SUCCEEDED")
    if "** TEST FAILED **" in log:
        issues.append("xcodebuild reported TEST FAILED")
    if not outcomes:
        issues.append("No completed XCTest cases were observed")
    for name in sorted(required):
        if name not in outcomes:
            issues.append(f"Required case was not executed: {name}")
        elif outcomes[name] != ["passed"]:
            issues.append(f"Required case did not pass exactly once: {name}")
    for name, values in outcomes.items():
        if any(value != "passed" for value in values):
            issues.append(f"Failure or skip observed: {name}")
    return {
        "status": "passed" if not issues else "failed",
        "required_count": len(required),
        "executed_count": len(outcomes),
        "cases": [{"name": name, "outcomes": outcomes[name]} for name in sorted(outcomes)],
        "issues": issues,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--log", required=True)
    parser.add_argument("--required", required=True)
    parser.add_argument("--group", choices=["standard", "compact"], required=True)
    parser.add_argument("--source", action="append", default=[])
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    fixed = json.loads(Path(args.required).read_text())
    required = set(fixed[args.group])
    required.update(declared_tests(args.source))
    if not required:
        raise SystemExit("Required test list must not be empty")
    report = verify(Path(args.log).read_text(errors="replace"), required)
    Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    sys.exit(main())
