# Persistence and security independent audit

Baseline: `41676d4e4697b58180106887d1355cdc79e8a53c`. Read-only inspection. No business source changes, no Swift execution, no simulator or device claims. Source locations below refer to this baseline.

## Confirmed findings

| ID | Severity | Source | Evidence and impact | Fix and acceptance |
|---|---|---|---|---|
| SEC-001 | P1 | Supports/Backup.swift:61–68,282–312; Detail/AccountSheets.swift:212–213,545–569 | Saved passwords require device authentication for view/edit/copy, but whole-vault encrypted export and automatic-backup setup accept a new caller-chosen password without authentication. An actor holding the unlocked app can export all secrets and decrypt with their chosen password. Default app lock is off. | Fresh device-owner authentication before full export or destination/password changes; cover denial, cancellation, background transition and success with injectable auth tests plus device checks. Apply same policy to CSV, disable backup and replacing local ledger. |
| SEC-002 | P2 | Wallet/IdentitySheet.swift:46 | Copying email/phone uses permanent cross-device eligible `UIPasteboard.general.string`, despite masked display and password copy's localOnly/60s policy. | Shared expiring local-only clipboard helper, used for all private record copies. Verify clipboard options in unit tests and actual expiry on device. |
| DATA-001 | P1 | Models/Samples.swift:140–160 | v1 migration copies only platform, handle and identity binding to Account, then clears `identity.linked`. `LinkedApp.note` and `createdAt` are silently lost, and original account UUID is discarded. Existing migration test writes a version2 Archive, so cannot detect this. | Preserve notes, dates and stable IDs when unambiguous; no speculative merging of distinct accounts; fixture containing actual v1 linked records. Import and relaunch must preserve fields. |
| DATA-002 | P2 | Models/Store.swift:671; Supports/VaultStorage.swift:41,89; Supports/Backup.swift:207–235; RootView.swift:60–67 | Import writes an encrypted local recovery copy, but no code reads `recoveryURL`, and importer accepts only JSON. Five-second undo is obscured by the settings sheet and disappears after relaunch. User cannot reach the promised durable recovery. | Add validated decrypt/read recovery API and authenticated Settings recovery action with summary/confirmation. Failed restore leaves live and recovery bytes usable. Relaunch then recover previous ledger. |
| DATA-003 | P1 | Models/Store.swift:105–106,210–217; Supports/PortableBackup.swift:37 | Save permits archives >25MB, but reload and portable export reject them. Large pasted text or accumulated records can be reported as saved then render the ledger blocked on next launch and unexportable. | Shared archive byte limit enforced before disk commit, preserving original and reporting failure. Boundary tests, oversized mutation rollback, unchanged vault on rejection. |
| DATA-004 | P2 | Models/Store.swift:459–475 | ensurePlatform discards upsert's Bool and returns an object even on disk failure. Callers can believe platform creation succeeded and reference an unpersisted UUID. Current usage is absent, but proposed quick-add must not depend on this contract. | Remove unused unsafe helper or return throwing/Result semantics; create platform+account in one Store transaction. Inject failing storage and assert no partial platform/account. |
| NOTIF-001 | P2 | Supports/Notifications.swift:20,31–46; RootView.swift:83–98 | Every foreground refresh removes pending requests and schedules any reminder whose intended date already passed for now+60s. After a delivered reminder, opening app repeats it until expiry. Add errors are silently swallowed. | Deterministic event identity/ledger keyed by record and expiry, no rearm after delivered/scheduled event, explicit permission/status/error feedback. Controlled-clock pure scheduling tests plus OS notification checks. |
| BACKUP-001 | P2 | Supports/CloudBackup.swift:52–57; PortableBackup.swift:19–20; Backup.swift:391–393 | Configure validates only >=10 characters but encryption also rejects UTF8 passwords >1024 bytes. Configuration reports enabled and saves an impossible password, then all automatic backups fail. | Shared password policy on configuration and UI, accepting same boundaries as KDF. Emoji and long-password tests. |
| BACKUP-002 | P2 | Supports/CloudBackup.swift:89,92–103,143–150 | One immutable whole-vault file can be emitted for each pause between mutations, with no retention policy or user-visible count. Long-term use creates growing provider storage and PBKDF work; no implementation provides retention. | Coalesce routine backup to a documented interval, retain immutable safety, expose version-management expectations. Any automatic pruning must be narrowly scoped and planned. This is a confirmed unbounded policy, practical impact requires usage/performance verification. |

## Additional risks / product decisions

- AccountEditor.save (487–498) silently deletes stored secret on changing login method or credential location. Treat deletion as a separate explicit choice, or confirm destructive removal. Preserve imported legacy credentials until user chooses deletion. Severity P2 product/data risk.
- Store.decodeArchive repairs missing platform/account/card links silently. Preserve records and report the repairs; no test currently asserts repaired relationships or no-unintentional merge.
- Store.refreshAutomaticBackup skips empty ledgers; deleting last record leaves last-success backup referring to a nonempty ledger. Specify that cloud snapshots are versioned backups and do not propagate deletion, and whether an intentional empty snapshot should be saved.
- UI date display is computed from Date() without a midnight clock publisher. Returning foreground redraw behavior and midnight rollover need integration checks.
- Search transliteration caches are unbounded and retain old private strings after deletion. Limit/clear caches and measure large-record searches; do not describe this as an external leak.
- Import Data(contentsOf:) happens on the main thread after metadata size check. Slow Files providers or large files can stall UI. Move coordinated read off actor, surface loading/cancellation, verify measured response.
- Automatic backup provider write success is correctly distinguished from confirmed remote upload in source status text. Preserve this wording.

## Existing controls worth retaining

- Store.mutate snapshots and synchronously persists; on write failure it rolls back memory. Existing storage-failure test exercises this behavior.
- AES-GCM authenticated local storage with per-install 256-bit Keychain key; no raw secret persistence in UserDefaults.
- `WhenUnlockedThisDeviceOnly` vault key explicitly prevents silent cross-device key migration; portable password-encrypted backup is the recovery route.
- Password backups use PBKDF2-HMAC-SHA256, random16-byte salt,600000 rounds and AES-GCM, bounded envelope input and strict format/version/round validation.
- Corrupt local archive enters storageBlocked state and mutations are refused; blocked restoration preserves originals before replacement.
- Missing references and duplicate UUIDs are checked during decode. Account identity duplicates are removed. Account/platform deletion clears corresponding edges or rejects destructive parent deletion.
- Secret row requires fresh device-owner auth, auto-hides after20s, copies local-only for60s, and clears visible secret on background/disappear.
- Cloud backup uses user-selected document-provider directory, Keychain-stored backup password, NSFileCoordinator, immutable random-suffix filenames, and generation checks. No vendor-owned App Group/container or explicit server upload was found.
- Notifications have private generic content, respecting no private asset name on lock screen.

## Coverage and unverified boundaries

Read full control implementations: Store, Samples migration, Entity, Identity, Platform, FormEngine, AutoDetect, VaultStorage, PortableBackup, CloudBackup, Biometrics, AppLock, Notifications, Backup settings, Appearance, RootView, AccountEditor/SecretRow, existing unit tests. Catalog/model styling logic was inspected; large preset tables are data rather than executable trust boundaries. This audit has not executed application code.

Still require exact-commit macOS tests/build, persistence fault injection, actual v1/web fixtures, UI interactions, signed-device Keychain + LAContext + Files provider + notification delivery tests. No certificate/profile was provided to this worker; entitlement compatibility is not established.

## Proposed implementation ownership after plan gate

This worker: Supports/Backup.swift, VaultStorage.swift, PortableBackup.swift, CloudBackup.swift, Biometrics.swift, AppLock.swift, a small sensitive-action authorization helper, SecureClipboard helper, Tests/Unit/AtlasSecurityTests.swift. Root: Store/migrations/notification model and recovery transaction. Product worker: AccountEditor/SecretRow/IdentitySheet call sites. No edits until root confirms complete plan and cross-review gate.
