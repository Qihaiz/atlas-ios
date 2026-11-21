import SwiftUI

enum IdentityKind: String, CaseIterable, Identifiable {
    case email
    case phone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .email: return "邮箱"
        case .phone: return "手机号"
        }
    }

    var symbol: String {
        switch self {
        case .email: return "envelope.fill"
        case .phone: return "simcard.fill"
        }
    }
}

struct LinkedApp: Identifiable, Hashable {
    let id: UUID
    var name: String
    var domain: String
    var hex: UInt32
    var category: String
    var handle: String
    var note: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        domain: String = "",
        hex: UInt32,
        category: String = "其他",
        handle: String = "",
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.domain = domain
        self.hex = hex
        self.category = category
        self.handle = handle
        self.note = note
        self.createdAt = createdAt
    }

    var color: Color { Color(hex: hex) }

    init(from preset: AppPreset) {
        self.init(
            name: preset.name,
            domain: preset.domain,
            hex: preset.hex,
            category: preset.category
        )
    }
}

struct Identity: Identifiable, Hashable {
    let id: UUID
    var kind: IdentityKind
    var value: String
    var label: String
    var skin: AtlasSkin
    var note: String
    var linked: [LinkedApp]

    init(
        id: UUID = UUID(),
        kind: IdentityKind,
        value: String,
        label: String,
        skin: AtlasSkin,
        note: String = "",
        linked: [LinkedApp] = []
    ) {
        self.id = id
        self.kind = kind
        self.value = value
        self.label = label
        self.skin = skin
        self.note = note
        self.linked = linked
    }
}

/// 站点分类（对应 app.js CATS）
enum AppCategory {
    static let all = ["社交", "购物", "支付金融", "开发", "AI", "娱乐", "游戏", "出行", "工具", "加密", "其他"]
}

/// 卡片 / 服务器 / 订阅 等非账号类实体（v0.1 用统一结构承载）
struct EntityRecord: Identifiable, Hashable {
    let id: UUID
    var group: String
    var title: String
    var subtitle: String
    var hex: UInt32
    var symbol: String
    var note: String

    init(
        id: UUID = UUID(),
        group: String,
        title: String,
        subtitle: String = "",
        hex: UInt32,
        symbol: String,
        note: String = ""
    ) {
        self.id = id
        self.group = group
        self.title = title
        self.subtitle = subtitle
        self.hex = hex
        self.symbol = symbol
        self.note = note
    }

    var color: Color { Color(hex: hex) }
}

// MARK: - 示例数据（v0.1 内存态）

extension Identity {
    static func samples() -> [Identity] {
        [
            Identity(
                kind: .email,
                value: "me@gmail.com",
                label: "主力邮箱",
                skin: .deepSea,
                note: "已开两步验证",
                linked: [
                    LinkedApp.preset("GitHub"),
                    LinkedApp.preset("Claude"),
                    LinkedApp.preset("ChatGPT"),
                    LinkedApp.preset("Notion"),
                    LinkedApp.preset("Vercel"),
                    LinkedApp.preset("Figma")
                ]
            ),
            Identity(
                kind: .email,
                value: "dev@outlook.com",
                label: "开发专用",
                skin: .aurora,
                note: "只收验证码",
                linked: [
                    LinkedApp.preset("Cloudflare"),
                    LinkedApp.preset("Hugging Face"),
                    LinkedApp.preset("npm")
                ]
            ),
            Identity(
                kind: .phone,
                value: "+86 138 0000 1234",
                label: "主力手机号",
                skin: .lime,
                note: "中国移动 · 已实名",
                linked: [
                    LinkedApp.preset("微信"),
                    LinkedApp.preset("支付宝"),
                    LinkedApp.preset("Binance"),
                    LinkedApp.preset("Telegram")
                ]
            )
        ]
    }
}

extension EntityRecord {
    static func samples() -> [EntityRecord] {
        [
            EntityRecord(
                group: "卡片",
                title: "OneKey · 4321",
                subtitle: "Visa 虚拟卡 · 2028/09",
                hex: 0xFF9F0A,
                symbol: "creditcard.fill",
                note: "扣 Claude / ChatGPT 订阅"
            ),
            EntityRecord(
                group: "服务器",
                title: "Lightsail 东京",
                subtitle: "AWS · Linux/2GB · 节点 A",
                hex: 0xFF9900,
                symbol: "server.rack",
                note: "注册邮箱 me@gmail.com"
            ),
            EntityRecord(
                group: "服务器",
                title: "Lightsail 新加坡",
                subtitle: "AWS · Linux/1GB · 节点 B",
                hex: 0xFF9900,
                symbol: "server.rack",
                note: "注册邮箱 me@gmail.com"
            ),
            EntityRecord(
                group: "服务器",
                title: "Lightsail 首尔",
                subtitle: "AWS · Linux/2GB · 节点 C",
                hex: 0xFF9900,
                symbol: "server.rack",
                note: "注册邮箱 dev@outlook.com"
            ),
            EntityRecord(
                group: "订阅",
                title: "Claude Pro",
                subtitle: "USD 20 / 月 · 下次 12/03",
                hex: 0xD97757,
                symbol: "arrow.triangle.2.circlepath",
                note: "扣款卡 OneKey 4321"
            )
        ]
    }
}

extension LinkedApp {
    /// 安全取预设：找不到时退化成灰色占位，不崩。
    static func preset(_ name: String) -> LinkedApp {
        if let preset = AppPreset.all.first(where: { $0.name == name }) {
            return LinkedApp(from: preset)
        }
        return LinkedApp(name: name, hex: 0x8E8E93)
    }
}

