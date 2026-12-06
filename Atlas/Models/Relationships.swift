import Foundation

/// A single, direction-aware relationship table. The graph never invents links
/// from visual layer positions, and consumers may traverse an edge in either direction.
struct AtlasRelationship: Identifiable, Hashable {
    enum Kind: String { case contact, platformAccount, platformAsset, accountAsset, payment }
    let from: String
    let to: String
    let kind: Kind
    var id: String { "\(kind.rawValue):\(from):\(to)" }
    var title: String {
        switch kind {
        case .contact: return "联系方式"
        case .platformAccount: return "平台账户"
        case .platformAsset: return "所属平台"
        case .accountAsset: return "关联账户"
        case .payment: return "扣款卡"
        }
    }
}

enum AtlasRelationships {
    static func edges(identities: [Identity], platforms: [Platform], accounts: [Account], assets: [Entity]) -> [AtlasRelationship] {
        let identityIDs = Set(identities.map(\.id))
        let platformIDs = Set(platforms.map(\.id))
        let accountByID = Dictionary(accounts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let cards = Set(assets.filter { $0.kind == .card }.map(\.id))
        var result: [AtlasRelationship] = []
        for account in accounts {
            if platformIDs.contains(account.platformID) {
                result.append(AtlasRelationship(from: "ac-" + account.id.uuidString, to: "pf-" + account.platformID.uuidString, kind: .platformAccount))
            }
            for identity in Set(account.identityIDs) where identityIDs.contains(identity) {
                result.append(AtlasRelationship(from: "id-" + identity.uuidString, to: "ac-" + account.id.uuidString, kind: .contact))
            }
        }
        for asset in assets {
            if let platform = asset.platformID, platformIDs.contains(platform) {
                result.append(AtlasRelationship(from: "pf-" + platform.uuidString, to: "as-" + asset.id.uuidString, kind: .platformAsset))
            }
            if let accountID = asset.accountID, let account = accountByID[accountID], account.platformID == asset.platformID {
                result.append(AtlasRelationship(from: "ac-" + accountID.uuidString, to: "as-" + asset.id.uuidString, kind: .accountAsset))
            }
            if let card = asset.cardAssetID, card != asset.id, cards.contains(card) {
                result.append(AtlasRelationship(from: "as-" + asset.id.uuidString, to: "as-" + card.uuidString, kind: .payment))
            }
        }
        return Array(Set(result)).sorted { $0.id < $1.id }
    }

    static func neighborIDs(of id: String, edges: [AtlasRelationship]) -> Set<String> {
        Set(edges.compactMap { edge in edge.from == id ? edge.to : (edge.to == id ? edge.from : nil) })
    }
}
