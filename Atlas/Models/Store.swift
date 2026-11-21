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
}
