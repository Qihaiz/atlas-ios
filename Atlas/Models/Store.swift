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

    private var isLoading = false
    private var saveTask: Task<Void, Never>?
    private var undoState: Snapshot?

    struct Snapshot {
        var identities: [Identity]
        var platforms: [Platform]
        var accounts: [Account]
        var assets: [Entity]
    }

    init() { load() }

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
            let container = try decoder.container(keyedBy: CodingKeys.self)
            version = (try? container.decodeIfPresent(Int.self, forKey: .version)) ?? 1
            identities = (try? container.decodeIfPresent([Identity].self, forKey: .identities)) ?? []
            platforms = (try? container.decodeIfPresent([Platform].self, forKey: .platforms)) ?? []
            accounts = (try? container.decodeIfPresent([Account].self, forKey: .accounts)) ?? []
            // v1 用 entities 这个名字
            assets = (try? container.decodeIfPresent([Entity].self, forKey: .assets))
                ?? (try? container.decodeIfPresent([Entity].self, forKey: .entities))
                ?? []
            lastBackup = try? container.decodeIfPresent(Date.self, forKey: .lastBackup)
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

    static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("Atlas", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent("atlas.json")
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

    /// 解不开的存档先另存一份，别让示例数据把它顶掉
    private static func quarantine(_ data: Data) {
        let folder = fileURL.deletingLastPathComponent()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let target = folder.appendingPathComponent("atlas-broken-\(formatter.string(from: Date())).json")
        try? data.write(to: target, options: .atomic)
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }

        guard let data = try? Data(contentsOf: Self.fileURL) else {
            seedSamples()
            return
        }

        guard var archive = try? JSONDecoder().decode(Archive.self, from: data) else {
            // 解不开就先留一份原件：示例数据不会把它盖掉，之后还能手工救回来
            Self.quarantine(data)
            seedSamples()
            return
        }

        if archive.version < 2 {
            archive = Store.migrate(archive)
        }

        identities = archive.identities
        platforms = archive.platforms
        accounts = archive.accounts
        assets = archive.assets
        lastBackup = archive.lastBackup
    }

    private func scheduleSave() {
        guard !isLoading else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        var archive = Archive()
        archive.identities = identities
        archive.platforms = platforms
        archive.accounts = accounts
        archive.assets = assets
        archive.lastBackup = lastBackup
        guard let data = try? JSONEncoder().encode(archive) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }

    // MARK: - 撤销

    func snapshot() {
        undoState = Snapshot(identities: identities, platforms: platforms, accounts: accounts, assets: assets)
    }

    func undo() {
        guard let undoState else { return }
        identities = undoState.identities
        platforms = undoState.platforms
        accounts = undoState.accounts
        assets = undoState.assets
        self.undoState = nil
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

    var warningCount: Int { assets.filter { $0.expiryState.isWarning }.count }

    var dueThisWeek: [Entity] {
        assets.filter {
            switch $0.expiryState {
            case .urgent, .overdue: return true
            default: return false
            }
        }
        .sorted { ($0.expiry ?? .distantFuture) < ($1.expiry ?? .distantFuture) }
    }

    var monthlyCost: Double {
        assets.reduce(0) { partial, asset in
            let value = Double(asset.amount) ?? 0
            switch asset.kind {
            case .subscription:
                switch asset.cycle {
                case "每年": return partial + value / 12
                case "每季": return partial + value / 3
                default: return partial + value
                }
            case .server:
                return partial + value
            case .card:
                return partial + value
            case .domain:
                return partial + value / 12
            }
        }
    }

    // MARK: - 写入

    /// 四层全空（引导中断后重开也要能接着走）
    var isEmpty: Bool {
        identities.isEmpty && platforms.isEmpty && accounts.isEmpty && assets.isEmpty
    }

    /// 从零开始：清空所有层，给新手引导用
    func clearAll() {
        snapshot()
        identities = []
        platforms = []
        accounts = []
        assets = []
        saveNow()
    }

    func add(_ identity: Identity) {
        var copy = identity
        if copy.createdAt == nil { copy.createdAt = Date() }
        identities.append(copy)
    }

    func update(_ identity: Identity) {
        if let index = identities.firstIndex(where: { $0.id == identity.id }) {
            identities[index] = identity
        }
    }

    func deleteIdentity(_ identity: Identity) {
        snapshot()
        undoMessage = "已删除 \(identity.label.isEmpty ? identity.value : identity.label)"
        identities.removeAll { $0.id == identity.id }
        for index in accounts.indices {
            accounts[index].identityIDs.removeAll { $0 == identity.id }
        }
    }

    func upsert(_ platform: Platform) {
        if let index = platforms.firstIndex(where: { $0.id == platform.id }) {
            platforms[index] = platform
        } else {
            platforms.append(platform)
        }
    }

    func deletePlatform(_ platform: Platform) {
        // 不级联删：有子项时由 UI 阻止
        platforms.removeAll { $0.id == platform.id }
    }

    func upsert(_ account: Account) {
        if let index = accounts.firstIndex(where: { $0.id == account.id }) {
            accounts[index] = account
        } else {
            accounts.append(account)
        }
    }

    func deleteAccount(_ account: Account) {
        snapshot()
        undoMessage = "已删除账户"
        accounts.removeAll { $0.id == account.id }
        for index in assets.indices where assets[index].accountID == account.id {
            assets[index].accountID = nil
        }
    }

    func upsert(_ asset: Entity) {
        if let index = assets.firstIndex(where: { $0.id == asset.id }) {
            assets[index] = asset
        } else {
            assets.append(asset)
        }
    }

    func delete(_ asset: Entity) {
        snapshot()
        undoMessage = "已删除 \(asset.name)"
        assets.removeAll { $0.id == asset.id }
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
            let cleaned = value.replacingOccurrences(of: "\"", with: "\"\"")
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
        var archive = Archive()
        archive.identities = identities
        archive.platforms = platforms
        archive.accounts = accounts
        archive.assets = assets
        archive.lastBackup = Date()
        guard let data = try? JSONEncoder().encode(archive) else { return nil }
        lastBackup = Date()
        saveNow()
        return data
    }

    @discardableResult
    func importData(_ data: Data) -> Bool {
        guard var archive = try? JSONDecoder().decode(Archive.self, from: data) else { return false }
        if archive.version < 2 { archive = Store.migrate(archive) }
        snapshot()
        identities = archive.identities
        platforms = archive.platforms
        accounts = archive.accounts
        assets = archive.assets
        return true
    }
}



