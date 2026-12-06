import Foundation

enum BackupFileReader {
    /// Run off the main actor; some document providers must download or coordinate the file.
    static func read(_ url: URL) throws -> Data {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        var coordinationError: NSError?
        var result: Result<Data, Error>?
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { readableURL in
            result = Result {
                if let size = try readableURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                   size > PortableBackup.maxBytes { throw VaultError.invalidArchive("备份文件超过 36 MB，未修改账本。") }
                let data = try Data(contentsOf: readableURL, options: .mappedIfSafe)
                guard data.count <= PortableBackup.maxBytes else { throw VaultError.invalidArchive("备份文件过大，未修改账本。") }
                return data
            }
        }
        if let coordinationError { throw coordinationError }
        guard let result else { throw VaultError.invalidArchive("文件服务未返回可读取的备份，请重试。") }
        return try result.get()
    }
}
