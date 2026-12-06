#!/usr/bin/env python3
"""Record only build metadata; never dump the process environment."""
import argparse
import json
import os
from pathlib import Path
import platform
import subprocess


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    report = {
        "git_sha": output("git", "rev-parse", "HEAD"),
        "branch": os.environ.get("GITHUB_REF_NAME"),
        "run_id": os.environ.get("GITHUB_RUN_ID"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "run_url": "https://github.com/" + os.environ.get("GITHUB_REPOSITORY", "Qihaiz/atlas-ios") + "/actions/runs/" + os.environ.get("GITHUB_RUN_ID", ""),
        "xcode": output("xcodebuild", "-version"),
        "iphoneos_sdk": output("xcrun", "--sdk", "iphoneos", "--show-sdk-version"),
        "iphonesimulator_sdk": output("xcrun", "--sdk", "iphonesimulator", "--show-sdk-version"),
        "xcodegen": output("xcodegen", "--version"),
        "python": platform.python_version(),
        "host": platform.platform(),
    }
    Path(args.output).write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
