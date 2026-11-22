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
    var createdAt: Date?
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

