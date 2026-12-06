import Foundation
import SwiftUI
import Security

/// User-selected Files/iCloud Drive folder. Never hardcode the signing seller's App Group.
@MainActor
final class CloudBackup: ObservableObject {
    static let shared = CloudBackup()
    @Published private(set) var status = "尚未开启"
    @Published private(set) var enabled = false
    @Published private(set) var folderName = ""
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var busy = false
    private let defaults = UserDefaults.standard
    private let bookmarkKey = "atlas.cloud.folder.v1"
    private let lastKey = "atlas.cloud.success.v1"
    private var pending: Data?
    private var lastWritten: Data?
    private var task: Task<Void, Never>?
    private var generation = UUID()
    private var keyQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.qihaiz.atlas.backup.v1",
         kSecAttrAccount as String: "portable-backup-password"]
    }
    private init() {
        enabled = defaults.data(forKey: bookmarkKey) != nil
        folderName = defaults.string(forKey: "atlas.cloud.folderName") ?? ""
        lastSuccess = defaults.object(forKey: lastKey) as? Date
        status = enabled ? "已开启 · 等待备份" : "尚未开启"
    }
    private func password() throws -> String {
        var q = keyQuery
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let result = SecItemCopyMatching(q as CFDictionary, &item)
        guard result == errSecSuccess, let d = item as? Data, let pass = String(data: d, encoding: .utf8) else { throw VaultError.keychain(result) }
        return pass
    }
    private func savePassword(_ pass: String) throws {
        let d = Data(pass.utf8)
        let result = SecItemUpdate(keyQuery as CFDictionary, [kSecValueData as String: d] as CFDictionary)
        if result == errSecSuccess { return }
        guard result == errSecItemNotFound else { throw VaultError.keychain(result) }
        var add = keyQuery
        add[kSecValueData as String] = d
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let code = SecItemAdd(add as CFDictionary, nil)
        guard code == errSecSuccess else { throw VaultError.keychain(code) }
    }
    func configure(folder: URL, password: String) throws {
        guard password.count >= 10 else { throw VaultError.invalidPassword }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let bookmark = try folder.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        try savePassword(password)
        generation = UUID()
        pending = nil
        task?.cancel()
        defaults.set(bookmark, forKey: bookmarkKey)
        defaults.set(folder.lastPathComponent, forKey: "atlas.cloud.folderName")
        defaults.removeObject(forKey: lastKey)
        lastSuccess = nil
        folderName = folder.lastPathComponent
        enabled = true
        lastWritten = nil
        status = "已开启 · 等待首次备份"
    }
    func disable() {
        generation = UUID()
        pending = nil
        task?.cancel()
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: lastKey)
        defaults.removeObject(forKey: "atlas.cloud.folderName")
        SecItemDelete(keyQuery as CFDictionary)
        enabled = false
        lastSuccess = nil
        folderName = ""
        status = "尚未开启"
    }
    func cancelPending() {
        generation = UUID(); pending = nil; task?.cancel()
    }
    func refresh(_ data: Data) {
        guard enabled, !busy, pending == nil, lastWritten != data else { return }
        // On a new app session avoid creating an identical backup every time it becomes active.
        if lastWritten == nil, let lastSuccess, Date().timeIntervalSince(lastSuccess) < 3600 { return }
        schedule(data)
    }
    func schedule(_ data: Data, immediate: Bool = false) {
        guard enabled else { return }
        if !immediate && lastWritten == data { return }
        pending = data
        guard !busy else { return }
        task?.cancel()
        task = Task { [weak self] in
            if !immediate { try? await Task.sleep(nanoseconds: 1_500_000_000) }
            guard !Task.isCancelled else { return }
            await self?.flush()
        }
    }
    private func flush() async {
        guard enabled, !busy, let data = pending else { return }
        pending = nil
        busy = true
        let g = generation
        defer {
            busy = false
            if let next = pending, enabled { schedule(next, immediate: true) }
        }
        status = "正在加密备份…"
        do {
            let pass = try password()
            guard let bookmark = defaults.data(forKey: bookmarkKey) else { throw VaultError.malformed }
            var stale = false
            let folder = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            if stale { throw VaultError.invalidArchive("备份文件夹授权失效，请重新选择") }
            let sealed = try await Task.detached(priority: .utility) { try PortableBackup.seal(data, password: pass) }.value
            guard !Task.isCancelled, g == generation, enabled else { return }
            // Execute provider I/O off the main actor; wait for actual file write completion.
            let name = try await Task.detached(priority: .utility) {
                try Self.write(sealed, to: folder)
            }.value
            guard g == generation, enabled else { return }
            lastWritten = data
            lastSuccess = Date()
            defaults.set(lastSuccess, forKey: lastKey)
            status = "已写入 " + name + " · 云端上传由文件服务管理"
        } catch {
            guard g == generation, enabled else { return }
            status = "备份失败 · " + error.localizedDescription
        }
    }
    nonisolated private static func write(_ data: Data, to folder: URL) throws -> String {
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        // Each backup is immutable, so another device can never silently overwrite it.
        let name = "Atlas-" + formatter.string(from: Date()) + "-" + String(UUID().uuidString.prefix(8)) + ".json"
        let file = folder.appendingPathComponent(name)
        var coordinateError: NSError?
        var writeError: Error?
        var wrote = false
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: file, options: [], error: &coordinateError) { url in
            do { try data.write(to: url, options: .atomic); wrote = true } catch { writeError = error }
        }
        if let error = coordinateError { throw error }
        if let error = writeError { throw error }
        guard wrote else { throw VaultError.invalidArchive("文件服务未确认写入") }
        return name
    }
}
