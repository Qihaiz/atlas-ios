import Foundation
import SwiftUI
import Security
import CryptoKit
import UIKit

enum BackupSchedulePolicy {
    static let debounce: TimeInterval = 15
    static let minimumInterval: TimeInterval = 5 * 60

    static func delay(now: Date, lastSuccess: Date?, immediate: Bool) -> TimeInterval {
        guard !immediate else { return 0 }
        return min(minimumInterval, max(debounce, (lastSuccess?.addingTimeInterval(minimumInterval).timeIntervalSince(now)) ?? 0))
    }

    static func fingerprint(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Password-encrypted, immutable snapshots in a folder explicitly selected in Files.
/// Provider write completion is not proof of remote upload or cross-device availability.
@MainActor
final class CloudBackup: ObservableObject {
    static let shared = CloudBackup()
    @Published private(set) var status = "尚未开启"
    @Published private(set) var enabled = false
    @Published private(set) var folderName = ""
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var nextAttempt: Date?
    @Published private(set) var busy = false
    private let defaults: UserDefaults
    private let bookmarkKey = "atlas.cloud.folder.v1"
    private let lastKey = "atlas.cloud.success.v1"
    private let fingerprintKey = "atlas.cloud.fingerprint.v1"
    private var pending: Data?
    private var pendingImmediate = false
    private var lastFingerprint: String?
    private var task: Task<Void, Never>?
    private var generation = UUID()
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var now: () -> Date = Date.init
    private var loadPassword: () throws -> String = CloudBackup.systemPassword
    private var storePassword: (String) throws -> Void = CloudBackup.systemSavePassword
    private var deletePassword: () throws -> Void = CloudBackup.systemDeletePassword
    private var seal: @Sendable (Data, String) async throws -> Data = { data, password in
        try await Task.detached(priority: .utility) { try PortableBackup.seal(data, password: password) }.value
    }
    private var writer: @Sendable (Data, URL) async throws -> String = { data, folder in
        try await Task.detached(priority: .utility) { try CloudBackup.write(data, to: folder) }.value
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        loadConfiguration()
    }

    #if DEBUG
    init(defaults: UserDefaults,
         loadPassword: @escaping () throws -> String,
         storePassword: @escaping (String) throws -> Void,
         deletePassword: @escaping () throws -> Void,
         writer: @escaping @Sendable (Data, URL) async throws -> String,
         seal: @escaping @Sendable (Data, String) async throws -> Data,
         now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.loadPassword = loadPassword
        self.storePassword = storePassword
        self.deletePassword = deletePassword
        self.writer = writer
        self.seal = seal
        self.now = now
        loadConfiguration()
    }

    func waitForScheduledWorkForTesting() async { await task?.value }
    #endif

    private func loadConfiguration() {
        enabled = defaults.data(forKey: bookmarkKey) != nil
        folderName = defaults.string(forKey: "atlas.cloud.folderName") ?? ""
        lastSuccess = defaults.object(forKey: lastKey) as? Date
        lastFingerprint = defaults.string(forKey: fingerprintKey)
        status = enabled ? "已开启 · 等待检查变化" : "尚未开启"
    }

    private static var keyQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.qihaiz.atlas.backup.v1",
         kSecAttrAccount as String: "portable-backup-password"]
    }
    private static func systemPassword() throws -> String {
        var q = keyQuery
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let result = SecItemCopyMatching(q as CFDictionary, &item)
        guard result == errSecSuccess, let d = item as? Data, let pass = String(data: d, encoding: .utf8) else { throw VaultError.keychain(result) }
        return pass
    }
    private static func systemSavePassword(_ pass: String) throws {
        let data = Data(pass.utf8)
        let result = SecItemUpdate(keyQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if result == errSecSuccess { return }
        guard result == errSecItemNotFound else { throw VaultError.keychain(result) }
        var add = keyQuery
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let code = SecItemAdd(add as CFDictionary, nil)
        guard code == errSecSuccess else { throw VaultError.keychain(code) }
    }
    private static func systemDeletePassword() throws {
        let code = SecItemDelete(keyQuery as CFDictionary)
        guard code == errSecSuccess || code == errSecItemNotFound else { throw VaultError.keychain(code) }
    }

    func configure(folder: URL, password: String) throws {
        try PortableBackup.validatePassword(password)
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let bookmark = try folder.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        try storePassword(password)
        cancelPending()
        defaults.set(bookmark, forKey: bookmarkKey)
        defaults.set(folder.lastPathComponent, forKey: "atlas.cloud.folderName")
        defaults.removeObject(forKey: lastKey)
        defaults.removeObject(forKey: fingerprintKey)
        lastSuccess = nil
        lastFingerprint = nil
        folderName = folder.lastPathComponent
        enabled = true
        status = "已开启 · 等待首次备份"
    }

    func disable() throws {
        try deletePassword()
        cancelPending()
        defaults.removeObject(forKey: bookmarkKey)
        defaults.removeObject(forKey: lastKey)
        defaults.removeObject(forKey: fingerprintKey)
        defaults.removeObject(forKey: "atlas.cloud.folderName")
        enabled = false
        lastSuccess = nil
        lastFingerprint = nil
        folderName = ""
        status = "尚未开启"
    }

    func cancelPending() {
        generation = UUID()
        pending = nil
        pendingImmediate = false
        nextAttempt = nil
        task?.cancel()
        finishBackgroundTask()
        if enabled { status = "待处理备份已取消 · 下次打开时检查变化" }
    }

    func refresh(_ data: Data) {
        guard enabled else { return }
        if !busy, pending == nil, lastFingerprint == BackupSchedulePolicy.fingerprint(data) {
            status = "账本无变化 · 上次已写入所选位置"
            return
        }
        schedule(data)
    }

    func schedule(_ data: Data, immediate: Bool = false) {
        guard enabled else { return }
        if !immediate, !busy, lastFingerprint == BackupSchedulePolicy.fingerprint(data) {
            pending = nil
            pendingImmediate = false
            nextAttempt = nil
            task?.cancel()
            status = "账本无变化 · 上次已写入所选位置"
            return
        }
        pending = data
        pendingImmediate = pendingImmediate || immediate
        guard !busy else { return }
        task?.cancel()
        let delay = BackupSchedulePolicy.delay(now: now(), lastSuccess: lastSuccess, immediate: pendingImmediate)
        nextAttempt = now().addingTimeInterval(delay)
        status = delay == 0 ? "正在准备备份…" : "更改已在本机保存 · 自动备份待处理"
        task = Task { [weak self] in
            if delay > 0 {
                do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
                catch { return }
            }
            guard !Task.isCancelled else { return }
            await self?.flush()
        }
    }

    /// Best effort only: iOS can expire or refuse background execution.
    func flushPendingOnBackground() {
        guard enabled, pending != nil || busy else { return }
        if backgroundTask == .invalid {
            backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Atlas encrypted backup") { [weak self] in
                Task { @MainActor in
                    guard let self else { return }
                    self.task?.cancel()
                    self.status = "后台时间已结束 · 下次打开 Atlas 时重试"
                    self.finishBackgroundTask()
                }
            }
        }
        if let pending, !busy { schedule(pending, immediate: true) }
    }

    private func finishBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func flush() async {
        guard enabled, !busy, let data = pending else { return }
        pending = nil
        pendingImmediate = false
        nextAttempt = nil
        busy = true
        let g = generation
        defer {
            busy = false
            finishBackgroundTask()
            if let next = pending, enabled, g != generation || !Task.isCancelled { schedule(next, immediate: pendingImmediate) }
        }
        status = "正在加密备份…"
        do {
            let pass = try loadPassword()
            guard let bookmark = defaults.data(forKey: bookmarkKey) else { throw VaultError.malformed }
            var stale = false
            let folder = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            if stale { throw VaultError.invalidArchive("备份文件夹授权失效，请重新选择") }
            let sealed = try await seal(data, pass)
            guard g == generation, enabled else { return }
            guard !Task.isCancelled else { if pending == nil { pending = data }; return }
            let name = try await writer(sealed, folder)
            guard g == generation, enabled else { return }
            lastFingerprint = BackupSchedulePolicy.fingerprint(data)
            lastSuccess = now()
            defaults.set(lastSuccess, forKey: lastKey)
            defaults.set(lastFingerprint, forKey: fingerprintKey)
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
