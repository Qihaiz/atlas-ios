import SwiftUI

enum IdentityKind: String, Codable, CaseIterable, Identifiable {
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

struct LinkedApp: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var domain: String = ""
    var hex: UInt32
    var category: String = "其他"
    var handle: String = ""
    var note: String = ""
    var createdAt: Date = Date()

    var color: Color { Color(hex: hex) }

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

    init(from preset: AppPreset) {
        self.init(
            name: preset.name,
            domain: preset.domain,
            hex: preset.hex,
            category: preset.category
        )
    }

    static func preset(_ name: String) -> LinkedApp {
        if let preset = AppPreset.all.first(where: { $0.name == name }) {
            return LinkedApp(from: preset)
        }
        return LinkedApp(name: name, hex: 0x8E8E93)
    }
}

struct Identity: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var kind: IdentityKind
    var value: String
    var label: String
    var skin: AtlasSkin
    var note: String = ""
    var linked: [LinkedApp] = []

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

// MARK: - 示例数据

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
                    .preset("GitHub"), .preset("Claude"), .preset("ChatGPT"),
                    .preset("Notion"), .preset("Vercel"), .preset("Figma")
                ]
            ),
            Identity(
                kind: .email,
                value: "dev@outlook.com",
                label: "开发专用",
                skin: .aurora,
                note: "只收验证码",
                linked: [.preset("Cloudflare"), .preset("Hugging Face"), .preset("npm")]
            ),
            Identity(
                kind: .phone,
                value: "+86 138 0000 1234",
                label: "主力手机号",
                skin: .lime,
                note: "中国移动 · 已实名",
                linked: [.preset("微信"), .preset("支付宝"), .preset("Binance"), .preset("Telegram")]
            )
        ]
    }
}

extension Entity {
    static func samples() -> [Entity] {
        var card = Entity(kind: .card)
        card.name = "OneKey · 4321"
        card.platform = "OneKey Card"
        card.brand = "Visa"
        card.last4 = "4321"
        card.expiry = Calendar.current.date(byAdding: .year, value: 2, to: Date())
        card.note = "扣 Claude / ChatGPT 订阅"

        var cloud = Entity(kind: .cloudAccount)
        cloud.name = "AWS"
        cloud.platform = "Amazon Web Services"
        cloud.region = "🇯🇵 东京"

        var server = Entity(kind: .server)
        server.name = "Lightsail 东京"
        server.brand = "Lightsail"
        server.spec = "Linux/2GB"
        server.region = "🇯🇵 东京"
        server.expiry = Calendar.current.date(byAdding: .day, value: 12, to: Date())
        server.amount = "5"
        server.cloudAccountID = cloud.id
        var node = ProxyNode()
        node.protocolName = "vless"
        node.port = "443"
        node.note = "主节点"
        server.nodes = [node]

        var server2 = Entity(kind: .server)
        server2.name = "Lightsail 新加坡"
        server2.brand = "Lightsail"
        server2.spec = "Linux/1GB"
        server2.region = "🇸🇬 新加坡"
        server2.expiry = Calendar.current.date(byAdding: .day, value: 96, to: Date())
        server2.amount = "3.5"
        server2.cloudAccountID = cloud.id
        var node2 = ProxyNode()
        node2.protocolName = "trojan"
        node2.port = "8443"
        server2.nodes = [node2]

        var sub = Entity(kind: .subscription)
        sub.name = "Claude Pro"
        sub.serviceName = "Claude"
        sub.amount = "20"
        sub.currency = "USD"
        sub.cycle = "每月"
        sub.expiry = Calendar.current.date(byAdding: .day, value: 4, to: Date())
        sub.autoRenew = true
        sub.cardEntityID = card.id

        var sub2 = Entity(kind: .subscription)
        sub2.name = "ChatGPT Plus"
        sub2.serviceName = "ChatGPT"
        sub2.amount = "20"
        sub2.currency = "USD"
        sub2.cycle = "每月"
        sub2.expiry = Calendar.current.date(byAdding: .day, value: -3, to: Date())
        sub2.autoRenew = false
        sub2.cardEntityID = card.id

        var domain = Entity(kind: .domain)
        domain.name = "example.com"
        domain.platform = "Cloudflare"
        domain.expiry = Calendar.current.date(byAdding: .day, value: 210, to: Date())
        domain.autoRenew = true

        return [card, cloud, server, server2, sub, sub2, domain]
    }
}
