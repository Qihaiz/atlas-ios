#!/usr/bin/env python3
"""Validate the unsigned IPA and bind its digest to the exact CI revision."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import plistlib
import re
import struct
import sys
import zipfile

EXPECTED_BUNDLE = "com.qihaiz.atlas"
CPU_ARM64 = 0x0100000C


def macho_architectures(data):
    if len(data) < 8:
        raise ValueError("Executable is not Mach-O")
    magic = data[:4]
    if magic in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe"):
        cpus = [struct.unpack_from("<I", data, 4)[0]]
    elif magic in (b"\xfe\xed\xfa\xcf", b"\xfe\xed\xfa\xce"):
        cpus = [struct.unpack_from(">I", data, 4)[0]]
    elif magic in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
        count = struct.unpack_from(">I", data, 4)[0]
        stride = 32 if magic[-1] == 0xBF else 20
        if count < 1 or count > 16 or len(data) < 8 + count * stride:
            raise ValueError("Invalid universal Mach-O header")
        cpus = [struct.unpack_from(">I", data, 8 + index * stride)[0] for index in range(count)]
    else:
        raise ValueError("Executable is not Mach-O")
    return ["arm64" if cpu == CPU_ARM64 else f"cpu-{cpu}" for cpu in cpus]


def inspect(ipa, sha):
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("Exact 40-character Git SHA required")
    with zipfile.ZipFile(ipa) as zipped:
        names = zipped.namelist()
        plist_names = [name for name in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", name)]
        if len(plist_names) != 1 or len(names) != len(set(names)):
            raise ValueError("Expected one application and no duplicate archive entries")
        info_name = plist_names[0]
        info = plistlib.loads(zipped.read(info_name))
        if info.get("CFBundleIdentifier") != EXPECTED_BUNDLE:
            raise ValueError("Bundle ID changed")
        if info.get("MinimumOSVersion") != "26.0":
            raise ValueError("Unexpected minimum iOS version")
        if info.get("AtlasCommit") != sha:
            raise ValueError("IPA is not stamped with this exact revision")
        if any(name.endswith("embedded.mobileprovision") or "/_CodeSignature/" in name for name in names):
            raise ValueError("Expected an unsigned IPA without signing material")
        executable = info.get("CFBundleExecutable", "")
        if not executable or "/" in executable or "\\" in executable:
            raise ValueError("Invalid executable name")
        binary = zipped.read(info_name.rsplit("/", 1)[0] + "/" + executable)
        architectures = macho_architectures(binary)
        if "arm64" not in architectures:
            raise ValueError("Device arm64 executable is missing")
    digest = hashlib.sha256()
    with Path(ipa).open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return {
        "schema": 1,
        "git_sha": sha,
        "ipa_sha256": digest.hexdigest(),
        "ipa_bytes": Path(ipa).stat().st_size,
        "bundle_id": info["CFBundleIdentifier"],
        "version": info.get("CFBundleShortVersionString"),
        "build": info.get("CFBundleVersion"),
        "minimum_ios": info["MinimumOSVersion"],
        "architectures": architectures,
        "signing": "unsigned; physical-device capabilities unverified",
        "generated_utc": datetime.now(timezone.utc).isoformat(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ipa", required=True)
    parser.add_argument("--sha", required=True)
    parser.add_argument("--environment", required=True)
    parser.add_argument("--simulators", required=True)
    parser.add_argument("--tests", action="append", required=True)
    parser.add_argument("--screenshots", action="append", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    try:
        report = inspect(args.ipa, args.sha)
        report["environment"] = json.loads(Path(args.environment).read_text())
        report["simulators"] = json.loads(Path(args.simulators).read_text())
        report["tests"] = [json.loads(Path(path).read_text()) for path in args.tests]
        report["screenshots"] = [json.loads(Path(path).read_text()) for path in args.screenshots]
        if any(item["status"] != "passed" for item in report["tests"] + report["screenshots"]):
            raise ValueError("Required test or screenshot gate did not pass")
        Path(args.output).write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
        print(json.dumps(report, ensure_ascii=False, indent=2))
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as error:
        print("IPA validation failed: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
