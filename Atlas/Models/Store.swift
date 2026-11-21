import SwiftUI
import Foundation

@MainActor
final class Store: ObservableObject {
    @Published var identities: [Identity] = [] { didSet { scheduleSave() } }
    @Published var entities: [Entity] = [] { didSet { scheduleSave() } }
    @Published var tab: Int = 0
    @Published var previousTab: Int = 0
    @Published var lastBackup: Date?

    private var isLoading = false
    private var saveTask: Task<Void, Never>?
    private var undoState: (identities: [Identity], entities: [Entity])?

    // MARK: - 生命周期

    init() {
        load()
    }

    // MARK: - 存档

    struct Archive: Codable {
        var version: Int = 1
        var identities: [Identity]
        var entities: [Entity]
        var lastBackup: Date?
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

    private func load() {
        isLoading = true
        defer { isLoading = false }

        guard let data = try? Data(contentsOf: Self.fileURL),
              let archive = try? JSONDecoder().decode(Archive.self, from: data) else {
            identities = Identity.samples()
            entities = Entity.samples()
            return
        }
        identities = archive.identities
        entities = archive.entities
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
        let archive = Archive(identities: identities, entities: entities, lastBackup: lastBackup)
        guard let data = try? JSONEncoder().encode(archive) else { return }
        try? data.write(to: Self.fileURL, options: .atomic)
    }

    // MARK: - 撤销

    func snapshot() {
        undoState = (identities, entities)
    }

    func undo() {
        guard let undoState else { return }
        identities = undoState.identities
        entities = undoState.entities
        self.undoState = nil
    }

    // MARK: - 身份

    func count(of kind: IdentityKind) -> Int {
        identities.filter { $0.kind == kind }.count
    }

    var appsCount: Int {
        identities.reduce(0) { $0 + $1.linked.count }
    }

    func update(_ identity: Identity) {
        if let index = identities.firstIndex(where: { $0.id == identity.id }) {
            identities[index] = identity
        }
    }

    func add(_ identity: Identity) {
        identities.append(identity)
    }

    func deleteIdentity(_ identity: Identity) {
        snapshot()
        identities.removeAll { $0.id == identity.id }
    }

    func identity(for appID: UUID) -> Identity? {
        identities.first { $0.linked.contains { $0.id == appID } }
    }

    // MARK: - App 合并视图

    var appNodes: [AppNode] {
        var order: [String] = []
        var map: [String: AppNode] = [:]
        for identity in identities {
            for app in identity.linked {
                if var existing = map[app.name] {
                    if !existing.identities.contains(where: { $0.id == identity.id }) {
                        existing.identities.append(identity)
                    }
                    map[app.name] = existing
                } else {
                    map[app.name] = AppNode(
                        name: app.name,
                        domain: app.domain,
                        hex: app.hex,
                        category: app.category,
                        identities: [identity]
                    )
                    order.append(app.name)
                }
            }
        }
        return order.compactMap { map[$0] }
    }

    func identities(boundTo appName: String) -> [Identity] {
        identities.filter { identity in
            identity.linked.contains { $0.name == appName }
        }
    }

    func bindings(of appName: String) -> Set<UUID> {
        var result: Set<UUID> = []
        for identity in identities where identity.linked.contains(where: { $0.name == appName }) {
            result.insert(identity.id)
        }
        return result
    }

    func updateApp(
        originalName: String,
        name: String,
        domain: String,
        category: String,
        handle: String,
        note: String
    ) {
        for identityIndex in identities.indices {
            for appIndex in identities[identityIndex].linked.indices
            where identities[identityIndex].linked[appIndex].name == originalName {
                identities[identityIndex].linked[appIndex].name = name
                identities[identityIndex].linked[appIndex].domain = domain
                identities[identityIndex].linked[appIndex].category = category
                identities[identityIndex].linked[appIndex].handle = handle
                identities[identityIndex].linked[appIndex].note = note
            }
        }
    }

    func setBinding(appName: String, template: LinkedApp, identityID: UUID, isOn: Bool) {
        guard let index = identities.firstIndex(where: { $0.id == identityID }) else { return }
        let already = identities[index].linked.contains { $0.name == appName }
        if isOn, !already {
            identities[index].linked.append(
                LinkedApp(
                    name: template.name,
                    domain: template.domain,
                    hex: template.hex,
                    category: template.category,
                    handle: template.handle,
                    note: template.note
                )
            )
        } else if !isOn, already {
            identities[index].linked.removeAll { $0.name == appName }
        }
    }

    func deleteApp(named name: String) {
        snapshot()
        for index in identities.indices {
            identities[index].linked.removeAll { $0.name == name }
        }
    }

    // MARK: - 实体

    func entity(_ id: UUID?) -> Entity? {
        guard let id else { return nil }
        return entities.first { $0.id == id }
    }

    func entities(of kind: EntityKind) -> [Entity] {
        entities.filter { $0.kind == kind }
    }

    func upsert(_ entity: Entity) {
        if let index = entities.firstIndex(where: { $0.id == entity.id }) {
            entities[index] = entity
        } else {
            entities.append(entity)
        }
    }

    func delete(_ entity: Entity) {
        snapshot()
        entities.removeAll { $0.id == entity.id }
    }

    /// 首页 / 角标：30 天内到期或已过期的数量
    var warningCount: Int {
        entities.filter { $0.expiryState.isWarning }.count
    }

    /// 本周（7 天内）要扣费或到期的
    var dueThisWeek: [Entity] {
        entities.filter {
            switch $0.expiryState {
            case .urgent, .overdue: return true
            default: return false
            }
        }
        .sorted { ($0.expiry ?? .distantFuture) < ($1.expiry ?? .distantFuture) }
    }

    /// 实体里被引用最多的「云账户」选项
    var cloudAccounts: [Entity] {
        entities.filter { $0.kind == .cloudAccount }
    }

    var cards: [Entity] {
        entities.filter { $0.kind == .card }
    }

    // MARK: - 搜索

    struct SearchResults {
        var identities: [Identity] = []
        var entities: [Entity] = []
        var apps: [AppNode] = []

        var isEmpty: Bool {
            identities.isEmpty && entities.isEmpty && apps.isEmpty
        }
    }

    func search(_ raw: String) -> SearchResults {
        let query = raw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return SearchResults() }

        func hit(_ text: String) -> Bool {
            let lower = text.lowercased()
            if lower.contains(query) { return true }
            let latin = Self.latinForm(text)
            if latin.contains(query) { return true }
            if Self.initials(text).hasPrefix(query) { return true }
            return false
        }

        var results = SearchResults()
        results.identities = identities.filter {
            hit($0.value) || hit($0.label) || hit($0.note)
        }
        results.entities = entities.filter {
            hit($0.name) || hit($0.subtitle) || hit($0.note)
                || hit($0.region) || hit($0.platform)
        }
        results.apps = appNodes.filter {
            hit($0.name) || hit($0.domain) || hit($0.category)
        }
        return results
    }

    /// 汉字转拼音（无声调）
    static func latinForm(_ text: String) -> String {
        let latin = text.applyingTransform(.mandarinToLatin, reverse: false) ?? text
        return latin.folding(options: .diacriticInsensitive, locale: .current)
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
    }

    /// 拼音首字母：微信 → wx
    static func initials(_ text: String) -> String {
        let latin = text.applyingTransform(.mandarinToLatin, reverse: false) ?? ""
        return latin
            .split(separator: " ")
            .compactMap { $0.first }
            .map(String.init)
            .joined()
            .folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
    }

    // MARK: - 备份

    func exportData() -> Data? {
        let archive = Archive(identities: identities, entities: entities, lastBackup: Date())
        guard let data = try? JSONEncoder().encode(archive) else { return nil }
        lastBackup = Date()
        saveNow()
        return data
    }

    @discardableResult
    func importData(_ data: Data) -> Bool {
        guard let archive = try? JSONDecoder().decode(Archive.self, from: data) else { return false }
        snapshot()
        identities = archive.identities
        entities = archive.entities
        return true
    }
}
