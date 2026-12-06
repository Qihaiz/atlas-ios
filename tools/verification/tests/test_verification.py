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
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_signing import allowed_value, safe_extract_ipa, validate_metadata
from ipa_manifest import inspect, macho_architectures
from verify_screenshots import check as check_screenshots, validate_png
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

    def test_additional_keychain_group_requires_ownership_review(self):
        self.signed["keychain-access-groups"].append("PREFIX0001.vendor-shared")
        result = self.validate()
        self.assertEqual(result["status"], "needs_review")
        self.assertEqual(result["issues"], [])
        self.assertIn("keychain_group_ownership_requires_review", result["review"])
        self.assertEqual(result["runtime_capabilities"], "unverified")
        self.assertNotIn("PREFIX0001.vendor-shared", json.dumps(result))
        # No explicit group does not invent a vendor group or reject the app default.
        self.signed.pop("keychain-access-groups")
        self.assertEqual(self.validate()["status"], "metadata_checks_passed")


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


class PNGIntegrityTests(unittest.TestCase):
    @staticmethod
    def chunk(kind, payload):
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)

    def png(self, *, width=2, height=2, color=6, depth=8, interlace=0, raw=None, palette=None, compressed=None, fragmented=False):
        # Synthetic pixels exercise the file validator, not an app screenshot.
        raw = raw if raw is not None else (b"\x00" + b"\xff\x00\x00\xff" * width) * height
        compressed = compressed if compressed is not None else zlib.compress(raw)
        data = b"\x89PNG\r\n\x1a\n" + self.chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, depth, color, 0, 0, interlace))
        if palette is not None:
            data += self.chunk(b"PLTE", palette)
        if fragmented:
            data += self.chunk(b"IDAT", compressed[:2]) + self.chunk(b"IDAT", compressed[2:-2]) + self.chunk(b"IDAT", compressed[-2:])
        else:
            data += self.chunk(b"IDAT", compressed)
        return data + self.chunk(b"IEND", b"")

    def validate(self, data):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory, "fixture.png")
            path.write_bytes(data)
            return validate_png(path)

    def test_complete_png_and_fragmented_idat_are_accepted(self):
        result = self.validate(self.png(fragmented=True))
        self.assertEqual((result["width"], result["height"]), (2, 2))
        self.assertEqual(len(result["sha256"]), 64)
        # For a 1x1 Adam7 image only the first pass contributes a scanline.
        interlaced = self.validate(self.png(width=1, height=1, interlace=1, raw=b"\x00\xff\x00\x00\xff"))
        self.assertEqual((interlaced["width"], interlaced["height"]), (1, 1))

    def test_signature_truncation_missing_end_and_crc_corruption_are_rejected(self):
        valid = self.png()
        corrupt_crc = bytearray(valid)
        corrupt_crc[-1] ^= 1
        for data in [b"\x89PNG\r\n\x1a\n", valid[:-1], valid[:-12], bytes(corrupt_crc), valid + b"trailing"]:
            with self.subTest(length=len(data)):
                with self.assertRaises(ValueError):
                    self.validate(data)

    def test_compressed_stream_scanline_length_and_filter_are_validated(self):
        for data in [
            self.png(compressed=b"not a zlib stream"),
            self.png(compressed=zlib.compress(b"\x00" * 18)[:-1]),
            self.png(raw=b"\x00"),
            self.png(width=1, height=1, raw=b"\x00" * 40),
            self.png(raw=b"\x05" + b"\x00" * 17),
        ]:
            with self.subTest(length=len(data)):
                with self.assertRaises(ValueError):
                    self.validate(data)

    def test_palette_indices_and_critical_chunks_are_checked(self):
        valid_palette = self.png(width=1, height=1, color=3, raw=b"\x00\x00", palette=b"\x00\x00\x00")
        self.assertEqual(self.validate(valid_palette)["width"], 1)
        invalid = self.png(width=1, height=1, color=3, raw=b"\x00\x01", palette=b"\x00\x00\x00")
        with self.assertRaises(ValueError):
            self.validate(invalid)
        with self.assertRaises(ValueError):
            self.validate(self.png(width=1, height=1, color=3, raw=b"\x00\x00"))
        valid = self.png()
        with self.assertRaises(ValueError):
            self.validate(valid[:-12] + self.chunk(b"ABCD", b"") + valid[-12:])

    def test_png_dimension_limits_reject_before_large_inflation(self):
        for width, height in [(0, 1), (1, 0), (16_000_001, 1)]:
            with self.subTest(width=width, height=height):
                with self.assertRaises(ValueError):
                    self.validate(self.png(width=width, height=height, raw=b"\x00\x00\x00\x00\x00"))

    def test_unrelated_signature_file_cannot_satisfy_named_screenshot(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            # The reported false positive: arbitrary marker text plus an unrelated 8-byte file.
            (root / "manifest.json").write_text('{"name":"atlas-required","fileName":"missing.png"}')
            (root / "unrelated.png").write_bytes(b"\x89PNG\r\n\x1a\n")
            self.assertEqual(check_screenshots(root, ["atlas-required"])["status"], "failed")


class ScreenshotBindingTests(unittest.TestCase):
    def png(self, root, name):
        Path(root, name).write_bytes(PNGIntegrityTests().png())

    def manifest(self, root, captures):
        # Shape and suffix copied from the actual Xcode 26.6 run2 export; data is synthetic.
        attachments = [
            {
                "configurationName": "Test Scheme Action",
                "deviceId": "synthetic-device",
                "deviceName": "Atlas-standard",
                "exportedFileName": filename,
                "isAssociatedWithFailure": False,
                "suggestedHumanReadableName": name + "_0_00000000-0000-4000-8000-000000000001.png",
                "timestamp": 1.0,
            }
            for name, filename in captures
        ]
        Path(root, "manifest.json").write_text(json.dumps([{
            "testIdentifier": "AtlasInteractionTests/testSyntheticCapture()",
            "testIdentifierURL": "test://com.apple.xcode/Atlas/AtlasUITests/AtlasInteractionTests/testSyntheticCapture",
            "attachments": attachments,
        }]))

    def test_observed_manifest_structure_binds_name_to_complete_png(self):
        with tempfile.TemporaryDirectory() as root:
            self.png(root, "actual.png")
            self.manifest(root, [("atlas-required", "actual.png")])
            result = check_screenshots(root, ["atlas-required"])
            self.assertEqual(result["status"], "passed")
            capture = result["captures"]["atlas-required"][0]
            self.assertEqual(capture["file"], "actual.png")
            self.assertEqual(capture["test_identifier"], "AtlasInteractionTests/testSyntheticCapture()")
            self.assertEqual((capture["width"], capture["height"]), (2, 2))
            self.assertEqual(len(capture["sha256"]), 64)

    def test_unrelated_valid_png_does_not_replace_missing_or_invalid_named_file(self):
        with tempfile.TemporaryDirectory() as root:
            self.png(root, "unrelated.png")
            self.manifest(root, [("atlas-required", "missing.png")])
            result = check_screenshots(root, ["atlas-required"])
            self.assertEqual(result["status"], "failed")
            self.assertEqual(result["captures"]["atlas-required"], [])
            Path(root, "missing.png").write_bytes(b"\x89PNG\r\n\x1a\n")
            self.assertEqual(check_screenshots(root, ["atlas-required"])["status"], "failed")
            self.png(root, "missing.png")
            self.manifest(root, [("atlas-required-unrelated", "missing.png")])
            self.assertEqual(check_screenshots(root, ["atlas-required"])["status"], "failed")

    def test_manifest_paths_and_symlinks_cannot_supply_external_images(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            root = base / "export"
            root.mkdir()
            self.png(base, "outside.png")
            for name in ["../outside.png", str(base / "outside.png"), "..\\outside.png"]:
                with self.subTest(name=name):
                    self.manifest(root, [("atlas-required", name)])
                    self.assertEqual(check_screenshots(root, ["atlas-required"])["status"], "failed")
            (root / "linked.png").symlink_to(base / "outside.png")
            self.manifest(root, [("atlas-required", "linked.png")])
            self.assertEqual(check_screenshots(root, ["atlas-required"])["status"], "failed")

    def test_one_file_cannot_fill_two_names_and_duplicate_captures_are_ambiguous(self):
        with tempfile.TemporaryDirectory() as root:
            self.png(root, "one.png")
            self.png(root, "two.png")
            self.manifest(root, [("atlas-a", "one.png"), ("atlas-b", "one.png")])
            self.assertEqual(check_screenshots(root, ["atlas-a", "atlas-b"])["status"], "failed")
            self.manifest(root, [("atlas-a", "one.png"), ("atlas-a", "two.png")])
            self.assertEqual(check_screenshots(root, ["atlas-a"])["status"], "failed")

    def test_incidental_marker_text_and_unknown_manifest_shapes_fail_closed(self):
        with tempfile.TemporaryDirectory() as root:
            self.png(root, "actual.png")
            Path(root, "other.json").write_text('{"marker":"atlas-required"}')
            for content in [
                '{"marker":"atlas-required"}', 'not-json',
                '[{"testIdentifier":"SomeTest/testRun()","attachments":{}}]',
                '[{"testIdentifier":"SomeTest/testRun()","attachments":[{}]}]',
            ]:
                with self.subTest(content=content):
                    Path(root, "manifest.json").write_text(content)
                    self.assertEqual(check_screenshots(root, ["atlas-required"])["status"], "failed")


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
