import Foundation
import CryptoKit
import CoreFoundation

/// The export schema at Qihaiz/Atlas@914e776 (Web and its first native client).
/// It uses short string IDs, `type`, `identityIds`, and milliseconds since 1970.
/// Detection is explicit; unknown fields reject instead of being silently discarded.
@MainActor
enum LegacyArchiveImporter {
    static func stableID(namespace: String, source: String) -> UUID {
        var b = Array(SHA256.hash(data: Data(("com.qihaiz.atlas.legacy/" + namespace + "/" + source).utf8)).prefix(16))
        b[6] = (b[6] & 0x0f) | 0x80 // UUID v8, application-defined deterministic mapping.
        b[8] = (b[8] & 0x3f) | 0x80
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    static func decodeIfRecognized(_ data: Data) throws -> Store.Archive? {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let records = root["identities"] as? [[String: Any]]
        let oldAccounts = root["accounts"] as? [[String: Any]]
        let hasLegacyShape = records?.contains(where: { $0["type"] != nil && $0["kind"] == nil }) == true
            || oldAccounts?.contains(where: { $0["name"] != nil && $0["platformID"] == nil }) == true
        let tagged = root["app"] as? String == "atlas"
        let emptyLegacy = records?.isEmpty == true && oldAccounts?.isEmpty == true && root["platforms"] == nil && root["assets"] == nil && root["entities"] == nil
        guard tagged || hasLegacyShape || emptyLegacy else { return nil }
        guard let records, let oldAccounts else { throw VaultError.invalidArchive("旧版备份缺少记录数组") }
        if root["app"] != nil && !tagged { throw VaultError.invalidArchive("无法识别此备份的应用标记") }
        if root["version"] != nil {
            guard try number(root, "version", isTimestamp: false) == 1 else { throw VaultError.invalidArchive("不支持此旧版备份版本") }
        }
        try checkKeys(root, allowed: ["app", "version", "exportedAt", "identities", "accounts", "deleted", "demo"], context: "旧版备份")
        var archive = Store.Archive()
        archive.sourceVersion = 0
        if let raw = root["exportedAt"] {
            guard let text = raw as? String else { throw VaultError.invalidArchive("旧版导出时间格式错误") }
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var date = formatter.date(from: text)
            if date == nil { formatter.formatOptions = [.withInternetDateTime]; date = formatter.date(from: text) }
            guard let date, ArchivePolicy.validDate(date) else { throw VaultError.invalidArchive("旧版导出时间无效") }
            archive.lastBackup = date
        }
        for row in records {
            _ = try number(row, "order", isTimestamp: false)
            _ = try number(row, "updatedAt")
        }
        for row in oldAccounts {
            _ = try number(row, "createdAt")
            _ = try number(row, "updatedAt")
        }
        var oldIdentityIDs = Set<String>()
        var oldAccountIDs = Set<String>()
        var identityMap: [String: UUID] = [:]
        let skins: [String: AtlasSkin] = ["#0a84ff": .deepSea, "#30d158": .lime, "#ff9f0a": .sunset, "#ff375f": .berry, "#bf5af2": .aurora, "#64d2ff": .glacier, "#ff453a": .coral, "#5e5ce6": .indigo, "#00c7be": .bay, "#3a3a3c": .obsidian]
        let sortedRecords = records.enumerated().sorted { lhs, rhs in
            let a = lhs.element["order"] as? Double ?? Double(lhs.offset)
            let b = rhs.element["order"] as? Double ?? Double(rhs.offset)
            return a == b ? lhs.offset < rhs.offset : a < b
        }.map(\.element)
        for row in sortedRecords {
            try checkKeys(row, allowed: ["id", "type", "value", "label", "color", "notes", "order", "updatedAt"], context: "旧版联系方式")
            let oldID = try requiredString(row, "id")
            guard oldIdentityIDs.insert(oldID).inserted else { throw VaultError.invalidArchive("旧版备份包含重复联系方式标识") }
            let type = try requiredString(row, "type")
            guard let kind = IdentityKind(rawValue: type) else { throw VaultError.invalidArchive("不支持的旧版联系方式类型") }
            let value = try requiredString(row, "value")
            let color = try optionalString(row, "color").lowercased()
            var note = try optionalString(row, "notes")
            appendUpdatedAt(row, to: &note)
            if !color.isEmpty, skins[color] == nil { note += (note.isEmpty ? "" : "\n") + "旧版卡面颜色：" + color }
            let id = stableID(namespace: "identity", source: oldID)
            identityMap[oldID] = id
            archive.identities.append(Identity(id: id, kind: kind, value: value, label: try optionalString(row, "label"), skin: skins[color] ?? .deepSea, note: note))
        }
        var platformMap: [String: UUID] = [:]
        for row in oldAccounts {
            try checkKeys(row, allowed: ["id", "name", "domain", "category", "identityIds", "handle", "notes", "createdAt", "updatedAt"], context: "旧版账户")
            let oldID = try requiredString(row, "id")
            guard oldAccountIDs.insert(oldID).inserted else { throw VaultError.invalidArchive("旧版备份包含重复账户标识") }
            let name = try requiredString(row, "name")
            let rawDomain = try optionalString(row, "domain")
            let domain = InputFormat.domain(rawDomain)
            let category = try optionalString(row, "category", fallback: "其他")
            let created = Date(timeIntervalSince1970: (try number(row, "createdAt") ?? 0) / 1000)
            let platformKey = domain.isEmpty ? "name:" + name.lowercased() : "domain:" + domain
            let platformID = platformMap[platformKey] ?? stableID(namespace: "platform", source: platformKey)
            if platformMap[platformKey] == nil {
                let preset = AutoDetect.platform(domain: domain) ?? AutoDetect.platform(name: name)
                archive.platforms.append(Platform(id: platformID, name: name, domain: domain, category: category, hex: preset?.hex ?? 0x8E8E93, createdAt: created))
                platformMap[platformKey] = platformID
            }
            let links: [String]
            if let raw = row["identityIds"] { guard let ids = raw as? [String] else { throw VaultError.invalidArchive("旧版账户关联格式错误") }; links = ids }
            else { links = [] }
            let missing = links.filter { identityMap[$0] == nil }
            if !missing.isEmpty { archive.migrationWarnings.append("一个旧账户的 \(missing.count) 条联系方式已不存在，保留该账户并移除失效关联。") }
            var note = try optionalString(row, "notes")
            appendUpdatedAt(row, to: &note)
            if let platform = archive.platforms.first(where: { $0.id == platformID }) {
                var metadata: [String] = []
                if name != platform.name { metadata.append("旧平台名称：" + name) }
                if rawDomain != platform.domain { metadata.append("旧平台域名：" + rawDomain) }
                if category != platform.category { metadata.append("旧平台分类：" + category) }
                if !metadata.isEmpty { note += (note.isEmpty ? "" : "\n") + metadata.joined(separator: "\n") }
            }
            if row["createdAt"] == nil { note += (note.isEmpty ? "" : "\n") + "旧版未记录创建时间。" }
            archive.accounts.append(Account(id: stableID(namespace: "account", source: oldID), platformID: platformID, username: try optionalString(row, "handle"), identityIDs: links.compactMap { identityMap[$0] }, note: note, createdAt: created))
        }
        // Tombstones in legacy native snapshots belong to the old sync protocol.
        // Preserve their meaning without importing that protocol or resurrecting deleted records.
        if let raw = root["deleted"] {
            guard let deleted = raw as? [String: Any] else { throw VaultError.invalidArchive("旧版删除记录格式错误") }
            for oldID in deleted.keys {
                guard let deletedAt = try number(deleted, oldID) else { throw VaultError.invalidArchive("旧版删除时间缺失") }
                if let row = records.first(where: { $0["id"] as? String == oldID }), deletedAt >= (row["updatedAt"] as? Double ?? 0) {
                    archive.identities.removeAll { $0.id == identityMap[oldID] }
                }
                if let row = oldAccounts.first(where: { $0["id"] as? String == oldID }), deletedAt >= (row["updatedAt"] as? Double ?? 0) {
                    archive.accounts.removeAll { $0.id == stableID(namespace: "account", source: oldID) }
                }
            }
        }
        archive.migrationWarnings.append("已导入历史 Atlas 记录；旧ID已稳定转换，账户没有按名称合并。旧同步配置不会迁移。")
        return archive
    }

    private static func checkKeys(_ object: [String: Any], allowed: Set<String>, context: String) throws {
        guard Set(object.keys).isSubset(of: allowed) else {
            throw VaultError.invalidArchive(context + "包含当前不支持的字段，未覆盖数据，请保留原备份。")
        }
    }
    private static func number(_ object: [String: Any], _ key: String, isTimestamp: Bool = true) throws -> Double? {
        guard let raw = object[key], !(raw is NSNull) else { return nil }
        guard let value = raw as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(), value.doubleValue.isFinite else { throw VaultError.invalidArchive("旧版数字字段格式错误：" + key) }
        let number = value.doubleValue
        guard !isTimestamp || (number >= 0 && number < 253_402_300_800_000) else { throw VaultError.invalidArchive("旧版时间无效：" + key) }
        return number
    }
    private static func appendUpdatedAt(_ row: [String: Any], to note: inout String) {
        guard let milliseconds = row["updatedAt"] as? Double else { return }
        let text = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: milliseconds / 1000))
        note += (note.isEmpty ? "" : "\n") + "旧版修改时间：" + text
    }
    private static func requiredString(_ object: [String: Any], _ key: String) throws -> String {
        guard let value = object[key] as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw VaultError.invalidArchive("旧版备份缺少有效的 " + key) }
        return value
    }
    private static func optionalString(_ object: [String: Any], _ key: String, fallback: String = "") throws -> String {
        guard let raw = object[key] else { return fallback }
        guard let value = raw as? String else { throw VaultError.invalidArchive("旧版备份字段格式不正确：" + key) }
        return value
    }
}
