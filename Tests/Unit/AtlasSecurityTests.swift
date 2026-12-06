import XCTest
import CryptoKit
import Security
import UIKit
@testable import Atlas

private actor BackupWriteProbe {
    private(set) var writes: [Data] = []
    var fails = false
    func setFailure(_ value: Bool) { fails = value }
    func write(_ data: Data) throws -> String {
        if fails { throw CocoaError(.fileWriteNoPermission) }
        writes.append(data)
        return "test-backup.json"
    }
    func count() -> Int { writes.count }
}

private actor SealLatch {
    private var continuation: CheckedContinuation<Void, Never>?
    func pause(started: XCTestExpectation) async {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            started.fulfill()
        }
    }
    func release() { continuation?.resume(); continuation = nil }
}

final class AtlasSecurityTests: XCTestCase {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("atlas-security-" + UUID().uuidString, isDirectory: true)
    }

    @MainActor func testSensitiveOperationsDeniedOrCancelled() async {
        let actions = ["完整备份", "CSV", "自动备份配置", "关闭自动备份", "覆盖恢复", "本机恢复", "查看密码"]
        for result in [DeviceAuthenticationResult.cancelled, .failed("验证失败")] {
            var requests = 0
            let gate = SensitiveActionAuthorizer(authenticate: { _ in requests += 1; return result })
            var effects = 0
            for action in actions {
                if let permit = await gate.authorize(action), gate.isValid(permit) { effects += 1 }
            }
            XCTAssertEqual(requests, actions.count)
            XCTAssertEqual(effects, 0)
            XCTAssertNotNil(gate.failureMessage)
        }
    }

    @MainActor func testSensitivePermitInvalidatedInFlightAndAfterAuthorization() async {
        let started = expectation(description: "authentication started")
        var continuation: CheckedContinuation<DeviceAuthenticationResult, Never>?
        let gate = SensitiveActionAuthorizer(authenticate: { _ in
            await withCheckedContinuation { continuation = $0; started.fulfill() }
        })
        let task = Task { await gate.authorize("导出") }
        await fulfillment(of: [started], timeout: 3)
        gate.invalidate()
        continuation?.resume(returning: .authorized)
        let stale = await task.value
        XCTAssertNil(stale)

        let ready = SensitiveActionAuthorizer(authenticate: { _ in .authorized })
        let permit = await ready.authorize("备份")
        XCTAssertNotNil(permit)
        if let permit {
            XCTAssertTrue(ready.isValid(permit))
            ready.invalidate()
            XCTAssertFalse(ready.isValid(permit))
        }
        let next = await ready.authorize("再次备份")
        XCTAssertNotNil(next)
    }

    @MainActor func testBackgroundStateRefusesAuthorization() async {
        var called = false
        let gate = SensitiveActionAuthorizer(authenticate: { _ in called = true; return .authorized }, foreground: { false })
        let permit = await gate.authorize("导出")
        XCTAssertNil(permit)
        XCTAssertFalse(called)
    }

    @MainActor func testPrivateClipboardIsLocalAndExpiringWithoutLaterClear() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var written: [[String: Any]] = []
        var options: [UIPasteboard.OptionsKey: Any] = [:]
        var calls = 0
        SecureClipboard.copyForTesting("private@example.com", now: now) { written = $0; options = $1; calls += 1 }
        XCTAssertEqual(written.first?["public.utf8-plain-text"] as? String, "private@example.com")
        XCTAssertEqual(options[.localOnly] as? Bool, true)
        XCTAssertEqual(options[.expirationDate] as? Date, now.addingTimeInterval(60))
        SecureClipboard.copyForTesting("newer-copy", expiresAfter: 10_000, now: now) { written = $0; options = $1; calls += 1 }
        XCTAssertEqual(written.first?["public.utf8-plain-text"] as? String, "newer-copy")
        XCTAssertEqual(options[.expirationDate] as? Date, now.addingTimeInterval(60))
        XCTAssertEqual(calls, 2, "Each copy must perform one system write, without an app-owned delayed clear.")
    }

    func testMissingUnavailableAndMalformedKeysNeverReplaceExistingVault() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        try original.write(Data("existing-private-ledger".utf8))
        let before = try Data(contentsOf: original.vaultURL)
        let responses: [(OSStatus, Data?)] = [(errSecItemNotFound, nil), (errSecInteractionNotAllowed, nil), (errSecSuccess, Data(count: 31))]
        for response in responses {
            var createdKeys = 0
            let unavailable = VaultStorage(directory: directory, keychainRead: { response }, keychainAdd: { _ in createdKeys += 1; return errSecSuccess })
            XCTAssertThrowsError(try unavailable.write(Data("must-not-overwrite".utf8)))
            XCTAssertThrowsError(try unavailable.read())
            XCTAssertEqual(createdKeys, 0)
            XCTAssertEqual(try Data(contentsOf: original.vaultURL), before)
        }
    }

    func testStorageBoundsRejectBeforeChangingCurrentVault() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let original = Data("bounded-private-ledger".utf8)
        try storage.write(original)
        let before = try Data(contentsOf: storage.vaultURL)
        XCTAssertThrowsError(try storage.write(Data(count: ArchivePolicy.maxBytes + 1)))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        XCTAssertEqual(try storage.read()?.data, original)
        let handle = try FileHandle(forWritingTo: storage.vaultURL)
        try handle.truncate(atOffset: UInt64(ArchivePolicy.maxBytes + 29))
        try handle.close()
        XCTAssertThrowsError(try storage.read())
    }

    func testRecoveryFailurePreservesLiveAndExistingRecovery() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        var rejectLive = false
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256), beforeWrite: { url in
            if rejectLive && url.lastPathComponent == "atlas.vault" { throw CocoaError(.fileWriteOutOfSpace) }
        })
        let live = Data("current-ledger".utf8), older = Data("previous-recovery-ledger".utf8)
        try storage.write(live)
        try storage.writeRecovery(older)
        let liveBytes = try Data(contentsOf: storage.vaultURL)
        let recoveryBytes = try Data(contentsOf: storage.recoveryURL)
        rejectLive = true
        XCTAssertThrowsError(try storage.replaceWithRecovery(Data("new-ledger".utf8), previousData: live))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), liveBytes)
        XCTAssertEqual(try Data(contentsOf: storage.recoveryURL), recoveryBytes)
        XCTAssertEqual(try storage.readRecovery(), older)
    }

    func testCommittedRecoveryJournalSurvivesPublicationFailureAndRelaunch() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        var rejectRecoveryPublication = false
        let storage = VaultStorage(directory: directory, debugKey: key, beforeWrite: { url in
            if rejectRecoveryPublication && url.lastPathComponent == "atlas-recovery.vault" { throw CocoaError(.fileWriteNoPermission) }
        })
        let before = Data("pre-import-ledger".utf8), imported = Data("imported-ledger".utf8)
        try storage.write(before)
        try storage.writeRecovery(Data("older-recovery".utf8))
        rejectRecoveryPublication = true
        try storage.replaceWithRecovery(imported, previousData: before)
        XCTAssertEqual(try storage.read()?.data, imported)
        XCTAssertTrue(storage.hasRecovery)
        XCTAssertEqual(try storage.readRecovery(), before)
        let restarted = VaultStorage(directory: directory, debugKey: key)
        XCTAssertEqual(try restarted.readRecovery(), before)
        try restarted.write(Data("next-normal-edit".utf8))
        XCTAssertEqual(try restarted.readRecovery(), before)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.appendingPathComponent("atlas-recovery-journal.json").path))
    }

    func testUpgradeCheckpointPreservesExactOldFormatAndIsImmutable() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        let storage = VaultStorage(directory: directory, debugKey: key)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let legacy = Data("{\"version\":1,\"legacyField\":\"must-survive\"}".utf8)
        try legacy.write(to: storage.legacyURL)
        try storage.preserveUpgradeOriginal()
        let checkpoint = try Data(contentsOf: storage.upgradeOriginalURL)
        XCTAssertEqual(try AES.GCM.open(AES.GCM.SealedBox(combined: checkpoint), using: key), legacy)
        try storage.write(Data("new-v3-ledger".utf8))
        try storage.preserveUpgradeOriginal()
        XCTAssertEqual(try Data(contentsOf: storage.upgradeOriginalURL), checkpoint)
    }

    func testPortablePasswordBoundariesAndCrossDeviceRecovery() throws {
        XCTAssertNotNil(PortableBackup.passwordIssue("short"))
        XCTAssertNil(PortableBackup.passwordIssue(String(repeating: "a", count: 1024)))
        XCTAssertNotNil(PortableBackup.passwordIssue(String(repeating: "a", count: 1025)))
        XCTAssertNil(PortableBackup.passwordIssue(String(repeating: "🔐", count: 256)))
        XCTAssertNotNil(PortableBackup.passwordIssue(String(repeating: "🔐", count: 257)))
        XCTAssertThrowsError(try PortableBackup.seal(Data(), password: String(repeating: "🔐", count: 257)))
        let a = temporaryDirectory(), b = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: a); try? FileManager.default.removeItem(at: b) }
        let first = VaultStorage(directory: a, debugKey: SymmetricKey(size: .bits256))
        let second = VaultStorage(directory: b, debugKey: SymmetricKey(size: .bits256))
        let content = Data("private-content-moving-to-a-different-signing-key".utf8)
        try first.write(content)
        let encrypted = try PortableBackup.seal(try XCTUnwrap(first.read()?.data), password: "correct-portable-password")
        try second.write(PortableBackup.open(encrypted, password: "correct-portable-password"))
        XCTAssertEqual(try second.read()?.data, content)
        let secondBytes = try Data(contentsOf: second.vaultURL)
        XCTAssertThrowsError(try PortableBackup.open(encrypted, password: "incorrect-password"))
        XCTAssertEqual(try Data(contentsOf: second.vaultURL), secondBytes)
    }

    func testBackupReaderRejectsOversizedFiles() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("large.json")
        try Data().write(to: file)
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: UInt64(PortableBackup.maxBytes + 1)); try handle.close()
        XCTAssertThrowsError(try BackupFileReader.read(file))
    }

    @MainActor func testAutomaticBackupCoalescesAndRecognizesRestartedSnapshot() async throws {
        let suite = "atlas.tests.cloud." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let probe = BackupWriteProbe()
        let time = Date(timeIntervalSince1970: 1_800_000_000)
        func backup() -> CloudBackup {
            CloudBackup(defaults: defaults, loadPassword: { "valid-backup-password" }, storePassword: { _ in }, deletePassword: {},
                        writer: { data, _ in try await probe.write(data) }, seal: { data, _ in data }, now: { time })
        }
        let cloud = backup()
        try cloud.configure(folder: directory, password: "valid-backup-password")
        let empty = try JSONEncoder().encode(Store.Archive())
        cloud.schedule(empty, immediate: true)
        await cloud.waitForScheduledWorkForTesting()
        let firstCount = await probe.count()
        XCTAssertEqual(firstCount, 1)
        XCTAssertEqual(cloud.lastSuccess, time)
        XCTAssertTrue(cloud.status.contains("已写入"))
        cloud.schedule(Data("edit-one".utf8))
        XCTAssertEqual(cloud.nextAttempt, time.addingTimeInterval(300))
        cloud.schedule(Data("edit-two".utf8))
        XCTAssertEqual(cloud.nextAttempt, time.addingTimeInterval(300))
        cloud.schedule(empty)
        XCTAssertNil(cloud.nextAttempt, "Undo back to the successful snapshot must cancel stale pending data.")
        let restarted = backup()
        restarted.refresh(empty)
        XCTAssertNil(restarted.nextAttempt)
        restarted.refresh(Data("new-content-after-restart".utf8))
        XCTAssertNotNil(restarted.nextAttempt, "A recent success must not hide a changed ledger on restart.")
        restarted.cancelPending()
        cloud.cancelPending()
    }

    @MainActor func testAutomaticBackupFailureDoesNotClaimSuccess() async throws {
        let suite = "atlas.tests.cloud." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let probe = BackupWriteProbe()
        let cloud = CloudBackup(defaults: defaults, loadPassword: { "valid-backup-password" }, storePassword: { _ in }, deletePassword: {},
                                writer: { data, _ in try await probe.write(data) }, seal: { data, _ in data })
        try cloud.configure(folder: directory, password: "valid-backup-password")
        cloud.schedule(Data("successful".utf8), immediate: true)
        await cloud.waitForScheduledWorkForTesting()
        let success = cloud.lastSuccess
        await probe.setFailure(true)
        cloud.schedule(Data("must-fail".utf8), immediate: true)
        await cloud.waitForScheduledWorkForTesting()
        XCTAssertEqual(cloud.lastSuccess, success)
        XCTAssertTrue(cloud.status.contains("备份失败"))
        XCTAssertFalse(cloud.busy)
    }

    @MainActor func testDisableInvalidatesInFlightBackupBeforeWrite() async throws {
        let suite = "atlas.tests.cloud." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let probe = BackupWriteProbe(), latch = SealLatch()
        let started = expectation(description: "encryption started")
        let cloud = CloudBackup(defaults: defaults, loadPassword: { "valid-backup-password" }, storePassword: { _ in }, deletePassword: {},
                                writer: { data, _ in try await probe.write(data) },
                                seal: { data, _ in await latch.pause(started: started); return data })
        try cloud.configure(folder: directory, password: "valid-backup-password")
        cloud.schedule(Data("private".utf8), immediate: true)
        await fulfillment(of: [started], timeout: 3)
        try cloud.disable()
        await latch.release()
        await cloud.waitForScheduledWorkForTesting()
        let count = await probe.count()
        XCTAssertEqual(count, 0)
        XCTAssertFalse(cloud.enabled)
        XCTAssertNil(cloud.lastSuccess)
        XCTAssertEqual(cloud.status, "尚未开启")
    }

    @MainActor func testInvalidAutomaticBackupPasswordNeverUpdatesConfiguration() throws {
        let suite = "atlas.tests.cloud." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var stored = false
        let cloud = CloudBackup(defaults: defaults, loadPassword: { "valid-backup-password" }, storePassword: { _ in stored = true }, deletePassword: {},
                                writer: { _, _ in "unused" }, seal: { data, _ in data })
        XCTAssertThrowsError(try cloud.configure(folder: temporaryDirectory(), password: String(repeating: "🔐", count: 257)))
        XCTAssertFalse(stored)
        XCTAssertFalse(cloud.enabled)
    }
    @MainActor func testStoreRecoverySurvivesRelaunchAndCanRestoreBothDirections() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        func reopen() -> Store {
            Store(storage: VaultStorage(directory: directory, debugKey: key), automaticBackups: false)
        }
        let a = recoveryFixture("A", assetCount: 1)
        let b = recoveryFixture("B", assetCount: 2)
        let first = reopen()
        XCTAssertTrue(first.upsert(a.platforms[0]))
        XCTAssertTrue(first.add(a.identities[0]))
        XCTAssertTrue(first.upsert(a.accounts[0]))
        XCTAssertTrue(first.upsert(a.assets[0]))
        assertRecoveryContents(first, equalTo: a)
        XCTAssertTrue(first.importData(try JSONEncoder().encode(b)))
        assertRecoveryContents(first, equalTo: b)

        let restarted = reopen()
        XCTAssertTrue(restarted.hasRecovery)
        XCTAssertEqual(try restarted.recoverySummary(), "1 个联系方式、1 个账户、1 个资产")
        XCTAssertTrue(restarted.restorePreviousVersion())
        assertRecoveryContents(restarted, equalTo: a)

        let restoredFromDisk = reopen()
        assertRecoveryContents(restoredFromDisk, equalTo: a)
        XCTAssertTrue(restoredFromDisk.hasRecovery)
        XCTAssertEqual(try restoredFromDisk.recoverySummary(), "1 个联系方式、1 个账户、2 个资产")
        XCTAssertTrue(restoredFromDisk.restorePreviousVersion())
        assertRecoveryContents(restoredFromDisk, equalTo: b)
        assertRecoveryContents(reopen(), equalTo: b)
    }

    @MainActor func testStoreRecoveryWriteFailureKeepsMemoryDiskAndRecoveryUnchanged() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        var rejectLive = false
        let storage = VaultStorage(directory: directory, debugKey: key, beforeWrite: { url in
            if rejectLive && url.lastPathComponent == "atlas.vault" { throw CocoaError(.fileWriteOutOfSpace) }
        })
        let a = recoveryFixture("A", assetCount: 1)
        let b = recoveryFixture("B", assetCount: 2)
        try storage.write(JSONEncoder().encode(a))
        let store = Store(storage: storage, automaticBackups: false)
        XCTAssertTrue(store.importData(try JSONEncoder().encode(b)))
        let liveBytes = try Data(contentsOf: storage.vaultURL)
        let recoveryBytes = try Data(contentsOf: storage.recoveryURL)
        let recoveryContents = try XCTUnwrap(storage.readRecovery())
        let recoverySummary = try store.recoverySummary()

        rejectLive = true
        XCTAssertFalse(store.restorePreviousVersion())
        XCTAssertNotNil(store.storageError)
        assertRecoveryContents(store, equalTo: b)
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), liveBytes)
        XCTAssertEqual(try Data(contentsOf: storage.recoveryURL), recoveryBytes)
        XCTAssertEqual(try storage.readRecovery(), recoveryContents)
        XCTAssertTrue(store.hasRecovery)
        XCTAssertEqual(try store.recoverySummary(), recoverySummary)
        let restarted = Store(storage: VaultStorage(directory: directory, debugKey: key), automaticBackups: false)
        assertRecoveryContents(restarted, equalTo: b)
        XCTAssertTrue(restarted.hasRecovery)
        XCTAssertEqual(try restarted.recoverySummary(), recoverySummary)
    }

    @MainActor private func recoveryFixture(_ name: String, assetCount: Int) -> Store.Archive {
        var archive = Store.Archive()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        var identity = Identity(kind: .email, value: name.lowercased() + "@example.com", label: name, skin: .deepSea)
        identity.createdAt = date
        var platform = Platform(name: "Recovery " + name)
        platform.createdAt = date
        var account = Account(platformID: platform.id)
        account.username = "user-" + name
        account.secret = "synthetic-secret-" + name
        account.identityIDs = [identity.id]
        account.createdAt = date
        archive.identities = [identity]
        archive.platforms = [platform]
        archive.accounts = [account]
        archive.assets = (0..<assetCount).map { index in
            var asset = Entity(kind: .server)
            asset.name = name + "-server-" + String(index)
            asset.platformID = platform.id
            asset.accountID = account.id
            asset.createdAt = date
            asset.expiryEnabled = false
            return asset
        }
        return archive
    }

    @MainActor private func assertRecoveryContents(_ store: Store, equalTo archive: Store.Archive,
                                                   file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(store.storageBlocked, file: file, line: line)
        XCTAssertEqual(store.identities, archive.identities, file: file, line: line)
        XCTAssertEqual(store.platforms, archive.platforms, file: file, line: line)
        XCTAssertEqual(store.accounts, archive.accounts, file: file, line: line)
        XCTAssertEqual(store.assets, archive.assets, file: file, line: line)
        XCTAssertEqual(store.lastBackup, archive.lastBackup, file: file, line: line)
    }

}
