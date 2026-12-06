import XCTest
@testable import Atlas

final class AtlasRelationshipTests: XCTestCase {
    @MainActor func testAccountAssetEdgeSurvivesSkippedVisualLayer() {
        let platform = Platform(name: "Service")
        let account = Account(platformID: platform.id)
        var asset = Entity(kind: .server)
        asset.name = "Machine"; asset.platformID = platform.id; asset.accountID = account.id
        let edges = AtlasRelationships.edges(identities: [], platforms: [platform], accounts: [account], assets: [asset])
        XCTAssertTrue(edges.contains { $0.kind == .accountAsset && $0.from == "ac-" + account.id.uuidString && $0.to == "as-" + asset.id.uuidString })
        XCTAssertTrue(AtlasRelationships.neighborIDs(of: "ac-" + account.id.uuidString, edges: edges).contains("as-" + asset.id.uuidString))
    }

    @MainActor func testCardReverseTraversalFindsEveryPaymentWithoutDuplicates() {
        var card = Entity(kind: .card); card.name = "Card"
        var first = Entity(kind: .subscription); first.name = "One"; first.cardAssetID = card.id
        var second = Entity(kind: .subscription); second.name = "Two"; second.cardAssetID = card.id
        let edges = AtlasRelationships.edges(identities: [], platforms: [], accounts: [], assets: [card, first, second])
        XCTAssertEqual(edges.count, 2)
        XCTAssertEqual(Set(edges.map(\.id)).count, edges.count)
        XCTAssertEqual(AtlasRelationships.neighborIDs(of: "as-" + card.id.uuidString, edges: edges), Set(["as-" + first.id.uuidString, "as-" + second.id.uuidString]))
    }

    @MainActor func testMissingTargetsAndCrossPlatformAccountDoNotCreateGhostEdges() {
        let platform = Platform(name: "A")
        let other = Platform(name: "B")
        let account = Account(platformID: other.id, identityIDs: [UUID()])
        var asset = Entity(kind: .note); asset.name = "Later"
        asset.platformID = platform.id; asset.accountID = account.id; asset.cardAssetID = UUID()
        let edges = AtlasRelationships.edges(identities: [], platforms: [platform, other], accounts: [account], assets: [asset])
        XCTAssertFalse(edges.contains { $0.kind == .contact || $0.kind == .accountAsset || $0.kind == .payment })
        XCTAssertEqual(edges.count, 2)
    }

    @MainActor func testRepeatedContactLinkProducesOneEdgeAndIsolatedNoteHasNone() {
        let identity = Identity(kind: .email, value: "test@example.com", label: "", skin: .deepSea)
        let platform = Platform(name: "Service")
        let account = Account(platformID: platform.id, identityIDs: [identity.id, identity.id])
        var note = Entity(kind: .note); note.name = "Remember"
        let edges = AtlasRelationships.edges(identities: [identity], platforms: [platform], accounts: [account], assets: [note])
        XCTAssertEqual(edges.filter { $0.kind == .contact }.count, 1)
        XCTAssertTrue(AtlasRelationships.neighborIDs(of: "as-" + note.id.uuidString, edges: edges).isEmpty)
    }
}
