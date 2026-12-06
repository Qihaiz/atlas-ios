import XCTest
import CryptoKit
@testable import Atlas

final class AtlasRegressionTests: XCTestCase {
    private func temp() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    }
    @MainActor private func fixture() -> (Store, VaultStorage) {
        let storage = VaultStorage(directory: temp(), debugKey: SymmetricKey(size: .bits256))
        return (Store(storage: storage, automaticBackups: false), storage)
    }
    @MainActor func testFreshLedgerAndDistinctIdentities() throws {
        let (s, v) = fixture()
        defer { try? FileManager.default.removeItem(at: v.directory) }
        XCTAssertTrue(s.isEmpty)
        let a = Identity(kind: .email, value: "first@example.com", label: "first", skin: .deepSea)
        let b = Identity(kind: .email, value: "second@example.com", label: "second", skin: .deepSea)
        XCTAssertTrue(s.add(a)); XCTAssertTrue(s.add(b)); XCTAssertFalse(s.add(a))
        XCTAssertEqual(s.identities.count, 2)
        let reopened = Store(storage: v, automaticBackups: false)
        XCTAssertEqual(Set(reopened.identities.map(\.id)), Set([a.id,b.id]))
        let ciphertext = try Data(contentsOf: v.vaultURL)
        XCTAssertNil(ciphertext.range(of: Data("first@example.com".utf8)))
    }
    @MainActor func testRelationshipCleanupAndUndo() throws {
        let (s, v) = fixture()
        defer { try? FileManager.default.removeItem(at: v.directory) }
        let p = Platform(name: "A"), q = Platform(name: "B")
        XCTAssertTrue(s.upsert(p)); XCTAssertTrue(s.upsert(q))
        let i = Identity(kind: .email, value: "test@example.com", label: "test", skin: .deepSea)
        XCTAssertTrue(s.add(i))
        var a = Account(platformID: p.id, username: "test")
        a.identityIDs = [i.id, i.id, UUID()]
        XCTAssertTrue(s.upsert(a)); XCTAssertEqual(s.account(a.id)?.identityIDs, [i.id])
        var card = Entity(kind: .card); card.name = "card"
        XCTAssertTrue(s.upsert(card))
        var sub = Entity(kind: .subscription); sub.name = "sub"; sub.platformID = p.id; sub.accountID = a.id; sub.cardAssetID = card.id
        XCTAssertTrue(s.upsert(sub))
        XCTAssertFalse(s.deletePlatform(p))
        XCTAssertTrue(s.delete(card)); XCTAssertNil(s.asset(sub.id)?.cardAssetID)
        s.undo(); XCTAssertEqual(s.asset(sub.id)?.cardAssetID, card.id)
        a.platformID = q.id; XCTAssertTrue(s.upsert(a)); XCTAssertNil(s.asset(sub.id)?.accountID)
        XCTAssertTrue(s.deleteIdentity(i)); XCTAssertEqual(s.account(a.id)?.identityIDs, [])
        s.undo(); XCTAssertEqual(s.account(a.id)?.identityIDs, [i.id])
    }
    @MainActor func testInvalidArchiveRejectedWithoutMutation() throws {
        let (s, v) = fixture(); defer { try? FileManager.default.removeItem(at: v.directory) }
        XCTAssertTrue(s.upsert(Platform(name: "safe")))
        let before = try Data(contentsOf: v.vaultURL)
        for json in ["{}", "{\"version\":2,\"identities\":[]}", "{\"version\":99,\"identities\":[]}"] {
            XCTAssertFalse(s.importData(Data(json.utf8)))
            XCTAssertEqual(s.platforms.count, 1)
            XCTAssertEqual(try Data(contentsOf: v.vaultURL), before)
        }
        var a = Store.Archive()
        let p = Platform(name: "duplicate")
        a.platforms = [p,p]
        XCTAssertFalse(s.importData(try JSONEncoder().encode(a)))
    }
    @MainActor func testCorruptOriginalIsNotOverwritten() throws {
        let (_, v) = fixture(); defer { try? FileManager.default.removeItem(at: v.directory) }
        try FileManager.default.createDirectory(at: v.directory, withIntermediateDirectories: true)
        let bad = Data("broken".utf8)
        try bad.write(to: v.vaultURL)
        let s = Store(storage: v, automaticBackups: false)
        XCTAssertTrue(s.storageBlocked)
        XCTAssertFalse(s.upsert(Platform(name: "should-not-save")))
        XCTAssertEqual(try Data(contentsOf: v.vaultURL), bad)
        var a = Store.Archive(); a.platforms = [Platform(name: "restored")]
        XCTAssertTrue(s.importData(try JSONEncoder().encode(a)))
        XCTAssertFalse(s.storageBlocked)
        XCTAssertEqual(s.platforms.first?.name, "restored")
        let preserved = try FileManager.default.contentsOfDirectory(at: v.directory, includingPropertiesForKeys: nil).first { $0.lastPathComponent.hasPrefix("preserved-") }
        XCTAssertNotNil(preserved)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(preserved)), bad)
    }
    @MainActor func testLegacyMigrationEncryptsAndPreservesRecords() throws {
        let (_, v) = fixture(); defer { try? FileManager.default.removeItem(at: v.directory) }
        try FileManager.default.createDirectory(at: v.directory, withIntermediateDirectories: true)
        var a = Store.Archive()
        let p = Platform(name: "legacy"); a.platforms = [p]
        a.accounts = [Account(platformID: p.id, username: "legacy-user", secret: "legacy-secret")]
        try JSONEncoder().encode(a).write(to: v.legacyURL)
        let s = Store(storage: v, automaticBackups: false)
        XCTAssertFalse(s.storageBlocked)
        XCTAssertEqual(s.accounts.first?.secret, "legacy-secret")
        XCTAssertFalse(FileManager.default.fileExists(atPath: v.legacyURL.path))
        XCTAssertNil(try Data(contentsOf: v.vaultURL).range(of: Data("legacy-secret".utf8)))
    }
    @MainActor func testSaveFailureRollsBack() throws {
        let (s, v) = fixture(); defer { try? FileManager.default.removeItem(at: v.directory) }
        XCTAssertTrue(s.upsert(Platform(name: "original")))
        let hold = v.directory.appendingPathExtension("hold")
        defer { try? FileManager.default.removeItem(at: hold) }
        try FileManager.default.moveItem(at: v.directory, to: hold)
        try Data("file not directory".utf8).write(to: v.directory)
        XCTAssertFalse(s.upsert(Platform(name: "failed")))
        XCTAssertEqual(s.platforms.map(\.name), ["original"])
        XCTAssertNotNil(s.storageError)
    }
    @MainActor func testCurrencyAndOneTimeCost() throws {
        let (s,v) = fixture(); defer { try? FileManager.default.removeItem(at: v.directory) }
        func sub(_ amount: String, _ currency: String, _ cycle: String, _ status: EntityStatus = .active) -> Entity {
            var a = Entity(kind: .subscription); a.name = UUID().uuidString; a.amount = amount; a.currency = currency; a.cycle = cycle; a.status = status; return a
        }
        XCTAssertTrue(s.upsert(sub("120","USD","每年")))
        XCTAssertTrue(s.upsert(sub("30","CNY","每季")))
        XCTAssertTrue(s.upsert(sub("100","USD","一次性")))
        XCTAssertTrue(s.upsert(sub("20","USD","每月",.closed)))
        XCTAssertEqual(s.monthlyCosts["USD"], 10); XCTAssertEqual(s.monthlyCosts["CNY"], 10)
    }
    @MainActor func testExportDoesNotClaimSuccessAndImportRecovery() throws {
        let (s,v) = fixture(); defer { try? FileManager.default.removeItem(at: v.directory) }
        XCTAssertTrue(s.upsert(Platform(name: "before")))
        let export = try XCTUnwrap(s.exportData())
        XCTAssertNil(s.lastBackup)
        let backupDate = Date(timeIntervalSince1970: 1_700_000_000)
        s.markBackupSucceeded(at: backupDate)
        XCTAssertEqual(s.lastBackup, backupDate)
        XCTAssertTrue(s.upsert(Platform(name: "after")))
        XCTAssertTrue(s.importData(export))
        XCTAssertEqual(s.platforms.map(\.name), ["before"])
        s.undo()
        XCTAssertEqual(Set(s.platforms.map(\.name)), Set(["before","after"]))
        XCTAssertEqual(s.lastBackup, backupDate)
        let restarted = Store(storage: v, automaticBackups: false)
        XCTAssertEqual(restarted.lastBackup, backupDate)
        XCTAssertEqual(Set(restarted.platforms.map(\.name)), Set(["before","after"]))
    }
    func testPortableEncryptionAndWrongPassword() throws {
        let original = Data("private-test-record".utf8)
        let box = try PortableBackup.seal(original, password: "a-strong-test-password")
        XCTAssertTrue(PortableBackup.isEncrypted(box))
        XCTAssertNil(box.range(of: original))
        XCTAssertEqual(try PortableBackup.open(box, password: "a-strong-test-password"), original)
        XCTAssertThrowsError(try PortableBackup.open(box, password: "wrong-password"))
        var envelope = try JSONSerialization.jsonObject(with: box) as! [String:Any]
        var bytes = try XCTUnwrap(Data(base64Encoded: envelope["sealed"] as! String))
        bytes[bytes.startIndex] ^= 1
        envelope["sealed"] = bytes.base64EncodedString()
        XCTAssertThrowsError(try PortableBackup.open(JSONSerialization.data(withJSONObject: envelope), password: "a-strong-test-password"))
    }
    func testInputValidation() {
        XCTAssertTrue(InputFormat.validIdentity("foo@example.com", kind: .email))
        XCTAssertFalse(InputFormat.validIdentity("foo@", kind: .email))
        XCTAssertTrue(InputFormat.validIdentity("+65 1234 5678", kind: .phone))
        XCTAssertFalse(InputFormat.validIdentity("abc", kind: .phone))
        XCTAssertEqual(InputFormat.phoneStored("+8613800001234"), "+86 138 0000 1234")
        XCTAssertEqual(InputFormat.phoneStored("+6512345678"), "+6512345678")
        XCTAssertTrue(InputFormat.validAmount("25.90"))
        XCTAssertFalse(InputFormat.validAmount("-1"))
        XCTAssertFalse(InputFormat.validAmount("1e99"))
    }
}
