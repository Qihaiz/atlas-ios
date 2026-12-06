import Foundation
import CryptoKit
import CommonCrypto
import Security

// Password-protected portable backup. No developer-account-specific cloud container.
enum PortableBackup {
    struct Envelope: Codable {
        let format: String
        let version: Int
        let rounds: Int
        let salt: Data
        let sealed: Data
    }
    static let rounds = 600_000
    static let maxBytes = 36 * 1024 * 1024

    private static func key(password: String, salt: Data, rounds: Int) throws -> SymmetricKey {
        let pass = Array(password.utf8)
        guard !pass.isEmpty, pass.count <= 1024, salt.count == 16, rounds == Self.rounds else { throw VaultError.invalidPassword }
        var output = Data(count: 32)
        let status = output.withUnsafeMutableBytes { out in
            salt.withUnsafeBytes { saltBytes in
                pass.withUnsafeBytes { passBytes in
                    CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                        passBytes.baseAddress!.assumingMemoryBound(to: Int8.self), pass.count,
                        saltBytes.baseAddress!.assumingMemoryBound(to: UInt8.self), salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(rounds),
                        out.baseAddress!.assumingMemoryBound(to: UInt8.self), 32)
                }
            }
        }
        guard status == kCCSuccess else { throw VaultError.failedKDF }
        return SymmetricKey(data: output)
    }
    static func seal(_ data: Data, password: String) throws -> Data {
        guard password.count >= 10, data.count <= 25 * 1024 * 1024 else { throw VaultError.invalidPassword }
        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        guard status == errSecSuccess else { throw VaultError.keychain(status) }
        let key = try key(password: password, salt: salt, rounds: rounds)
        guard let sealed = try AES.GCM.seal(data, using: key).combined else { throw VaultError.malformed }
        return try JSONEncoder().encode(Envelope(format: "AtlasEncryptedBackup", version: 1, rounds: rounds, salt: salt, sealed: sealed))
    }
    static func isEncrypted(_ data: Data) -> Bool {
        guard let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return value["format"] as? String == "AtlasEncryptedBackup"
    }
    static func open(_ data: Data, password: String) throws -> Data {
        guard data.count <= maxBytes else { throw VaultError.malformed }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        guard envelope.format == "AtlasEncryptedBackup", envelope.version == 1, envelope.rounds == rounds, envelope.salt.count == 16 else { throw VaultError.malformed }
        do {
            let key = try key(password: password, salt: envelope.salt, rounds: envelope.rounds)
            return try AES.GCM.open(AES.GCM.SealedBox(combined: envelope.sealed), using: key)
        } catch { throw VaultError.invalidPassword }
    }
}
