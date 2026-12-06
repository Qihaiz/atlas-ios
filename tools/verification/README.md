# Atlas verification tools

These scripts inspect synthetic test evidence or a local app package. They never
upload a vault, profile, certificate or private key.

## CI gates

- `required_tests.json` fixes the baseline and progressive-entry cases. Additional
  XCTest methods in `Tests/Unit` and `Tests/UI` must also execute.
- `verify_test_results.py` reads the complete xcodebuild log and rejects missing,
  failed, skipped or retried required tests, including a zero-test green result.
- `verify_screenshots.py` requires named screenshot attachments and actual PNGs
  exported from the xcresult. This proves capture, not visual correctness;
  a reviewer must inspect the screenshots.
- `select_simulators.py` creates isolated supported iPhone simulators. Compact
  preference starts with iPhone SE (3rd generation), then mini models. The selected
  device/runtime is recorded; missing coverage fails the build.
- `ipa_manifest.py` checks Bundle ID, deployment target, exact commit stamp and
  arm64 executable, then records IPA SHA256 and the test/screenshot gates.

The workflow pins observed Xcode 26.6 and XcodeGen 2.49.0. If the runner stops
providing them, the build fails for explicit toolchain review rather than
silently substituting a new SDK or skipping tests.

Run cross-platform tool regression tests:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools/verification/tests -v
```

## Inspect the user's signed app on macOS

After signing, run this read-only command locally:

```sh
python3 tools/verification/check_signing.py /absolute/path/Atlas-signed.ipa
```

Optional `--device-udid` checks a Development/Ad Hoc profile's device list.
Keep that value local. The report does not print it.

The script inspects the actual signature, embedded profile and signing certificate.
It rejects changed Bundle IDs, mismatched prefixes/teams, expired profiles or
certificates and unpermitted entitlements. App ID prefix may differ from Team ID
when the profile correctly authorizes it. Container entitlements still require
ownership review. Unexpected extension bundles require separate review.

For explicit Keychain access groups, this check accepts only an allowed App ID
prefix followed by `.com.qihaiz.atlas` without an ownership review. Additional
groups require `needs_review` even when the profile permits them; a signing
vendor's shared group is not evidence of a private Atlas data boundary. A missing
explicit group is treated as the app default for this check. Prefix and Team ID
may still differ when the profile authorizes that combination. This review flag
does not claim that data was stored in the extra group or disclosed to anyone.

Exit codes:

- `0`: inspected metadata checks passed; runtime capabilities remain unverified.
- `1`: mismatch or unreadable/invalid material.
- `2`: unsigned/missing material, missing macOS tools, or manual review needed.

An unsigned IPA without a profile returns **unverified**, never compatible.
No private key or p12 password is needed. Extracted material is removed from its
temporary directory on exit. Do not commit signing material or real assets.

Actual installation, Keychain continuity, Face ID/device-password fallback,
iCloud file-provider access, notification delivery and App Intent execution remain
device checks in ACCEPTANCE.md. Local recovery depends on the original Keychain;
password-encrypted portable backup is the migration path.

## Primary platform references

- [Apple TN3125: Provisioning Profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles)
- [Apple TN2415: Entitlements Troubleshooting](https://developer.apple.com/library/archive/technotes/tn2415/)
- [Apple Xcode 16.3 release notes: xcresulttool result and attachment commands](https://developer.apple.com/documentation/xcode-release-notes/xcode-16_3-release-notes)
