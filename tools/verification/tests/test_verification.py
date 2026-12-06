"""Synthetic adversarial fixtures for signing, package and evidence gates."""
from copy import deepcopy
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import plistlib
import stat
import struct
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_signing import allowed_value, safe_extract_ipa, validate_metadata
from ipa_manifest import inspect, macho_architectures
from verify_screenshots import check as check_screenshots
from verify_test_results import verify, declared_tests


class SigningPolicyTests(unittest.TestCase):
    def setUp(self):
        self.now = datetime(2026, 12, 7, tzinfo=timezone.utc)
        self.certificate = b"synthetic-signing-certificate"
        self.signed = {
            "application-identifier": "PREFIX0001.com.qihaiz.atlas",
            "com.apple.developer.team-identifier": "TEAM000001",
            "keychain-access-groups": ["PREFIX0001.com.qihaiz.atlas"],
            "get-task-allow": False,
        }
        self.profile = {
            "ApplicationIdentifierPrefix": ["PREFIX0001"],
            "TeamIdentifier": ["TEAM000001"],
            "ExpirationDate": self.now + timedelta(days=30),
            "DeveloperCertificates": [self.certificate],
            "ProvisionsAllDevices": True,
            "Entitlements": {
                "application-identifier": "PREFIX0001.com.qihaiz.*",
                "com.apple.developer.team-identifier": "TEAM000001",
                "keychain-access-groups": ["PREFIX0001.*"],
                "get-task-allow": False,
            },
        }

    def validate(self, **kwargs):
        return validate_metadata("com.qihaiz.atlas", self.signed, self.profile, self.certificate, now=self.now, **kwargs)

    def test_valid_prefix_can_differ_from_team(self):
        self.assertEqual(self.validate()["status"], "metadata_checks_passed")

    def test_malformed_profile_shape_fails_closed(self):
        self.assertEqual(validate_metadata("com.qihaiz.atlas", [], self.profile, self.certificate)["status"], "failed")
        self.profile["ApplicationIdentifierPrefix"] = None
        self.profile["TeamIdentifier"] = "not-an-array"
        self.assertEqual(self.validate()["status"], "failed")

    def test_changed_team_or_app_identifier_is_rejected(self):
        for key in ("application-identifier", "com.apple.developer.team-identifier"):
            with self.subTest(key=key):
                changed = deepcopy(self.signed)
                changed[key] = "WRONGTEAM0.com.qihaiz.atlas"
                result = validate_metadata("com.qihaiz.atlas", changed, self.profile, self.certificate, now=self.now)
                self.assertEqual(result["status"], "failed")

    def test_bundle_id_cannot_be_changed_by_resigner(self):
        result = validate_metadata("com.other.app", self.signed, self.profile, self.certificate, now=self.now)
        self.assertIn("bundle_id_changed", result["issues"])

    def test_expired_profile_and_unlisted_certificate_fail(self):
        self.profile["ExpirationDate"] = self.now
        self.profile["DeveloperCertificates"] = [b"another-fixture"]
        result = self.validate()
        self.assertIn("profile_expired", result["issues"])
        self.assertIn("signing_certificate_not_in_profile", result["issues"])

    def test_permission_cannot_be_added_or_truthy_coerced(self):
        self.signed["get-task-allow"] = True
        self.signed["com.apple.developer.icloud-services"] = ["CloudKit"]
        self.assertEqual(self.validate()["status"], "failed")
        self.assertFalse(allowed_value(True, 1))
        self.assertFalse(allowed_value(1, True))

    def test_wildcard_does_not_authorize_neighboring_prefix_or_signed_star(self):
        self.assertTrue(allowed_value("PREFIX0001.com.qihaiz.atlas", "PREFIX0001.*"))
        self.assertFalse(allowed_value("PREFIX0002.com.qihaiz.atlas", "PREFIX0001.*"))
        self.assertFalse(allowed_value("PREFIX0001.*", "PREFIX0001.*"))
        self.assertFalse(allowed_value("PREFIX0001.test", "PREFIX0001.?est"))

    def test_array_allowance_rejects_one_unlisted_group(self):
        self.signed["keychain-access-groups"].append("OTHERTEAM0.shared")
        result = self.validate()
        self.assertEqual(result["status"], "failed")
        self.assertIn("keychain_prefix_mismatch", result["issues"])

    def test_registered_device_missing_cannot_look_verified(self):
        self.profile.pop("ProvisionsAllDevices")
        self.profile["ProvisionedDevices"] = ["synthetic-registered-udid"]
        self.assertEqual(self.validate()["status"], "needs_review")
        self.assertEqual(self.validate(device_udid="wrong-device")["status"], "failed")
        self.assertEqual(self.validate(device_udid="synthetic-registered-udid")["status"], "metadata_checks_passed")
        self.assertNotIn("synthetic-registered-udid", json.dumps(self.validate()))

    def test_shared_container_permission_still_requires_ownership_review(self):
        key = "com.apple.security.application-groups"
        self.profile["Entitlements"][key] = ["group.synthetic"]
        self.signed[key] = ["group.synthetic"]
        result = self.validate()
        self.assertEqual(result["status"], "needs_review")
        self.assertEqual(result["runtime_capabilities"], "unverified")
        self.assertNotIn("group.synthetic", json.dumps(result))


class ArchiveSafetyTests(unittest.TestCase):
    def test_ipa_path_traversal_is_rejected_before_extraction(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            ipa = root / "malformed.ipa"
            with zipfile.ZipFile(ipa, "w") as zipped:
                zipped.writestr("../outside", b"must not escape")
            with self.assertRaises(ValueError):
                safe_extract_ipa(ipa, root / "inside")
            self.assertFalse((root / "outside").exists())

    def test_ipa_symlink_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            ipa = root / "symlink.ipa"
            item = zipfile.ZipInfo("Payload/Atlas.app/link")
            item.external_attr = (stat.S_IFLNK | 0o777) << 16
            with zipfile.ZipFile(ipa, "w") as zipped:
                zipped.writestr(item, b"/somewhere")
            with self.assertRaises(ValueError):
                safe_extract_ipa(ipa, root / "output")

    def test_unsigned_fixture_extracts_without_inventing_profile(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            ipa = root / "unsigned.ipa"
            with zipfile.ZipFile(ipa, "w") as zipped:
                zipped.writestr("Payload/Atlas.app/Info.plist", plistlib.dumps({"CFBundleIdentifier": "com.qihaiz.atlas"}))
            app = safe_extract_ipa(ipa, root / "output")
            self.assertTrue((app / "Info.plist").exists())
            self.assertFalse((app / "embedded.mobileprovision").exists())


class EvidenceGateTests(unittest.TestCase):
    def test_zero_test_green_log_is_rejected(self):
        result = verify("Executed 0 tests\n** TEST SUCCEEDED **", {"SomeTests/testRequired"})
        self.assertEqual(result["status"], "failed")

    def test_missing_skipped_and_failed_required_case_are_rejected(self):
        for outcome in ("skipped", "failed"):
            log = f"Test Case '-[AtlasTests.SomeTests testRequired]' {outcome} (0.1 seconds).\n** TEST SUCCEEDED **"
            self.assertEqual(verify(log, {"SomeTests/testRequired"})["status"], "failed")

    def test_retry_cannot_hide_first_failure(self):
        log = (
            "Test Case '-[AtlasTests.SomeTests testRequired]' failed (0.1 seconds).\n"
            "Test Case '-[AtlasTests.SomeTests testRequired]' passed (0.2 seconds).\n"
            "** TEST SUCCEEDED **"
        )
        self.assertEqual(verify(log, {"SomeTests/testRequired"})["status"], "failed")

    def test_each_named_case_must_really_pass(self):
        log = (
            "Test Case '-[AtlasTests.SomeTests testRequired]' passed (0.1 seconds).\n"
            "Test Case '-[AtlasUITests.SomeUITests testFlow]' passed (0.2 seconds).\n"
            "** TEST SUCCEEDED **"
        )
        self.assertEqual(verify(log, {"SomeTests/testRequired", "SomeUITests/testFlow"})["status"], "passed")
        self.assertEqual(verify(log, {"SomeTests/testRequired", "SomeUITests/testMissing"})["status"], "failed")

    def test_current_source_cases_are_included(self):
        with tempfile.TemporaryDirectory() as directory:
            Path(directory, "Cases.swift").write_text("final class NewCases: XCTestCase {\n @MainActor func testExtra() {}\n}\n")
            self.assertEqual(declared_tests([directory]), {"NewCases/testExtra"})

    def test_screenshot_name_without_actual_image_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            Path(directory, "manifest.json").write_text('{"name":"atlas-required"}')
            self.assertEqual(check_screenshots(directory, ["atlas-required"])["status"], "failed")


class IPAManifestTests(unittest.TestCase):
    def fixture(self, directory, sha, **overrides):
        path = Path(directory) / "Atlas.ipa"
        info = {
            "CFBundleIdentifier": "com.qihaiz.atlas", "CFBundleExecutable": "Atlas",
            "CFBundleShortVersionString": "0.14.0", "CFBundleVersion": "1",
            "MinimumOSVersion": "26.0", "AtlasCommit": sha,
        }
        info.update(overrides)
        # Synthetic header tests the validator; this is not a runnable iOS app.
        binary = b"\xcf\xfa\xed\xfe" + struct.pack("<I", 0x0100000C) + bytes(24)
        with zipfile.ZipFile(path, "w") as zipped:
            zipped.writestr("Payload/Atlas.app/Info.plist", plistlib.dumps(info))
            zipped.writestr("Payload/Atlas.app/Atlas", binary)
        return path

    def test_manifest_binds_exact_commit_and_architecture(self):
        with tempfile.TemporaryDirectory() as directory:
            sha = "1" * 40
            report = inspect(self.fixture(directory, sha), sha)
            self.assertEqual(report["git_sha"], sha)
            self.assertEqual(report["architectures"], ["arm64"])
            self.assertEqual(len(report["ipa_sha256"]), 64)

    def test_wrong_revision_or_bundle_cannot_be_published_as_this_build(self):
        with tempfile.TemporaryDirectory() as directory:
            path = self.fixture(directory, "1" * 40)
            with self.assertRaises(ValueError):
                inspect(path, "2" * 40)
            path = self.fixture(directory, "1" * 40, CFBundleIdentifier="com.changed.atlas")
            with self.assertRaises(ValueError):
                inspect(path, "1" * 40)

    def test_non_macho_or_non_arm64_is_rejected(self):
        with self.assertRaises(ValueError):
            macho_architectures(b"not an iOS executable")
        self.assertNotIn("arm64", macho_architectures(b"\xcf\xfa\xed\xfe" + struct.pack("<I", 0x01000007)))


if __name__ == "__main__":
    unittest.main()
