import Foundation

/// Codable ignores unknown keys by default. For a personal vault, reject them before
/// replacing a user's archive so a newer field is never silently discarded.
enum NativeArchiveValidator {
    static func validate(_ data: Data) throws {
        let root = try object(JSONSerialization.jsonObject(with: data), allowed: ["version", "identities", "platforms", "accounts", "assets", "entities", "lastBackup"])
        if root["assets"] != nil && root["entities"] != nil { throw VaultError.invalidArchive("备份同时包含两套资产字段，请保留原文件并检查版本") }
        for raw in try rows(root["identities"]) {
            let identity = try object(raw, allowed: ["id", "kind", "value", "label", "skin", "note", "createdAt", "linked"])
            if let skin = identity["skin"] {
                let fields = try object(skin, allowed: ["id", "name", "hex", "stops"])
                for stop in try rows(fields["stops"]) { _ = try object(stop, allowed: ["at", "hex"]) }
            }
            for linked in try rows(identity["linked"]) {
                _ = try object(linked, allowed: ["id", "name", "domain", "hex", "category", "handle", "note", "createdAt"])
            }
        }
        for platform in try rows(root["platforms"]) {
            _ = try object(platform, allowed: ["id", "name", "domain", "category", "hex", "note", "createdAt"])
        }
        for account in try rows(root["accounts"]) {
            _ = try object(account, allowed: ["id", "platformID", "username", "identityIDs", "loginMethod", "totpIn", "recoveryIn", "credIn", "credVault", "credItem", "secret", "note", "status", "registeredAt", "createdAt"])
        }
        for raw in try rows(root["assets"] ?? root["entities"]) {
            let asset = try object(raw, allowed: ["id", "kind", "name", "note", "createdAt", "status", "expiry", "expiryEnabled", "platformID", "accountID", "brand", "last4", "spec", "region", "amount", "currency", "cycle", "autoRenew", "cardAssetID", "nodes"])
            for node in try rows(asset["nodes"]) { _ = try object(node, allowed: ["id", "protocolName", "port", "note"]) }
        }
    }

    private static func object(_ value: Any, allowed: Set<String>) throws -> [String: Any] {
        guard let result = value as? [String: Any], Set(result.keys).isSubset(of: allowed) else {
            throw VaultError.invalidArchive("备份包含未知字段或记录格式不正确，未覆盖数据，请保留原文件")
        }
        return result
    }
    private static func rows(_ value: Any?) throws -> [Any] {
        guard let value else { return [] }
        guard let result = value as? [Any] else { throw VaultError.invalidArchive("备份记录数组格式不正确") }
        return result
    }
}
