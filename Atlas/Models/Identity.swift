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
    let id = UUID()
    let name: String
    let hex: UInt32

    var color: Color { Color(hex: hex) }
}

struct Identity: Identifiable, Hashable {
    let id = UUID()
    let kind: IdentityKind
    let value: String
    let label: String
    let skin: AtlasSkin
    let note: String
    let linked: [LinkedApp]
}

extension Identity {
    static let samples: [Identity] = [
        Identity(
            kind: .email,
            value: "me@gmail.com",
            label: "主力邮箱",
            skin: .deepSea,
            note: "已开两步验证",
            linked: [
                LinkedApp(name: "GitHub", hex: 0x6E40C9),
                LinkedApp(name: "Claude", hex: 0xD97757),
                LinkedApp(name: "ChatGPT", hex: 0x10A37F),
                LinkedApp(name: "Notion", hex: 0x6B6B6B),
                LinkedApp(name: "Vercel", hex: 0x555555),
                LinkedApp(name: "Figma", hex: 0xA259FF)
            ]
        ),
        Identity(
            kind: .email,
            value: "dev@outlook.com",
            label: "开发专用",
            skin: .aurora,
            note: "只收验证码",
            linked: [
                LinkedApp(name: "Cloudflare", hex: 0xF38020),
                LinkedApp(name: "Hugging Face", hex: 0xFFB000),
                LinkedApp(name: "npm", hex: 0xCB3837)
            ]
        ),
        Identity(
            kind: .phone,
            value: "+86 138 0000 1234",
            label: "主力手机号",
            skin: .lime,
            note: "中国移动 · 已实名",
            linked: [
                LinkedApp(name: "微信", hex: 0x07C160),
                LinkedApp(name: "支付宝", hex: 0x1677FF),
                LinkedApp(name: "Binance", hex: 0xF0B90B),
                LinkedApp(name: "AWS", hex: 0xFF9900)
            ]
        )
    ]
}
