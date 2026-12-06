# Atlas build and verification audit — baseline 41676d4

Read-only audit by apple_capabilities agent. No application or workflow code modified.

## Observed baseline evidence

- `project.yml:39-70` defines 10 XCTest unit methods (Tests/Unit/AtlasRegressionTests.swift) and one UI test target/method.
- `baseline-build.log:123-124`: Xcode 26.6, build 17F113. Lines 148-151: iOS / simulator SDK 26.5.
- `baseline-build.log:302`: simulator iPhone 17 Pro.
- `baseline-build.log:515-529`: actual `testCoreTabsAndAddCancel` passed, 1 UI test, 0 failures, followed by TEST SUCCEEDED.
- No unit-test case names/count appear in preserved log. The combined test command is configured to run both targets, but `tail -n 100` truncates evidence. Do not describe 10 unit cases as independently observed until full test result evidence is obtained.
- `baseline-build.log:546`: stamped 0.13.0 build 35, commit 41676d4.
- `baseline-build.log:586-589`: uploaded unsigned IPA artifact 16002870855 for workflow run 47684448654. This is baseline evidence only.
- No successful test log, xcresult, simulator screenshot, signing profile or signed app has been supplied in evidence. No local Swift / Xcode is installed.

## Findings

| ID | Classification / severity | Source | Evidence and impact | Proposed repair | Acceptance |
|---|---|---|---|---|---|
| BUILD-001 | Confirmed / high delivery gate | .github/workflows/build.yml:3-6,65-77 | Push trigger lists only main and test/atlas-quality. Tests also require exactly that branch. A new iteration branch neither auto-builds nor runs tests when manually dispatched. | Add authorized iteration branch trigger and remove narrow test conditional. | A push to new branch executes device build, unit tests and UI tests; result head SHA equals current delivery SHA. |
| BUILD-002 | Confirmed / medium evidence loss | .github/workflows/build.yml:61,77,126-135 | Console gets only last 60 build / 100 test lines. Successful runs never upload full logs/xcresult. Baseline unit case execution cannot be independently reconstructed. | Always preserve full logs, xcresult, machine-readable case results, runtime/toolchain metadata and screenshots. | Successful artifact contains unit/UI named case outcomes and screenshots; zero-test/skip is rejected. |
| BUILD-003 | Unverified risk / medium reproducibility | .github/workflows/build.yml:17-18,24-39,69-70 | Mutable macos-latest, brew-installed XcodeGen and first lexicographically sorted runtime/device give drifting environments; no fixed baseline selection or compact-device lane. | Select an observed installed Xcode; fail if required SDK unavailable; record XcodeGen/SDK/runtime. Select one normal and one compact available iPhone deterministically; never silently skip missing lane. | Build manifest identifies all versions/destinations; both promised device-size lanes have executed results. |
| BUILD-004 | Confirmed / medium assurance gap | .github/workflows/build.yml:88-102; project.yml:14-17,29 | Unsigned package is generated, but no machine-verifiable manifest binds IPA hash, binary architecture, Bundle ID, min OS and exact SHA; no post-signing checker exists. | Validate payload/Info.plist/Mach-O, produce SHA256 manifest and read-only signed-app/profile checker. | IPA validation fails malformed/wrong Bundle ID; checker reports unsupported or mismatched entitlements without exposing private data. Actual cert/profile absent remains unverified. |
| TEST-001 | Confirmed / high acceptance coverage gap | Tests/UI/AtlasInteractionTests.swift:4-44 | Only UI case creates two emails and searches them. Despite method name, it never cancels. Last tab checks only test existence of tab buttons, not destination content. Accounts/assets/edit/delete/undo/onboarding/core progressive scenarios absent. | Replace smoke-only coverage with named end-to-end scenarios using stable accessibility IDs and content/state assertions. | Each required progressive-entry scenario has direct UI evidence plus persisted result assertions. |
| TEST-002 | Confirmed / high persistence coverage gap | Atlas/Features/RootView.swift:10-15; Tests/UI/AtlasInteractionTests.swift:6; Atlas/Supports/Notifications.swift:8-10 | Every debug test launch uses new random directory/key and disables backup/notifications; UI tests bypass onboarding/app lock. Cannot validate restart retention or those integrations with existing harness. | Isolated DEBUG-only per-test session with stable directory/key across relaunch; reset only on explicit first launch. Keep production services untouched. Have dedicated tests for onboarding and protected state, and service unit tests for disabled integrations. | Save, terminate, relaunch same session preserves records; next distinct session is empty. Release binary has no test mode. |
| TEST-003 | Confirmed / high migration assurance gap | Tests/Unit/AtlasRegressionTests.swift:78-89; Atlas/Models/Store.swift:39-40,77-84,105-108 | Test named LegacyMigration encodes current Archive (always writes version 2), then changes storage filename. Proves plaintext-to-encrypted migration, not v1 model migration or historical web format. | Keep this valid test and add immutable synthetic fixtures matching actual historical native/web schemas, with provenance and all relationship kinds. | v1/v2/historical supported fixture results preserve IDs, secrets, dates, relationships; unsupported format rejects before mutation. |
| TEST-004 | Confirmed / high safety coverage gap | Tests/Unit/AtlasRegressionTests.swift:47-60,91-100,126-137 | Wrong password test exercises codec only; save failure only upsert. No integration evidence that failed encrypted restore, missing Keychain key, recovery write failure, failed undo, or corrupt automatic backup leaves existing disk+memory intact. | Add fault-injectable filesystem/Keychain/backup seams and transactional integration tests. | For each fault, byte-for-byte original vault + in-memory state intact, no success state; valid restore and undo survive reopening. |
| TEST-005 | Confirmed / medium integration coverage gap | Tests/Unit/AtlasRegressionTests.swift:102-112,139-148; Tests/UI entire file | Only four cost examples; no date/timezone/boundary/cancelled reminder, unknown money/currency/cycle, duplicate account ambiguity, large-data search, Dynamic Type or screenshot assertions. | Add deterministic pure planning/amount tests plus targeted UI large-text/large-data checks. | Fixed business rules are exercised with edge cases; screenshots reviewed; storage and security integrations remain honestly separated. |

## Required regression design

### Unit / integration gates

1. Empty ledger; name-only account/asset; optional-field roundtrip; exact distinct IDs through sequential saves and reopen.
2. Normalized duplicate email/phone detection; platform suggestion must not silently merge different accounts; same platform multiple usernames preserved.
3. Valid/invalid relationships; parent delete and undo; reopening after delete and after undo.
4. Real legacy-schema fixtures; encrypted v2 roundtrip; unsupported future version; duplicate IDs; malformed relationship payload; no destructive fallback.
5. Wrong password / ciphertext tamper / malformed envelope / oversized input: preserve original store and do not mark restore successful.
6. Persistence, recovery-write and undo-write fault injection: restore both memory and disk; preserve undo eligibility when correct.
7. Missing/corrupt/unavailable Keychain key differentiated; no new key while existing vault needs old key.
8. Fee tests for blank/invalid amount, zero, unknown cycle, one-time, active/closed, each currency; date rules fixed with injected calendar/time.
9. Reminder plan tests for today, three-day boundary, past expiry, cancelled/deleted items, timezone change and bounded pending count; real permission/delivery remains device verification.
10. Automatic backup stale-task cancellation, disable/configuration changes, empty-ledger checkpoint, failure status and retention behavior; use local fake directory, never third-party service.

### UI gates

- First installation can enter empty app without adding anything.
- Main tabs expose one consistent add flow; only platform name saves an account; only asset name saves an asset.
- Save two records consecutively; search both; restart same session; both survive.
- Add later email/phone and associate with earlier account, inspect detail and relationship view.
- Edit, cancel, discard confirmation, delete, undo, switch tabs and reopen; displayed state matches persisted state.
- Rapid add after 50–100 synthetic records; search by record name and platform; graph/filter selections remain correct.
- Keyboard-visible save/cancel on smallest available supported phone; largest accessibility text; long title/note; capture screenshots at fixed checkpoints.
- App lock/biometric denial, Files/iCloud picker, clipboard expiry, third-party signature and real notifications remain explicit device checklist unless actual test environment can meaningfully simulate them.

## CI implementation plan

- Trigger authorized test branch. Prefer `contents: read` for build/test; no releases from iteration branch.
- Explicit `set -euo pipefail`; retain full stdout via tee. Never convert xcodebuild error to success.
- Device Release unsigned build; simulator tests with named .xcresult output; determine actual executed case list and failure/skip counts.
- Require nonzero unit and UI tests and required case names. Do not rely only on TEST SUCCEEDED.
- XCTest screenshots attach with lifetime `.keepAlways`. Always archive xcresult + exported attachments + full test/build logs + metadata JSON. Confirm installed xcresulttool commands before extraction.
- Validate IPA bundle and binary; generate manifest with exact Git SHA, timestamp, SDK, Xcode, XcodeGen, Bundle ID, deployment target, SHA256 and test-result artifact references.
- Upload IPA only after mandatory tests pass; artifact name includes SHA. Keep failure evidence even if no IPA.
- Do not reuse baseline test results to approve modified source. Final delivery commit needs its own complete successful run.

## Read-only post-signing verification script plan

Input signed `.app` or IPA and optional profile; no private key required. Safely unpack to temporary directory. Use `codesign --verify`, `codesign -d --entitlements :-`, certificate extraction, `security cms -D`, and plist parsing on macOS. Check actual CFBundleIdentifier remains com.qihaiz.atlas; profile app identifier wildcard semantics; Team/AppIdentifierPrefix consistency; signed entitlement subset; expiry; signing certificate membership in DeveloperCertificates; extension identities if present. Report no profile as unsigned/unverified, not compatible. Never upload or commit full profile, device UDIDs, private keys, certificates or extracted sensitive identity values; output sanitized pass/fail and hashes. True Keychain, iCloud, notification and App Intent capability remains installation/runtime evidence.
