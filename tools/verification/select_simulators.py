#!/usr/bin/env python3
"""Select deterministic normal/compact iPhones supported by the installed SDK.

Creates isolated CI devices from available device types. It never erases or
reuses an existing simulator. Missing compact coverage is a failure, not a skip.
"""
import json
from pathlib import Path
import re
import subprocess
import sys


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def version(value):
    parts = tuple(int(x) for x in re.findall(r"\d+", value))
    return (parts + (0, 0, 0))[:3]


def main():
    data = json.loads(run("xcrun", "simctl", "list", "-j"))
    sdk = version(run("xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"))
    runtimes = [
        item for item in data["runtimes"]
        if item.get("isAvailable") and ".iOS-" in item["identifier"]
        and (26, 0, 0) <= version(item["version"]) <= sdk
    ]
    if not runtimes:
        raise SystemExit("No available iOS >= 26 simulator runtime compatible with selected SDK")
    runtime = max(runtimes, key=lambda item: version(item["version"]))
    types = {item["name"]: item["identifier"] for item in data["devicetypes"] if item["name"].startswith("iPhone")}
    preferences = {
        "compact": ["iPhone SE (3rd generation)", "iPhone 13 mini", "iPhone 12 mini", "iPhone 16e", "iPhone 16", "iPhone 17"],
        "standard": ["iPhone 17 Pro", "iPhone 16 Pro", "iPhone 17 Pro Max", "iPhone 16 Pro Max", "iPhone 17"],
    }
    selected = {}
    for profile in ("compact", "standard"):
        errors = []
        for name in preferences[profile]:
            if name not in types or name in [v["name"] for v in selected.values()]:
                continue
            result = subprocess.run(
                ["xcrun", "simctl", "create", f"Atlas-{profile}", types[name], runtime["identifier"]],
                capture_output=True, text=True,
            )
            if result.returncode == 0:
                selected[profile] = {"name": name, "udid": result.stdout.strip(), "runtime": runtime["name"], "runtime_identifier": runtime["identifier"]}
                break
            errors.append(f"{name}: simulator rejected this device/runtime combination")
        if profile not in selected:
            raise SystemExit(f"No supported {profile} device could be created: " + "; ".join(errors))
    output = Path(sys.argv[1])
    output.write_text(json.dumps(selected, indent=2) + "\n")
    print(json.dumps(selected, indent=2))


if __name__ == "__main__":
    main()
