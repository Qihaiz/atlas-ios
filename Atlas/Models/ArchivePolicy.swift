import Foundation

/// One limit for committed plaintext, local reload and portable backup.
enum ArchivePolicy {
    static func validDate(_ value: Date) -> Bool {
        let seconds = value.timeIntervalSince1970
        return seconds.isFinite && seconds >= -62_135_596_800 && seconds < 253_402_300_800
    }
    static let version = 3
    static let maxBytes = 25 * 1024 * 1024
    static let searchCacheLimit = 512

    static func validateSize(_ data: Data) throws {
        guard data.count <= maxBytes else {
            throw VaultError.invalidArchive("账本超过 25 MB，未保存本次修改。请缩短大段内容后重试。")
        }
    }
}
