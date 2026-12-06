import SwiftUI
import Foundation

@MainActor
final class Store: ObservableObject {
    @Published var identities: [Identity] = [] { didSet { scheduleSave() } }
    @Published var platforms: [Platform] = [] { didSet { scheduleSave() } }
    @Published var accounts: [Account] = [] { didSet { scheduleSave() } }
    @Published var assets: [Entity] = [] { didSet { scheduleSave() } }
    @Published var tab: Int = 0
    @Published var previousTab: Int = 0
        @Published var lastBackup: Date?
    @Published var undoMessage: String?
    @Published private(set) var storageError: String?
    @Published private(set) var storageBlocked = false

    private var isLoading = false
    private var saveTask: Task<Void, Never>?
    private var undoState: Snapshot?
    private let storage: VaultStorage

    struct Snapshot {
        var identities: [Identity]
        var platforms: [Platform]
        var accounts: [Account]
        var assets: [Entity]
    }

    init(storage: VaultStorage = VaultStorage()) { self.storage = storage; load() }

    // MARK: - 存档

    struct Archive: Codable {
        var version: Int = 2
        var identities: [Identity] = []
        var platforms: [Platform] = []
        var accounts: [Account] = []
        var assets: [Entity] = []
        var lastBackup: Date?

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
            guard version == 1 || version == 2 else {
                throw VaultError.invalidArchive("不支持此备份版本")
            }
            identities = try c.decode([Identity].self, forKey: .identities)
            if version == 2 {
                platforms = try c.decode([Platform].self, forKey: .platforms)
                accounts = try c.decode([Account].self, forKey: .accounts)
                assets = try c.decode([Entity].self, forKey: .assets)
            } else {
                guard c.contains(.accounts) || c.contains(.platforms) || c.contains(.assets) || c.contains(.entities)
                    || (!identities.isEmpty && identities.allSatisfy({ !$0.value.isEmpty })) else {
                    throw VaultError.invalidArchive("缺少旧版账本字段")
                }
                platforms = try c.decodeIfPresent([Platform].self, forKey: .platforms) ?? []
                accounts = try c.decodeIfPresent([Account].self, forKey: .accounts) ?? []
                assets = try c.decodeIfPresent([Entity].self, forKey: .assets)
                    ?? c.decodeIfPresent([Entity].self, forKey: .entities) ?? []
            }
            lastBackup = try c.decodeIfPresent(Date.self, forKey: .lastBackup)
        }

        enum CodingKeys: String, CodingKey {
            case version, identities, platforms, accounts, assets, entities, lastBackup
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(2, forKey: .version)
            try container.encode(identities, forKey: .identities)
            try container.encode(platforms, forKey: .platforms)
            try container.encode(accounts, forKey: .accounts)
            try container.encode(assets, forKey: .assets)
            try container.encodeIfPresent(lastBackup, forKey: .lastBackup)
        }
    }

    static var fileURL: URL { VaultStorage().legacyURL }
    private var currentArchive: Archive {
        var a = Archive()
        a.identities = identities
        a.platforms = platforms
        a.accounts = accounts
        a.assets = assets
        a.lastBackup = lastBackup
        return a
    }

    static func decodeArchive(_ data: Data) throws -> Archive {
        guard data.count <= 25 * 1024 * 1024 else { throw VaultError.invalidArchive("备份超过 25 MB") }
        var a = try JSONDecoder().decode(Archive.self, from: data)
        if a.version < 2 { a = migrate(a) }
        func unique<T: Identifiable>(_ values: [T]) -> Bool where T.ID == UUID {
            Set(values.map(\.id)).count == values.count
        }
        guard unique(a.identities), unique(a.platforms), unique(a.accounts), unique(a.assets),
              a.assets.allSatisfy({ unique($0.nodes) }) else {
            throw VaultError.invalidArchive("发现重复记录 ID，未改动原数据")
        }
        // 修复旧版本造成的悬空引用，保留所有实际记录。
        let identities = Set(a.identities.map(\.id))
        var platforms = Set(a.platforms.map(\.id))
        let accounts = Dictionary(uniqueKeysWithValues: a.accounts.map { ($0.id, $0.platformID) })
        let cards = Set(a.assets.filter { $0.kind == .card }.map(\.id))
        for i in a.accounts.indices {
            let p = a.accounts[i].platformID
            if platforms.insert(p).inserted {
                a.platforms.append(Platform(id: p, name: "待确认平台", note: "从旧数据恢复的缺失平台，请编辑名称"))
            }
            var seen = Set<UUID>()
            a.accounts[i].identityIDs = a.accounts[i].identityIDs.filter { identities.contains($0) && seen.insert($0).inserted }
        }
        for i in a.assets.indices {
            if let p = a.assets[i].platformID, !platforms.contains(p) { a.assets[i].platformID = nil }
            if let id = a.assets[i].accountID {
                if let p = accounts[id] {
                    if a.assets[i].platformID == nil { a.assets[i].platformID = p }
                    else if a.assets[i].platformID != p { a.assets[i].accountID = nil }
                } else { a.assets[i].accountID = nil }
            }
            if let id = a.assets[i].cardAssetID, !cards.contains(id) || id == a.assets[i].id { a.assets[i].cardAssetID = nil }
        }
        return a
    }

    private func apply(_ archive: Archive) {
        let prior = isLoading
        isLoading = true
        identities = archive.identities
        platforms = archive.platforms
        accounts = archive.accounts
        assets = archive.assets
        lastBackup = archive.lastBackup
        isLoading = prior
    }

    /// 首次启动（没有存档）时置真，用来决定要不要走新手引导
    private(set) var launchedFresh = false

    private func seedSamples() {
        launchedFresh = true
        let sample = Store.samples()
        identities = sample.identities
        platforms = sample.platforms
        accounts = sample.accounts
        assets = sample.assets
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }
        do {
            guard let loaded = try storage.read() else {
                // 新用户默认空账本，不把示例混入真实数据。
                launchedFresh = true
                return
            }
            let archive = try Self.decodeArchive(loaded.data)
            apply(archive)
            if loaded.legacy {
                // 确认新加密存档写成功后才移除明文旧文件。
                try storage.write(JSONEncoder().encode(archive))
                try storage.removeLegacy()
            }
        } catch {
            storageBlocked = true
            storageError = "原存档无法读取或迁移。原文件保留，请重试或从备份恢复。\n" + error.localizedDescription
        }
    }

    func retryLoad() {
        guard storageBlocked else { _ = saveNow(); return }
        storageBlocked = false
        storageError = nil
        load()
    }

    private func scheduleSave() {
        guard !isLoading, !storageBlocked else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    @discardableResult
    func saveNow() -> Bool {
        guard !storageBlocked else { return false }
        do {
            try storage.write(JSONEncoder().encode(currentArchive))
            storageError = nil
            return true
        } catch {
            storageError = "未能保存本次修改，请不要退出 App，解锁设备或检查存储空间后重试。\n" + error.localizedDescription
            return false
        }
    }

    // MARK: - 撤销

    func snapshot() {
        undoState = Snapshot(identities: identities, platforms: platforms, accounts: accounts, assets: assets)
    }

    func undo() {
        guard !storageBlocked, let undoState else { return }
        identities = undoState.identities
        platforms = undoState.platforms
        accounts = undoState.accounts
        assets = undoState.assets
        self.undoState = nil
        _ = saveNow()
    }

    // MARK: - 查询

    func platform(_ id: UUID?) -> Platform? {
        guard let id else { return nil }
        return platforms.first { $0.id == id }
    }

    func account(_ id: UUID?) -> Account? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }
    }

    func asset(_ id: UUID?) -> Entity? {
        guard let id else { return nil }
        return assets.first { $0.id == id }
    }

    func identity(_ id: UUID?) -> Identity? {
        guard let id else { return nil }
        return identities.first { $0.id == id }
    }

    func accounts(ofIdentity id: UUID) -> [Account] {
        accounts.filter { $0.identityIDs.contains(id) }
    }

    func accounts(ofPlatform id: UUID) -> [Account] {
        accounts.filter { $0.platformID == id }
    }

    func assets(ofPlatform id: UUID) -> [Entity] {
        assets.filter { $0.platformID == id }
    }

    func assets(ofAccount id: UUID) -> [Entity] {
        assets.filter { $0.accountID == id }
    }

    func assets(ofKind kind: EntityKind) -> [Entity] {
        assets.filter { $0.kind == kind }
    }

    func identities(ofAccount account: Account) -> [Identity] {
        account.identityIDs.compactMap { identity($0) }
    }

    func count(of kind: IdentityKind) -> Int {
        identities.filter { $0.kind == kind }.count
    }

    var cards: [Entity] { assets.filter { $0.kind == .card } }

    var warningCount: Int { assets.filter { $0.status == .active && $0.expiryState.isWarning }.count }

    var dueThisWeek: [Entity] {
        assets.filter {
            guard $0.status == .active else { return false }
            switch $0.expiryState {
            case .urgent, .overdue: return true
            default: return false
            }
        }
        .sorted { ($0.expiry ?? .distantFuture) < ($1.expiry ?? .distantFuture) }
    }

    var monthlyCosts: [String: Decimal] {
        var totals: [String: Decimal] = [:]
        for asset in assets where asset.status == .active {
            guard let value = Decimal(string: asset.amount, locale: Locale(identifier: "en_US_POSIX")), value >= 0,
                  !asset.amount.isEmpty, !asset.currency.isEmpty else { continue }
            let cost: Decimal
            switch asset.kind {
            case .subscription:
                switch asset.cycle {
                case "每年": cost = value / 12
                case "每季": cost = value / 3
                case "每月": cost = value
                default: continue
                }
            case .server, .card: cost = value
            case .domain: cost = value / 12
            }
            if cost > 0 { totals[asset.currency, default: 0] += cost }
        }
        return totals
    }

    var monthlyCost: Double {
        // 兼容旧调用：仅单一币种时可返回标量。
        guard monthlyCosts.count == 1, let value = monthlyCosts.values.first else { return 0 }
        return NSDecimalNumber(decimal: value).doubleValue
    }

    // MARK: - 写入

    /// 四层全空（引导中断后重开也要能接着走）
    var isEmpty: Bool {
        identities.isEmpty && platforms.isEmpty && accounts.isEmpty && assets.isEmpty
    }

    /// 从零开始：清空所有层，给新手引导用
    func clearAll() {
        guard !storageBlocked else { return }
        snapshot()
        identities = []
        platforms = []
        accounts = []
        assets = []
        saveNow()
    }

    func add(_ identity: Identity) {
        guard !storageBlocked, !identities.contains(where: { $0.id == identity.id }) else { return }
        var copy = identity
        if copy.createdAt == nil { copy.createdAt = Date() }
        identities.append(copy)
    }

    func update(_ identity: Identity) {
        guard !storageBlocked else { return }
        if let index = identities.firstIndex(where: { $0.id == identity.id }) {
            identities[index] = identity
        }
    }

    func deleteIdentity(_ identity: Identity) {
        guard !storageBlocked else { return }
        snapshot()
        undoMessage = "已删除 \(identity.label.isEmpty ? identity.value : identity.label)"
        identities.removeAll { $0.id == identity.id }
        for index in accounts.indices {
            accounts[index].identityIDs.removeAll { $0 == identity.id }
        }
    }

    func upsert(_ platform: Platform) {
        guard !storageBlocked else { return }
        if let index = platforms.firstIndex(where: { $0.id == platform.id }) {
            platforms[index] = platform
        } else {
            platforms.append(platform)
        }
    }

    func deletePlatform(_ platform: Platform) {
        guard !storageBlocked, accounts(ofPlatform: platform.id).isEmpty, assets(ofPlatform: platform.id).isEmpty else { return }
        snapshot()
        undoMessage = "已删除平台"
        platforms.removeAll { $0.id == platform.id }
    }

    func upsert(_ account: Account) {
        guard !storageBlocked, platform(account.platformID) != nil else { return }
        var copy = account
        var seen = Set<UUID>()
        copy.identityIDs = copy.identityIDs.filter { identity($0) != nil && seen.insert($0).inserted }
        if let index = accounts.firstIndex(where: { $0.id == copy.id }) {
            accounts[index] = copy
        } else {
            accounts.append(copy)
        }
        for i in assets.indices where assets[i].accountID == copy.id && assets[i].platformID != copy.platformID {
            assets[i].accountID = nil
        }
    }

    func deleteAccount(_ account: Account) {
        guard !storageBlocked else { return }
        snapshot()
        undoMessage = "已删除账户"
        accounts.removeAll { $0.id == account.id }
        for index in assets.indices where assets[index].accountID == account.id {
            assets[index].accountID = nil
        }
    }

    func upsert(_ asset: Entity) {
        guard !storageBlocked else { return }
        var copy = asset
        if let p = copy.platformID, platform(p) == nil { copy.platformID = nil }
        if let id = copy.accountID {
            if let linked = account(id), linked.platformID == copy.platformID { } else { copy.accountID = nil }
        }
        if let card = copy.cardAssetID, card == copy.id || self.asset(card)?.kind != .card { copy.cardAssetID = nil }
        if let index = assets.firstIndex(where: { $0.id == copy.id }) {
            assets[index] = copy
        } else {
            assets.append(copy)
        }
    }

    func delete(_ asset: Entity) {
        guard !storageBlocked else { return }
        snapshot()
        undoMessage = "已删除 \(asset.name)"
        assets.removeAll { $0.id == asset.id }
        for i in assets.indices where assets[i].cardAssetID == asset.id { assets[i].cardAssetID = nil }
    }

    /// 按名称找平台，没有就建一个
    @discardableResult
    func ensurePlatform(name: String, domain: String = "", category: String = "其他", hex: UInt32? = nil) -> Platform {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let existing = platforms.first(where: {
            $0.name.lowercased() == trimmed.lowercased()
                || (!domain.isEmpty && $0.domain.lowercased() == domain.lowercased())
        }) {
            return existing
        }
        let preset = PlatformPreset.match(name: trimmed) ?? PlatformPreset.match(domain: domain)
        let platform = Platform(
            name: trimmed,
            domain: domain.isEmpty ? (preset?.domain ?? "") : domain,
            category: category == "其他" ? (preset?.category ?? "其他") : category,
            hex: hex ?? preset?.hex ?? 0x8E8E93
        )
        platforms.append(platform)
        return platform
    }

    // MARK: - 搜索

    struct SearchResults {
        var identities: [Identity] = []
        var accounts: [Account] = []
        var platforms: [Platform] = []
        var assets: [Entity] = []

        var isEmpty: Bool {
            identities.isEmpty && accounts.isEmpty && platforms.isEmpty && assets.isEmpty
        }
    }

    func search(_ raw: String) -> SearchResults {
        let query = raw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return SearchResults() }

        func hit(_ text: String) -> Bool {
            let lower = text.lowercased()
            if lower.contains(query) { return true }
            if Store.latinForm(text).contains(query) { return true }
            if Store.initials(text).hasPrefix(query) { return true }
            return false
        }

        var results = SearchResults()
        results.identities = identities.filter { hit($0.value) || hit($0.label) || hit($0.note) }
        results.platforms = platforms.filter { hit($0.name) || hit($0.domain) || hit($0.category) }
        results.accounts = accounts.filter { account in
            hit(account.username)
                || hit(platform(account.platformID)?.name ?? "")
                || hit(account.note)
        }
        results.assets = assets.filter { hit($0.name) || hit($0.subtitle) || hit($0.note) || hit($0.region) }
        return results
    }

    private static var latinCache: [String: String] = [:]
    private static var initialsCache: [String: String] = [:]

    static func latinForm(_ text: String) -> String {
        if let hit = latinCache[text] { return hit }
        let latin = text.applyingTransform(.mandarinToLatin, reverse: false) ?? text
        let result = latin.folding(options: .diacriticInsensitive, locale: .current)
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
        latinCache[text] = result
        return result
    }

    static func initials(_ text: String) -> String {
        if let hit = initialsCache[text] { return hit }
        let latin = text.applyingTransform(.mandarinToLatin, reverse: false) ?? ""
        let result = latin
            .split(separator: " ")
            .compactMap { $0.first }
            .map(String.init)
            .joined()
            .folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
        initialsCache[text] = result
        return result
    }

    // MARK: - 体检

    struct Health {
        var platformCount: Int
        var accountCount: Int
        var assetCount: Int
        var identityCount: Int
        var topPlatforms: [(Platform, Int)]
        var singlePointIdentities: [(Identity, Int)]
        var looseAccounts: Int
        var oauthAccounts: Int
        var monthlyCost: Double
    }

    var health: Health {
        let ranked = platforms.map { platform in
            (platform, accounts(ofPlatform: platform.id).count + assets(ofPlatform: platform.id).count)
        }
        .sorted { $0.1 > $1.1 }

        let single = identities.map { identity in
            (identity, accounts(ofIdentity: identity.id).count)
        }
        .sorted { $0.1 > $1.1 }

        let loose = accounts.filter { $0.identityIDs.isEmpty }.count
        let oauth = accounts.filter { $0.loginMethod != .password }.count

        return Health(
            platformCount: platforms.count,
            accountCount: accounts.count,
            assetCount: assets.count,
            identityCount: identities.count,
            topPlatforms: Array(ranked.prefix(5)),
            singlePointIdentities: Array(single.prefix(3)),
            looseAccounts: loose,
            oauthAccounts: oauth,
            monthlyCost: monthlyCost
        )
    }


    /// CSV 导出：给 Excel 用
    func csvData() -> Data? {
        func escape(_ value: String) -> String {
            let safe = value.trimmingCharacters(in: .whitespacesAndNewlines).first.map { "=+-@".contains($0) } == true || value.first == "\t" || value.first == "\r" ? "'" + value : value
            let cleaned = safe.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(cleaned)\""
        }
        var rows: [String] = [
            ["类型", "名称", "平台", "用户名", "绑定身份", "登录方式", "到期", "金额", "备注"]
                .map(escape).joined(separator: ",")
        ]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"

        for asset in assets {
            rows.append([
                asset.kind.title,
                asset.name,
                platform(asset.platformID)?.name ?? "",
                account(asset.accountID)?.username ?? "",
                "",
                "",
                asset.expiry.map { formatter.string(from: $0) } ?? "",
                asset.amount.isEmpty ? "" : "\(asset.currency) \(asset.amount)",
                asset.note
            ].map(escape).joined(separator: ","))
        }

        for account in accounts {
            rows.append([
                "账户",
                platform(account.platformID)?.name ?? "",
                platform(account.platformID)?.name ?? "",
                account.username,
                identities(ofAccount: account).map { $0.label.isEmpty ? $0.value : $0.label }.joined(separator: " / "),
                account.loginMethod.title,
                "",
                "",
                account.note
            ].map(escape).joined(separator: ","))
        }

        for identity in identities {
            rows.append([
                identity.kind.title,
                identity.value,
                identity.label,
                "",
                "",
                "",
                "",
                "",
                identity.note
            ].map(escape).joined(separator: ","))
        }

        return rows.joined(separator: "\r\n").data(using: .utf8)
    }
    // MARK: - 备份

    func exportData() -> Data? {
        guard !storageBlocked else { return nil }
        var archive = currentArchive
        archive.lastBackup = Date()
        return try? JSONEncoder().encode(archive)
    }

    func markBackupSucceeded(at date: Date = Date()) {
        lastBackup = date
        _ = saveNow()
    }

    @discardableResult
    func importData(_ data: Data) -> Bool {
        do {
            var archive = try Self.decodeArchive(data)
            archive.lastBackup = Date()
            // 原存档读取失败时不覆盖，避免破坏未知密钥或不可读原文件。
            guard !storageBlocked else { return false }
            try storage.writeRecovery(JSONEncoder().encode(currentArchive))
            try storage.write(JSONEncoder().encode(archive))
            saveTask?.cancel()
            snapshot()
            apply(archive)
            undoMessage = "已恢复备份，可撤销"
            storageError = nil
            return true
        } catch {
            storageError = "恢复未完成，原账本保留。\n" + error.localizedDescription
            return false
        }
    }


}



