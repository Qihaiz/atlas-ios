import SwiftUI

@MainActor
final class Store: ObservableObject {
    @Published var identities: [Identity]
    @Published var records: [EntityRecord]

    init(
        identities: [Identity] = Identity.samples(),
        records: [EntityRecord] = EntityRecord.samples()
    ) {
        self.identities = identities
        self.records = records
    }

    var appsCount: Int {
        identities.reduce(0) { $0 + $1.linked.count }
    }

    func count(of kind: IdentityKind) -> Int {
        identities.filter { $0.kind == kind }.count
    }

    /// 同名 App 合并成一个节点，挂上所有绑定它的身份。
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

    /// 某个 App 名被哪些身份绑定（用于列表右侧的彩点）
    func identities(boundTo appName: String) -> [Identity] {
        identities.filter { identity in
            identity.linked.contains { $0.name == appName }
        }
    }

    func identity(for appID: UUID) -> Identity? {
        identities.first { $0.linked.contains { $0.id == appID } }
    }

    func update(_ app: LinkedApp) {
        for index in identities.indices {
            if let inner = identities[index].linked.firstIndex(where: { $0.id == app.id }) {
                identities[index].linked[inner] = app
            }
        }
    }

    func update(_ identity: Identity) {
        if let index = identities.firstIndex(where: { $0.id == identity.id }) {
            identities[index] = identity
        }
    }

    func update(_ record: EntityRecord) {
        if let index = records.firstIndex(where: { $0.id == record.id }) {
            records[index] = record
        }
    }

    func addRecord(group: String = "其他") {
        records.append(
            EntityRecord(
                group: group,
                title: "新条目",
                subtitle: "",
                hex: 0x0A84FF,
                symbol: "square.dashed"
            )
        )
    }

    func delete(_ record: EntityRecord) {
        records.removeAll { $0.id == record.id }
    }

    // MARK: - 身份

    func deleteIdentity(_ identity: Identity) {
        identities.removeAll { $0.id == identity.id }
    }

    // MARK: - 网站 / App（按名称合并操作）

    func deleteApp(named name: String) {
        for index in identities.indices {
            identities[index].linked.removeAll { $0.name == name }
        }
    }

    /// 谁绑定了这个 App
    func bindings(of appName: String) -> Set<UUID> {
        var result: Set<UUID> = []
        for identity in identities {
            if identity.linked.contains(where: { $0.name == appName }) {
                result.insert(identity.id)
            }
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

    /// 打开 / 关闭某个身份对这个 App 的绑定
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
}
