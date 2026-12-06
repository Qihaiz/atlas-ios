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
    var errorDescription: String? {
        switch self {
        case .keychain(let code): return "钥匙串暂不可用（\(code)）"
        case .missingKey: return "缺少原加密密钥，请使用可移植加密备份恢复"
        case .malformed: return "加密文件格式不正确"
        case .invalidArchive(let reason): return reason
        case .invalidPassword: return "密码错误或备份文件已损坏"
        case .failedKDF: return "无法派生加密密钥"
        }
    }
}

struct VaultStorage {
    let directory: URL
    let service: String
    #if DEBUG
    private var debugKey: SymmetricKey?
    init(directory: URL, debugKey: SymmetricKey) {
        self.directory = directory
        self.service = "atlas.test." + UUID().uuidString
        self.debugKey = debugKey
    }
    #endif
    init(directory: URL? = nil, service: String = "com.qihaiz.atlas.vault.v1") {
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Atlas", isDirectory: true)
        self.service = service
    }
    var legacyURL: URL { directory.appendingPathComponent("atlas.json") }
    var vaultURL: URL { directory.appendingPathComponent("atlas.vault") }
    var recoveryURL: URL { directory.appendingPathComponent("atlas-recovery.vault") }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: "device-key"]
    }
    func key(create: Bool) throws -> SymmetricKey {
        #if DEBUG
        if let debugKey { return debugKey }
        #endif
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecSuccess, let data = item as? Data, data.count == 32 { return SymmetricKey(data: data) }
        guard status == errSecItemNotFound else { throw VaultError.keychain(status) }
        guard create else { throw VaultError.missingKey }
        let key = SymmetricKey(size: .bits256)
        var add = query
        add[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let result = SecItemAdd(add as CFDictionary, nil)
        if result == errSecDuplicateItem { return try self.key(create: false) }
        guard result == errSecSuccess else { throw VaultError.keychain(result) }
        return key
    }
    private func dataIfPresent(_ url: URL) throws -> Data? {
        do { return try Data(contentsOf: url) }
        catch let error as NSError where error.domain == NSCocoaErrorDomain && [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(error.code) { return nil }
    }
    func read() throws -> (data: Data, legacy: Bool)? {
        if let bytes = try dataIfPresent(vaultURL) {
            let box = try AES.GCM.SealedBox(combined: bytes)
            return (try AES.GCM.open(box, using: key(create: false)), false)
        }
        if let bytes = try dataIfPresent(legacyURL) { return (bytes, true) }
        return nil
    }
    private func writeEncrypted(_ data: Data, to url: URL) throws {
        let hasVault = FileManager.default.fileExists(atPath: vaultURL.path)
        let key = try key(create: !hasVault)
        guard let bytes = try AES.GCM.seal(data, using: key).combined else { throw VaultError.malformed }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try bytes.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    func write(_ data: Data) throws { try writeEncrypted(data, to: vaultURL) }
    func writeRecovery(_ data: Data) throws { try writeEncrypted(data, to: recoveryURL) }
    // 保留未知/损坏原件后，再写入经校验的恢复内容。旧文件不会被直接丢弃。
    func restorePreservingOriginal(_ data: Data) throws {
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
