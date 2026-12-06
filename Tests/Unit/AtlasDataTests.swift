import XCTest
import CryptoKit
@testable import Atlas

/// Regression fixtures are synthetic. No personal records or signing material are used.
final class AtlasDataTests: XCTestCase {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("atlas-data-" + UUID().uuidString, isDirectory: true)
    }

    private func object<T: Encodable>(_ value: T) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }

    private func json(_ value: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
    }

    private func addingUnknown(to value: Any, path: [String]) throws -> Any {
        if path.isEmpty {
            var dictionary = try XCTUnwrap(value as? [String: Any])
            dictionary["futureRecoveryInformation"] = "must not silently disappear"
            return dictionary
        }
        if var dictionary = value as? [String: Any] {
            let key = try XCTUnwrap(path.first)
            dictionary[key] = try addingUnknown(to: XCTUnwrap(dictionary[key]), path: Array(path.dropFirst()))
            return dictionary
        }
        var array = try XCTUnwrap(value as? [Any])
        let index = try XCTUnwrap(Int(try XCTUnwrap(path.first)))
        XCTAssertTrue(array.indices.contains(index))
        guard array.indices.contains(index) else { throw CocoaError(.coderInvalidValue) }
        array[index] = try addingUnknown(to: array[index], path: Array(path.dropFirst()))
        return array
    }

    @MainActor private func seededStore(_ storage: VaultStorage) throws -> Store {
        let store = Store(storage: storage, automaticBackups: false)
        var retained = Entity(kind: .note)
        retained.name = "Retain this original record"
        XCTAssertTrue(store.saveAsset(retained))
        return store
    }

    @MainActor func testAtomicAccountFailureRollsBackPlatformIdentityAndAccountAcrossRestart() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        var failLiveWrite = false
        let storage = VaultStorage(directory: directory, debugKey: key, beforeWrite: { url in
            if failLiveWrite && url.lastPathComponent == "atlas.vault" { throw CocoaError(.fileWriteOutOfSpace) }
        })
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let contact = Identity(kind: .email, value: "inline@example.com", label: "Inline", skin: .deepSea)
        let account = Account(platformID: UUID(), username: "first", identityIDs: [contact.id])
        failLiveWrite = true
        XCTAssertFalse(store.saveAccount(account, platformName: "New Platform", newIdentities: [contact]))
        XCTAssertTrue(store.platforms.isEmpty)
        XCTAssertTrue(store.identities.isEmpty)
        XCTAssertTrue(store.accounts.isEmpty)
        XCTAssertEqual(store.assets.count, 1)
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        let reopened = Store(storage: VaultStorage(directory: directory, debugKey: key), automaticBackups: false)
        XCTAssertFalse(reopened.storageBlocked)
        XCTAssertTrue(reopened.accounts.isEmpty)
        XCTAssertTrue(reopened.identities.isEmpty)
        XCTAssertTrue(reopened.platforms.isEmpty)
        failLiveWrite = false
        XCTAssertTrue(store.saveAccount(account, platformName: "New Platform", newIdentities: [contact]))
        XCTAssertEqual(store.accounts.count, 1)
        XCTAssertEqual(store.platforms.count, 1)
        XCTAssertEqual(store.identities.map(\.id), [contact.id])
        let saved = try XCTUnwrap(store.account(account.id))
        XCTAssertEqual(saved.identityIDs, [contact.id])
        XCTAssertEqual(store.platform(saved.platformID)?.name, "New Platform")
        let committed = Store(storage: VaultStorage(directory: directory, debugKey: key), automaticBackups: false)
        XCTAssertEqual(committed.accounts, store.accounts)
        XCTAssertEqual(committed.identities, store.identities)
    }

    @MainActor func testNameOnlySequentialAccountsKeepDistinctIDsAndOneExplicitPlatform() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = Store(storage: storage, automaticBackups: false)
        let first = Account(platformID: UUID())
        let second = Account(platformID: UUID())
        XCTAssertTrue(store.saveAccount(first, platformName: "Only a platform name"))
        XCTAssertTrue(store.saveAccount(second, platformName: "Only a platform name"))
        XCTAssertEqual(store.platforms.count, 1)
        XCTAssertEqual(Set(store.accounts.map(\.id)), Set([first.id, second.id]))
        XCTAssertTrue(store.accounts.allSatisfy { $0.username.isEmpty && $0.identityIDs.isEmpty })
        XCTAssertTrue(store.duplicateAccounts(platformID: store.platforms[0].id, username: "").isEmpty)
        let reopened = Store(storage: storage, automaticBackups: false)
        XCTAssertEqual(Set(reopened.accounts.map(\.id)), Set([first.id, second.id]))
    }

    @MainActor func testAtomicAssetFailureLeavesNoNewRelationshipRecords() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        var fail = false
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256), beforeWrite: { url in
            if fail && url.lastPathComponent == "atlas.vault" { throw CocoaError(.fileWriteNoPermission) }
        })
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let platform = Platform(name: "Inline cloud")
        let account = Account(platformID: platform.id)
        var asset = Entity(kind: .server)
        asset.name = "Only a machine name"; asset.platformID = platform.id; asset.accountID = account.id
        fail = true
        XCTAssertFalse(store.saveAsset(asset, newPlatform: platform, newAccount: account))
        XCTAssertTrue(store.platforms.isEmpty)
        XCTAssertTrue(store.accounts.isEmpty)
        XCTAssertNil(store.asset(asset.id))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        fail = false
        XCTAssertTrue(store.saveAsset(asset, newPlatform: platform, newAccount: account))
        let reopened = Store(storage: storage, automaticBackups: false)
        XCTAssertEqual(reopened.asset(asset.id)?.accountID, account.id)
        XCTAssertEqual(reopened.account(account.id)?.platformID, platform.id)
    }

    @MainActor func testNoteIsExcludedFromCostsAndExpiryAndClassificationRetainsIdentity() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = Store(storage: storage, automaticBackups: false)
        var note = Entity(kind: .note)
        note.name = "Remember this subscription"; note.note = "Details collected later"
        note.createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        note.amount = "24"; note.currency = "USD"; note.cycle = "每月"
        note.expiry = Date().addingTimeInterval(-86_400); note.expiryEnabled = true
        XCTAssertTrue(store.saveAsset(note))
        XCTAssertTrue(store.monthlyCosts.isEmpty)
        XCTAssertTrue(store.dueThisWeek.isEmpty)
        XCTAssertEqual(store.warningCount, 0)
        XCTAssertEqual(note.expiryState.title, "")
        note.kind = .subscription
        XCTAssertTrue(store.saveAsset(note))
        XCTAssertEqual(store.assets.count, 1)
        XCTAssertEqual(store.assets[0].id, note.id)
        XCTAssertEqual(store.assets[0].createdAt, Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertEqual(store.assets[0].note, "Details collected later")
        XCTAssertEqual(store.monthlyCosts["USD"], Decimal(24))
        XCTAssertEqual(store.dueThisWeek.map(\.id), [note.id])
        let reopened = Store(storage: storage, automaticBackups: false)
        XCTAssertEqual(reopened.assets, [note])
    }

    @MainActor func testRealNativeV1LinkedFixturePreservesIDsDatesNotesAndDivergentMetadata() throws {
        let date = Date(timeIntervalSince1970: 1_600_000_000)
        let first = LinkedApp(name: "Workspace Alpha", domain: "shared.example", hex: 0x123456, category: "Category Alpha", handle: "same-handle", note: "First original note", createdAt: date)
        let second = LinkedApp(name: "Workspace Beta", domain: "shared.example", hex: 0x654321, category: "Category Beta", handle: "same-handle", note: "Second original note", createdAt: date.addingTimeInterval(60))
        let contact = Identity(kind: .email, value: "migration@example.com", label: "Original contact", skin: .aurora, note: "Contact note", linked: [first, second])
        let data = try json(["version": 1, "identities": [object(contact)]])
        let once = try Store.decodeArchive(data)
        let twice = try Store.decodeArchive(data)
        XCTAssertEqual(once.identities.map(\.id), [contact.id])
        XCTAssertEqual(once.identities[0].note, "Contact note")
        XCTAssertTrue(once.identities[0].linked.isEmpty)
        XCTAssertEqual(Set(once.accounts.map(\.id)), Set([first.id, second.id]))
        XCTAssertEqual(Set(once.accounts.map(\.id)), Set(twice.accounts.map(\.id)))
        XCTAssertEqual(once.platforms.map(\.id), twice.platforms.map(\.id))
        for app in [first, second] {
            let account = try XCTUnwrap(once.accounts.first { $0.id == app.id })
            XCTAssertEqual(account.username, app.handle)
            XCTAssertEqual(account.createdAt, app.createdAt)
            XCTAssertTrue(account.note.contains(app.note))
            XCTAssertEqual(account.identityIDs, [contact.id])
        }
        let preserved = (once.platforms.map { $0.name + " " + $0.category + " #" + String(format: "%06x", $0.hex) } + once.accounts.map(\.note)).joined(separator: "\n").lowercased()
        for value in ["workspace alpha", "workspace beta", "category alpha", "category beta", "#123456", "#654321"] {
            XCTAssertTrue(preserved.contains(value), "Source metadata must remain inspectable: \(value)")
        }
    }

    @MainActor func testConflictingNativeV1AccountIDRejectsWithoutChangingCurrentVault() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let original = LinkedApp(name: "One", hex: 0x123456, handle: "one", note: "Keep", createdAt: Date(timeIntervalSince1970: 1_600_000_000))
        var conflicting = original; conflicting.handle = "a different account"
        let contact = Identity(kind: .email, value: "duplicate@example.com", label: "", skin: .deepSea, linked: [original, conflicting])
        XCTAssertFalse(store.importData(try json(["version": 1, "identities": [object(contact)]])))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        XCTAssertEqual(store.assets.count, 1)
    }

    @MainActor func testEncryptedV2UpgradePersistsV3ImmediatelyWithoutAnyEdit() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let key = SymmetricKey(size: .bits256)
        let storage = VaultStorage(directory: directory, debugKey: key)
        let platform = Platform(name: "Version two platform")
        let secret = "atlas-secret-only-42d159c2-b273-485c-ae1c-9870d1c72e6a"
        let account = Account(platformID: platform.id, username: "retained", secret: secret)
        var archive = Store.Archive(); archive.platforms = [platform]; archive.accounts = [account]
        var root = try object(archive); root["version"] = 2
        let original = try json(root)
        try storage.write(original)
        let encryptedOriginal = try Data(contentsOf: storage.vaultURL)
        let store = Store(storage: storage, automaticBackups: false)
        XCTAssertFalse(store.storageBlocked)
        XCTAssertEqual(store.accounts, [account])
        let physicalData = try XCTUnwrap(storage.read()?.data)
        let physicalRoot = try XCTUnwrap(JSONSerialization.jsonObject(with: physicalData) as? [String: Any])
        XCTAssertEqual(physicalRoot["version"] as? Int, 3)
        XCTAssertEqual(try Data(contentsOf: storage.upgradeOriginalURL), encryptedOriginal)
        let committed = try Data(contentsOf: storage.vaultURL)
        let reopened = Store(storage: VaultStorage(directory: directory, debugKey: key), automaticBackups: false)
        XCTAssertFalse(reopened.storageBlocked)
        XCTAssertEqual(reopened.accounts, [account])
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), committed)
        for ledger in [store, reopened] {
            let results = ledger.search(secret)
            XCTAssertTrue(results.identities.isEmpty)
            XCTAssertTrue(results.platforms.isEmpty)
            XCTAssertTrue(results.accounts.isEmpty)
            XCTAssertTrue(results.assets.isEmpty)
            let csv = try XCTUnwrap(ledger.csvData())
            let text = try XCTUnwrap(String(data: csv, encoding: .utf8))
            XCTAssertTrue(text.contains(account.username), "CSV must still include the account record.")
            XCTAssertFalse(text.contains(secret), "Saved passwords must never be included in CSV.")
        }
        let backup = try XCTUnwrap(reopened.exportData())
        let password = "synthetic-portable-backup-password"
        let sealed = try PortableBackup.seal(backup, password: password)
        XCTAssertTrue(PortableBackup.isEncrypted(sealed))
        XCTAssertNil(sealed.range(of: Data(secret.utf8)))
        let restored = try Store.decodeArchive(PortableBackup.open(sealed, password: password))
        XCTAssertEqual(restored.platforms, [platform])
        XCTAssertEqual(restored.accounts, [account], "The encrypted backup must retain the complete credential.")
        XCTAssertEqual(restored.accounts.first?.secret, secret)
    }

    @MainActor func testWebShortIDsAndDivergentPlatformMetadataMigrateStablyWithoutAccountMerge() throws {
        let root = webFixture()
        let data = try json(root)
        let first = try Store.decodeArchive(data), second = try Store.decodeArchive(data)
        XCTAssertEqual(first.accounts.count, 2)
        XCTAssertEqual(Set(first.accounts.map(\.id)).count, 2)
        XCTAssertEqual(first.accounts.map(\.id), second.accounts.map(\.id))
        XCTAssertEqual(first.platforms.map(\.id), second.platforms.map(\.id))
        XCTAssertEqual(first.identities.map(\.id), second.identities.map(\.id))
        let contact = try XCTUnwrap(first.identities.first)
        XCTAssertEqual(contact.value, "legacy@example.com")
        XCTAssertTrue(contact.note.contains("Contact original note"))
        XCTAssertTrue(contact.note.lowercased().contains("#112233"))
        let dates = Set(first.accounts.map(\.createdAt))
        XCTAssertEqual(dates, Set([Date(timeIntervalSince1970: 1_600_000_000), Date(timeIntervalSince1970: 1_700_000_000)]))
        XCTAssertTrue(first.accounts.allSatisfy { $0.identityIDs == [contact.id] })
        let preserved = (first.platforms.map { $0.name + " " + $0.category } + first.accounts.map(\.note)).joined(separator: "\n")
        for value in ["Legacy Alpha", "Legacy Beta", "Category A", "Category B", "Account A note", "Account B note"] {
            XCTAssertTrue(preserved.contains(value), "Legacy source field lost: \(value)")
        }
    }

    @MainActor func testUnknownLegacyFieldsRejectAndLeaveOriginalCiphertextUnchanged() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let original = webFixture()
        for path in [[], ["identities", "0"], ["accounts", "0"]] {
            let changed = try XCTUnwrap(addingUnknown(to: original, path: path) as? [String: Any])
            XCTAssertFalse(store.importData(try json(changed)))
            XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        }
    }

    @MainActor func testMalformedLegacyTimeAndOrderCannotDriveDeletion() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        for field in ["updatedAt", "order"] {
            var root = webFixture()
            var identities = try XCTUnwrap(root["identities"] as? [[String: Any]])
            identities[0][field] = "malformed-time"
            root["identities"] = identities
            root["deleted"] = ["id-short": 1_800_000_000_000.0]
            XCTAssertFalse(store.importData(try json(root)))
            XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        }
    }

    @MainActor func testOversizedMutationRollsBackAndNormalLedgerReopens() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let original = try Store.decodeArchive(XCTUnwrap(storage.read()?.data))
        var huge = Entity(kind: .note); huge.name = "Too large"; huge.note = String(repeating: "x", count: ArchivePolicy.maxBytes + 1)
        XCTAssertFalse(store.saveAsset(huge))
        XCTAssertNil(store.asset(huge.id))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        let exported = try Store.decodeArchive(XCTUnwrap(store.exportData(), "A rejected oversized edit must not prevent exporting the original ledger."))
        XCTAssertEqual(exported.identities, original.identities)
        XCTAssertEqual(exported.platforms, original.platforms)
        XCTAssertEqual(exported.accounts, original.accounts)
        XCTAssertEqual(exported.assets, original.assets)
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        let reopened = Store(storage: storage, automaticBackups: false)
        XCTAssertFalse(reopened.storageBlocked)
        XCTAssertEqual(reopened.assets, store.assets)
    }

    @MainActor func testDuplicateNodeIDsNeverCommitAFileThatCannotReopen() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let repeated = ProxyNode()
        var asset = Entity(kind: .server); asset.name = "Invalid nodes"; asset.nodes = [repeated, repeated]
        XCTAssertFalse(store.saveAsset(asset))
        XCTAssertFalse(store.upsert(asset))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        var archive = Store.Archive(); archive.assets = [asset]
        XCTAssertFalse(store.importData(try JSONEncoder().encode(archive)))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        XCTAssertFalse(Store(storage: storage, automaticBackups: false).storageBlocked)
    }

    @MainActor func testExtremeDatesRejectAtWriteAndImportAndYieldNoExpiryState() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let extreme = Date(timeIntervalSince1970: 1e300)
        var asset = Entity(kind: .server); asset.name = "Invalid date"; asset.expiry = extreme
        XCTAssertFalse(store.saveAsset(asset))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        XCTAssertEqual(ExpiryState(date: extreme).title, "")
        var archive = Store.Archive(); archive.assets = [asset]
        XCTAssertFalse(store.importData(try JSONEncoder().encode(archive)))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
        var platform = Platform(name: "Bad creation date"); platform.createdAt = extreme
        XCTAssertFalse(store.upsert(platform))
        XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
    }

    @MainActor func testUnknownNativeFieldsAtEveryNestedSchemaBoundaryRejectWithoutOverwrite() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let before = try Data(contentsOf: storage.vaultURL)
        let platform = Platform(name: "Native")
        let linked = LinkedApp(name: "Old linked", hex: 0x123456)
        let contact = Identity(kind: .email, value: "schema@example.com", label: "Schema", skin: .deepSea, linked: [linked])
        let account = Account(platformID: platform.id, identityIDs: [contact.id])
        var asset = Entity(kind: .server); asset.name = "Server"; asset.nodes = [ProxyNode()]
        var archive = Store.Archive(); archive.identities = [contact]; archive.platforms = [platform]; archive.accounts = [account]; archive.assets = [asset]
        let original = try object(archive)
        let paths = [[], ["identities", "0"], ["identities", "0", "skin"], ["identities", "0", "skin", "stops", "0"], ["identities", "0", "linked", "0"], ["platforms", "0"], ["accounts", "0"], ["assets", "0"], ["assets", "0", "nodes", "0"]]
        for path in paths {
            let changed = try XCTUnwrap(addingUnknown(to: original, path: path) as? [String: Any])
            XCTAssertFalse(store.importData(try json(changed)), "Unknown field accepted at \(path)")
            XCTAssertEqual(try Data(contentsOf: storage.vaultURL), before)
            XCTAssertEqual(store.assets.count, 1)
        }
    }

    @MainActor func testDanglingRelationshipsRepairWithoutDroppingActualRecords() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let missingPlatform = UUID()
        let account = Account(platformID: missingPlatform, identityIDs: [UUID()])
        var asset = Entity(kind: .server); asset.name = "Keep this server"
        asset.accountID = account.id; asset.cardAssetID = UUID()
        var archive = Store.Archive(); archive.accounts = [account]; archive.assets = [asset]
        XCTAssertTrue(store.importData(try JSONEncoder().encode(archive)))
        XCTAssertEqual(store.accounts.map(\.id), [account.id])
        XCTAssertEqual(store.assets.map(\.id), [asset.id])
        XCTAssertEqual(store.platforms.map(\.id), [missingPlatform])
        XCTAssertTrue(store.accounts[0].identityIDs.isEmpty)
        XCTAssertEqual(store.assets[0].accountID, account.id)
        XCTAssertEqual(store.assets[0].platformID, missingPlatform)
        XCTAssertNil(store.assets[0].cardAssetID)
        XCTAssertNotNil(store.migrationNotice)
        let reopened = Store(storage: storage, automaticBackups: false)
        XCTAssertFalse(reopened.storageBlocked)
        XCTAssertEqual(reopened.accounts, store.accounts)
        XCTAssertEqual(reopened.assets, store.assets)
    }

    @MainActor func testSearchCachesStayWithinTwo512EntryLimitsAndClearOnDeleteAndImport() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = try seededStore(storage)
        let retained = try XCTUnwrap(store.assets.first)
        XCTAssertEqual(ArchivePolicy.searchCacheLimit, 512)
        XCTAssertEqual(Store.searchCacheEntryCount, 0)
        for index in 0..<512 {
            _ = Store.latinForm("Latin cache entry \(index)")
            _ = Store.initials("首字缓存条目 \(index)")
        }
        XCTAssertEqual(Store.searchCacheEntryCount, 512 * 2)
        for index in 512..<1300 {
            _ = Store.latinForm("Latin cache entry \(index)")
            _ = Store.initials("首字缓存条目 \(index)")
            XCTAssertLessThanOrEqual(Store.searchCacheEntryCount, 512 * 2)
        }
        XCTAssertGreaterThan(Store.searchCacheEntryCount, 0)
        XCTAssertTrue(store.delete(retained))
        XCTAssertEqual(Store.searchCacheEntryCount, 0, "Deleting a record must discard cached searchable text.")
        XCTAssertTrue(store.search(retained.name).isEmpty)

        let longNote = String(repeating: "中", count: 20_000)
        XCTAssertEqual(Store.latinForm(longNote), Store.latinForm(String(longNote.prefix(256))))
        XCTAssertEqual(Store.initials(longNote), Store.initials(String(longNote.prefix(256))))
        _ = Store.latinForm("Text from before import")
        _ = Store.initials("导入前的文字")
        XCTAssertGreaterThan(Store.searchCacheEntryCount, 0)
        var imported = Entity(kind: .note)
        imported.name = "Imported cache sentinel"
        var archive = Store.Archive(); archive.assets = [imported]
        XCTAssertTrue(store.importData(try JSONEncoder().encode(archive)))
        XCTAssertEqual(Store.searchCacheEntryCount, 0, "Import must discard searchable text from the previous ledger.")
        XCTAssertEqual(store.search(imported.name).assets.map(\.id), [imported.id])
        XCTAssertTrue(store.search(retained.name).isEmpty)
    }

    @MainActor func testMonthlyCostsExcludeIncompleteAndInactiveRecordsAndConvertWithinEachCurrency() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256))
        let store = Store(storage: storage, automaticBackups: false)
        func fee(_ kind: EntityKind, _ name: String, _ amount: String, _ currency: String,
                 cycle: String = "每月", status: EntityStatus = .active) -> Entity {
            var value = Entity(kind: kind)
            value.name = name; value.amount = amount; value.currency = currency
            value.cycle = cycle; value.status = status
            return value
        }
        let records = [
            fee(.server, "Monthly server", "10", "USD"),
            fee(.card, "Monthly card fee", "3.5", "USD"),
            fee(.domain, "Annual domain fee", "120", "USD"),
            fee(.subscription, "Monthly subscription", "6", "USD"),
            fee(.subscription, "Quarterly subscription", "30", "EUR", cycle: "每季"),
            fee(.subscription, "Yearly subscription", "120", "EUR", cycle: "每年"),
            fee(.domain, "Annual local domain", "1200", "CNY"),
            fee(.subscription, "Amount not known", "", "JPY"),
            fee(.server, "Free server", "0", "JPY"),
            fee(.subscription, "Cycle not known", "999", "CHF", cycle: "尚未确认"),
            fee(.subscription, "One-time purchase", "999", "GBP", cycle: "一次性"),
            fee(.card, "Closed card", "999", "AUD", status: .closed),
            fee(.note, "Unclassified information", "999", "CAD"),
            fee(.domain, "Idle domain", "1200", "HKD", status: .idle),
            fee(.subscription, "Frozen subscription", "999", "SGD", status: .frozen)
        ]
        for record in records { XCTAssertTrue(store.saveAsset(record), record.name) }
        let expected: [String: Decimal] = ["USD": Decimal(59) / 2, "EUR": Decimal(20), "CNY": Decimal(100)]
        XCTAssertEqual(store.monthlyCosts, expected)
        XCTAssertEqual(store.monthlyCost, 0, "Different currencies must not be added into an unlabeled scalar.")
        for excludedCurrency in ["JPY", "CHF", "GBP", "AUD", "CAD", "HKD", "SGD"] {
            XCTAssertNil(store.monthlyCosts[excludedCurrency], "Excluded records must not create a currency total.")
        }
        let reopened = Store(storage: storage, automaticBackups: false)
        XCTAssertFalse(reopened.storageBlocked)
        XCTAssertEqual(reopened.monthlyCosts, expected)
        XCTAssertEqual(reopened.assets.count, records.count)
    }

    private func webFixture() -> [String: Any] {
        [
            "app": "atlas", "version": 1, "exportedAt": "2026-12-07T00:00:00Z",
            "identities": [["id": "id-short", "type": "email", "value": "legacy@example.com", "label": "Legacy", "color": "#112233", "notes": "Contact original note", "order": 0.0, "updatedAt": 1_800_000_000_000.0]],
            "accounts": [
                ["id": "account-a", "name": "Legacy Alpha", "domain": "shared.example", "category": "Category A", "identityIds": ["id-short"], "handle": "same-user", "notes": "Account A note", "createdAt": 1_600_000_000_000.0, "updatedAt": 1_800_000_000_000.0],
                ["id": "account-b", "name": "Legacy Beta", "domain": "shared.example", "category": "Category B", "identityIds": ["id-short"], "handle": "same-user", "notes": "Account B note", "createdAt": 1_700_000_000_000.0, "updatedAt": 1_800_000_000_000.0]
            ]
        ]
    }
}
