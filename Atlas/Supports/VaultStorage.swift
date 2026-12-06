import Foundation
import CryptoKit
import Security

enum VaultError: LocalizedError {
    case keychain(OSStatus)
    case missingKey
    case malformed
    case invalidArchive(String)
    case invalidPassword
    case failedKDF
    case invalidKeyMaterial
    case archiveTooLarge
    var errorDescription: String? {
        switch self {
        case .keychain(let code): return "钥匙串暂不可用（\(code)）"
        case .missingKey: return "缺少原加密密钥，请使用可移植加密备份恢复"
        case .malformed: return "加密文件格式不正确"
        case .invalidArchive(let reason): return reason
        case .invalidPassword: return "密码错误或备份文件已损坏"
        case .failedKDF: return "无法派生加密密钥"
        case .invalidKeyMaterial: return "本机密钥格式异常，原文件保留。可在新安装或其他设备上使用加密备份恢复。"
        case .archiveTooLarge: return "账本超过 25 MB，未保存本次修改。请缩短过长文本后重试。"
        }
    }
}

struct VaultStorage {
    let directory: URL
    let service: String
    #if DEBUG
    private var debugKey: SymmetricKey?
    private var debugKeychainRead: (() -> (OSStatus, Data?))?
    private var debugKeychainAdd: ((Data) -> OSStatus)?
    private var debugBeforeWrite: ((URL) throws -> Void)?
    init(directory: URL, debugKey: SymmetricKey, beforeWrite: ((URL) throws -> Void)? = nil) {
        self.directory = directory
        self.service = "atlas.test." + UUID().uuidString
        self.debugKey = debugKey
        self.debugBeforeWrite = beforeWrite
    }
    /// Test-only fault injection. Release builds always use the system Keychain.
    init(directory: URL, keychainRead: @escaping () -> (OSStatus, Data?), keychainAdd: @escaping (Data) -> OSStatus) {
        self.directory = directory
        self.service = "atlas.test." + UUID().uuidString
        self.debugKeychainRead = keychainRead
        self.debugKeychainAdd = keychainAdd
    }
    #endif
    init(directory: URL? = nil, service: String = "com.qihaiz.atlas.vault.v1") {
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Atlas", isDirectory: true)
        self.service = service
    }
    var legacyURL: URL { directory.appendingPathComponent("atlas.json") }
    var vaultURL: URL { directory.appendingPathComponent("atlas.vault") }
    var recoveryURL: URL { directory.appendingPathComponent("atlas-recovery.vault") }
    var upgradeOriginalURL: URL { directory.appendingPathComponent("atlas-pre-v3.vault") }
    private var recoveryJournalURL: URL { directory.appendingPathComponent("atlas-recovery-journal.json") }
    var hasRecovery: Bool {
        if let selected = try? selectedRecoveryURL(), FileManager.default.fileExists(atPath: selected.path) { return true }
        return FileManager.default.fileExists(atPath: recoveryURL.path)
    }

    private struct RecoveryJournal: Codable {
        let snapshotName: String
        let committedVaultDigest: String
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "device-key"]
    }
    func key(create: Bool) throws -> SymmetricKey {
        #if DEBUG
        if let debugKey { return debugKey }
        #endif
        let (status, data) = readKeychain()
        if status == errSecSuccess {
            guard let data, data.count == 32 else { throw VaultError.invalidKeyMaterial }
            return SymmetricKey(data: data)
        }
        guard status == errSecItemNotFound else { throw VaultError.keychain(status) }
        guard create else { throw VaultError.missingKey }
        let key = SymmetricKey(size: .bits256)
        let result = addKeychain(key.withUnsafeBytes { Data($0) })
        if result == errSecDuplicateItem { return try self.key(create: false) }
        guard result == errSecSuccess else { throw VaultError.keychain(result) }
        return key
    }
    private func readKeychain() -> (OSStatus, Data?) {
        #if DEBUG
        if let debugKeychainRead { return debugKeychainRead() }
        #endif
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        return (status, item as? Data)
    }
    private func addKeychain(_ data: Data) -> OSStatus {
        #if DEBUG
        if let debugKeychainAdd { return debugKeychainAdd(data) }
        #endif
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil)
    }
    private func dataIfPresent(_ url: URL, maximum: Int) throws -> Data? {
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            if let size, size > maximum { throw VaultError.archiveTooLarge }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            guard data.count <= maximum else { throw VaultError.archiveTooLarge }
            return data
        }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(error.code) { return nil }
    }
    func read() throws -> (data: Data, legacy: Bool)? {
        if let bytes = try dataIfPresent(vaultURL, maximum: ArchivePolicy.maxBytes + 28) {
            let box = try AES.GCM.SealedBox(combined: bytes)
            return (try AES.GCM.open(box, using: key(create: false)), false)
        }
        if let bytes = try dataIfPresent(legacyURL, maximum: ArchivePolicy.maxBytes) { return (bytes, true) }
        return nil
    }
    func readRecovery() throws -> Data? {
        let url = try selectedRecoveryURL()
        guard let bytes = try dataIfPresent(url, maximum: ArchivePolicy.maxBytes + 28) else { return nil }
        return try AES.GCM.open(AES.GCM.SealedBox(combined: bytes), using: key(create: false))
    }
    private func recoveryJournal() throws -> RecoveryJournal? {
        guard let data = try dataIfPresent(recoveryJournalURL, maximum: 4096) else { return nil }
        let journal = try JSONDecoder().decode(RecoveryJournal.self, from: data)
        guard journal.snapshotName.hasPrefix("atlas-restore-"), journal.snapshotName.hasSuffix(".vault"),
              URL(fileURLWithPath: journal.snapshotName).lastPathComponent == journal.snapshotName,
              journal.committedVaultDigest.count == 64 else { throw VaultError.malformed }
        return journal
    }
    private func committed(_ journal: RecoveryJournal) throws -> Bool {
        guard let bytes = try dataIfPresent(vaultURL, maximum: ArchivePolicy.maxBytes + 28) else { return false }
        return Self.digest(bytes) == journal.committedVaultDigest
    }
    private func selectedRecoveryURL() throws -> URL {
        if let journal = try recoveryJournal(), try committed(journal) {
            return directory.appendingPathComponent(journal.snapshotName)
        }
        return recoveryURL
    }
    private static func digest(_ bytes: Data) -> String {
        SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }
    /// Finish a previously committed recovery publication before changing live ciphertext again.
    /// If publication fails, fail the next mutation rather than lose the journal's commit proof.
    private func finishRecoveryJournal() throws {
        guard let journal = try recoveryJournal() else { return }
        let snapshot = directory.appendingPathComponent(journal.snapshotName)
        if try committed(journal) {
            guard let bytes = try dataIfPresent(snapshot, maximum: ArchivePolicy.maxBytes + 28) else { throw VaultError.malformed }
            _ = try AES.GCM.open(AES.GCM.SealedBox(combined: bytes), using: key(create: false))
            try writeBytes(bytes, to: recoveryURL)
        }
        // Do not remove the referenced candidate until the journal itself is removed.
        try FileManager.default.removeItem(at: recoveryJournalURL)
        try? FileManager.default.removeItem(at: snapshot)
    }
    /// Called only after the caller validates the old archive. Preserve its original format.
    /// The fixed checkpoint is never replaced by a later v3 launch or a partial failed write.
    func preserveUpgradeOriginal() throws {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: upgradeOriginalURL.path) else { return }
        let bytes: Data
        if let encrypted = try dataIfPresent(vaultURL, maximum: ArchivePolicy.maxBytes + 28) {
            bytes = encrypted
        } else if let legacy = try dataIfPresent(legacyURL, maximum: ArchivePolicy.maxBytes) {
            guard let encrypted = try AES.GCM.seal(legacy, using: key(create: true)).combined else { throw VaultError.malformed }
            bytes = encrypted
        } else { return }
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let temporary = directory.appendingPathComponent("upgrade-" + UUID().uuidString + ".tmp")
        defer { try? fm.removeItem(at: temporary) }
        try bytes.write(to: temporary, options: [.atomic, .completeFileProtection])
        try fm.moveItem(at: temporary, to: upgradeOriginalURL)
    }
    private func encryptedBytes(_ data: Data) throws -> Data {
        guard data.count <= ArchivePolicy.maxBytes else { throw VaultError.archiveTooLarge }
        let hasVault = FileManager.default.fileExists(atPath: vaultURL.path)
        let key = try key(create: !hasVault)
        guard let bytes = try AES.GCM.seal(data, using: key).combined else { throw VaultError.malformed }
        return bytes
    }
    private func writeBytes(_ bytes: Data, to url: URL) throws {
        #if DEBUG
        try debugBeforeWrite?(url)
        #endif
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try bytes.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    func write(_ data: Data) throws {
        let bytes = try encryptedBytes(data)
        try finishRecoveryJournal()
        try writeBytes(bytes, to: vaultURL)
    }
    func writeRecovery(_ data: Data) throws {
        let bytes = try encryptedBytes(data)
        try finishRecoveryJournal()
        try writeBytes(bytes, to: recoveryURL)
    }
    /// The live archive and selected recovery stay coherent across write failures and termination.
    /// A durable journal selects the candidate only if the exact new ciphertext committed.
    func replaceWithRecovery(_ newData: Data, previousData: Data) throws {
        guard newData.count <= ArchivePolicy.maxBytes, previousData.count <= ArchivePolicy.maxBytes else { throw VaultError.archiveTooLarge }
        try finishRecoveryJournal()
        let newBytes = try encryptedBytes(newData)
        let recoveryBytes = try encryptedBytes(previousData)
        let name = "atlas-restore-" + UUID().uuidString + ".vault"
        let candidate = directory.appendingPathComponent(name)
        let journal = RecoveryJournal(snapshotName: name, committedVaultDigest: Self.digest(newBytes))
        try writeBytes(recoveryBytes, to: candidate)
        do {
            try writeBytes(JSONEncoder().encode(journal), to: recoveryJournalURL)
            try writeBytes(newBytes, to: vaultURL)
        } catch {
            if (try? committed(journal)) == true {
                try? finishRecoveryJournal()
                return
            }
            // The live write has not succeeded. Keep the old recovery and old live bytes.
            if FileManager.default.fileExists(atPath: recoveryJournalURL.path) {
                do {
                    try FileManager.default.removeItem(at: recoveryJournalURL)
                    try? FileManager.default.removeItem(at: candidate)
                } catch { /* Retain both journal and candidate for deterministic restart resolution. */ }
            } else { try? FileManager.default.removeItem(at: candidate) }
            throw error
        }
        // Publication is maintenance after the commit point: if it fails the durable journal
        // already makes readRecovery select this candidate, including after a process restart.
        try? finishRecoveryJournal()
    }
    // 保留未知/损坏原件后，再写入经校验的恢复内容。旧文件不会被直接丢弃。
    func restorePreservingOriginal(_ data: Data) throws {
        guard data.count <= ArchivePolicy.maxBytes else { throw VaultError.archiveTooLarge }
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let stamp = UUID().uuidString
        for old in [vaultURL, legacyURL] where fm.fileExists(atPath: old.path) {
            let copy = directory.appendingPathComponent("preserved-" + stamp + "-" + old.lastPathComponent)
            try fm.copyItem(at: old, to: copy)
            try fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: copy.path)
        }
        let key = try key(create: true)
        guard let bytes = try AES.GCM.seal(data, using: key).combined else { throw VaultError.malformed }
        try bytes.write(to: vaultURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        // 旧明文文件已复制保护；清理失败不影响恢复文件本身。
        try? removeLegacy()
    }

    func removeLegacy() throws {
        if FileManager.default.fileExists(atPath: legacyURL.path) { try FileManager.default.removeItem(at: legacyURL) }
    }
}
