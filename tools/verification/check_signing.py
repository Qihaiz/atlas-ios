#!/usr/bin/env python3
"""Read-only validation of a user-signed Atlas app; never needs a private key.

Exit 0: inspected signing metadata checks passed (runtime remains unverified).
Exit 1: mismatch/error. Exit 2: unsigned/missing material or manual review.
Only sanitized findings and certificate hashes are printed.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

EXPECTED_BUNDLE = "com.qihaiz.atlas"
MAX_IPA_BYTES = 512 * 1024 * 1024
MAX_UNPACKED_BYTES = 1024 * 1024 * 1024


def allowed_value(actual, allowed):
    """Provisioning-profile allowance, including terminal wildcard prefixes."""
    if isinstance(actual, bool):
        return isinstance(allowed, bool) and (not actual or allowed)
    if isinstance(actual, str):
        if not isinstance(allowed, str) or "*" in actual:
            return False
        if "*" not in allowed:
            return actual == allowed
        return allowed.count("*") == 1 and allowed.endswith("*") and actual.startswith(allowed[:-1])
    if isinstance(actual, list):
        return isinstance(allowed, list) and all(any(allowed_value(item, candidate) for candidate in allowed) for item in actual)
    if isinstance(actual, dict):
        return isinstance(allowed, dict) and all(key in allowed and allowed_value(value, allowed[key]) for key, value in actual.items())
    return type(actual) is type(allowed) and actual == allowed


def validate_metadata(bundle_id, signed, profile, signer_der, now=None, device_udid=None):
    now = now or datetime.now(timezone.utc)
    issues, review = [], []
    if not isinstance(signed, dict) or not isinstance(profile, dict):
        return {"status": "failed", "issues": ["invalid_metadata_shape"], "review": [], "runtime_capabilities": "unverified"}
    if bundle_id != EXPECTED_BUNDLE:
        issues.append("bundle_id_changed")
    expiry = profile.get("ExpirationDate")
    if not isinstance(expiry, datetime):
        issues.append("profile_expiration_missing")
    else:
        if expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
        if expiry <= now:
            issues.append("profile_expired")
    entitlement_allowance = profile.get("Entitlements", {})
    if not isinstance(entitlement_allowance, dict):
        entitlement_allowance = {}
        issues.append("profile_entitlements_invalid")
    prefixes = profile.get("ApplicationIdentifierPrefix", [])
    teams = profile.get("TeamIdentifier", [])
    if not isinstance(prefixes, list) or not all(isinstance(value, str) for value in prefixes):
        prefixes = []
        issues.append("profile_prefixes_invalid")
    if not isinstance(teams, list) or not all(isinstance(value, str) for value in teams):
        teams = []
        issues.append("profile_teams_invalid")
    app_id = signed.get("application-identifier")
    if not isinstance(app_id, str) or not any(app_id == prefix + "." + bundle_id for prefix in prefixes if isinstance(prefix, str)):
        issues.append("application_identifier_prefix_or_bundle_mismatch")
    team = signed.get("com.apple.developer.team-identifier")
    if not isinstance(team, str) or team not in teams:
        issues.append("team_identifier_mismatch")
    for key, actual in signed.items():
        if key not in entitlement_allowance or not allowed_value(actual, entitlement_allowance[key]):
            issues.append("entitlement_not_permitted:" + key)
    groups = signed.get("keychain-access-groups", [])
    if not isinstance(groups, list):
        groups = []
        issues.append("keychain_groups_invalid")
    atlas_keychain_groups = {prefix + "." + EXPECTED_BUNDLE for prefix in prefixes}
    for group in groups:
        if not isinstance(group, str) or not any(group.startswith(prefix + ".") for prefix in prefixes if isinstance(prefix, str)):
            issues.append("keychain_prefix_mismatch")
        elif group not in atlas_keychain_groups:
            # A profile allowance does not establish ownership of a vendor's shared group.
            review.append("keychain_group_ownership_requires_review")
    certificates = profile.get("DeveloperCertificates", [])
    if not isinstance(certificates, list) or not signer_der or signer_der not in certificates:
        issues.append("signing_certificate_not_in_profile")
    if profile.get("ProvisionedDevices"):
        if device_udid is None:
            review.append("device_registration_not_checked")
        elif device_udid not in profile["ProvisionedDevices"]:
            issues.append("device_not_in_profile")
    elif not profile.get("ProvisionsAllDevices"):
        review.append("distribution_profile_installation_path_requires_device_verification")
    for key in ("com.apple.security.application-groups", "com.apple.developer.icloud-container-identifiers", "com.apple.developer.ubiquity-container-identifiers"):
        if signed.get(key):
            review.append("container_ownership_requires_review:" + key)
    return {
        "status": "failed" if issues else ("needs_review" if review else "metadata_checks_passed"),
        "issues": sorted(set(issues)),
        "review": sorted(set(review)),
        "signer_sha256": hashlib.sha256(signer_der).hexdigest() if signer_der else None,
        "runtime_capabilities": "unverified",
    }


def safe_extract_ipa(archive, destination):
    archive = Path(archive)
    if archive.stat().st_size > MAX_IPA_BYTES:
        raise ValueError("IPA exceeds inspection size limit")
    destination = Path(destination)
    with zipfile.ZipFile(archive) as zipped:
        infos = zipped.infolist()
        if len(infos) > 20000 or sum(item.file_size for item in infos) > MAX_UNPACKED_BYTES:
            raise ValueError("IPA exceeds unpacked inspection limit")
        seen = set()
        for item in infos:
            path = PurePosixPath(item.filename)
            if path.is_absolute() or ".." in path.parts or "\\" in item.filename or item.filename in seen:
                raise ValueError("Unsafe or duplicate IPA path")
            seen.add(item.filename)
            if stat.S_ISLNK(item.external_attr >> 16):
                raise ValueError("Symlinks are not accepted by this inspection tool")
        zipped.extractall(destination)
    applications = list((destination / "Payload").glob("*.app"))
    if len(applications) != 1:
        raise ValueError("IPA must contain exactly one top-level application")
    return applications[0]


def command(args):
    result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
    if result.returncode:
        raise ValueError("Signing inspection command failed: " + Path(args[0]).name)
    return result.stdout


def inspect_app(app, temporary, device_udid):
    info = plistlib.loads((app / "Info.plist").read_bytes())
    profile_path = app / "embedded.mobileprovision"
    if not profile_path.is_file():
        return {"status": "unverified", "issues": ["embedded_profile_absent"], "runtime_capabilities": "unverified"}
    command(["codesign", "--verify", "--strict", str(app)])
    signed = plistlib.loads(command(["codesign", "--display", "--entitlements", "-", "--xml", str(app)]))
    profile = plistlib.loads(command(["security", "cms", "-D", "-i", str(profile_path)]))
    certificate_prefix = temporary / "signer-"
    command(["codesign", "--display", "--extract-certificates", str(certificate_prefix), str(app)])
    certificate = Path(str(certificate_prefix) + "0")
    signer_der = certificate.read_bytes() if certificate.is_file() else b""
    report = validate_metadata(info.get("CFBundleIdentifier", ""), signed, profile, signer_der, device_udid=device_udid)
    if signer_der:
        # Do not print certificate subject or account identifiers.
        dates = command(["openssl", "x509", "-inform", "DER", "-in", str(certificate), "-noout", "-dates"]).decode("ascii")
        values = dict(line.split("=", 1) for line in dates.splitlines() if "=" in line)
        start = datetime.strptime(values["notBefore"], "%b %d %H:%M:%S %Y %Z").replace(tzinfo=timezone.utc)
        end = datetime.strptime(values["notAfter"], "%b %d %H:%M:%S %Y %Z").replace(tzinfo=timezone.utc)
        if not start <= datetime.now(timezone.utc) < end:
            report["issues"].append("signing_certificate_expired_or_invalid")
            report["status"] = "failed"
    extensions = sorted((app / "PlugIns").glob("*.appex")) if (app / "PlugIns").exists() else []
    if extensions:
        # Atlas currently has no extension target. Do not pretend the parent
        # profile also authorizes an unexpected extension.
        report["review"].append("unexpected_extensions_require_individual_profile_validation")
        if report["status"] != "failed":
            report["status"] = "needs_review"
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app_or_ipa", type=Path)
    parser.add_argument("--device-udid", help="Optional local device check; never written to report")
    args = parser.parse_args()
    report = {"status": "unverified", "issues": [], "runtime_capabilities": "unverified"}
    try:
        if sys.platform != "darwin" or not all(shutil.which(tool) for tool in ("codesign", "security", "openssl")):
            report["issues"] = ["macos_signing_tools_unavailable"]
        else:
            with tempfile.TemporaryDirectory(prefix="atlas-signing-") as directory:
                temporary = Path(directory)
                app = args.app_or_ipa
                if app.suffix.lower() == ".ipa":
                    app = safe_extract_ipa(app, temporary / "unpacked")
                if app.suffix != ".app" or not app.is_dir():
                    raise ValueError("Input must be a signed .app or .ipa")
                report = inspect_app(app, temporary, args.device_udid)
    except (ValueError, KeyError, TypeError, OSError, plistlib.InvalidFileException, zipfile.BadZipFile):
        report = {"status": "failed", "issues": ["inspection_failed_invalid_or_unreadable_material"], "runtime_capabilities": "unverified"}
    print(json.dumps(report, indent=2))
    return 0 if report["status"] == "metadata_checks_passed" else (2 if report["status"] in ("unverified", "needs_review") else 1)


if __name__ == "__main__":
    sys.exit(main())
