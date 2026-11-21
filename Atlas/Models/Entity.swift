import SwiftUI

// MARK: - 实体类型

enum EntityKind: String, Codable, CaseIterable, Identifiable {
    case card
    case server
    case subscription
    case cloudAccount
    case domain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .card: return "卡片"
        case .server: return "服务器"
        case .subscription: return "订阅"
        case .cloudAccount: return "云账户"
        case .domain: return "域名"
        }
    }

    var symbol: String {
        switch self {
        case .card: return "creditcard.fill"
        case .server: return "server.rack"
        case .subscription: return "arrow.triangle.2.circlepath"
        case .cloudAccount: return "cloud.fill"
        case .domain: return "globe.asia.australia.fill"
        }
    }

    var hex: UInt32 {
        switch self {
        case .card: return 0xFF9F0A
        case .server: return 0xFF9900
        case .subscription: return 0xD97757
        case .cloudAccount: return 0x5E9CFF
        case .domain: return 0x30D158
        }
    }

    var color: Color { Color(hex: hex) }

    var hasExpiry: Bool {
        switch self {
        case .card, .server, .subscription, .domain: return true
        case .cloudAccount: return false
        }
    }

    var expiryLabel: String {
        switch self {
        case .card: return "有效期"
        case .server: return "到期日"
        case .subscription: return "下次扣款"
        case .domain: return "到期日"
        case .cloudAccount: return "创建日期"
        }
    }
}

/// 「新增」里能选的类型：邮箱 / 手机号 也在其中
enum NewKind: String, CaseIterable, Identifiable {
    case email
    case phone
    case card
    case server
    case subscription
    case cloudAccount
    case domain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .email: return "邮箱"
        case .phone: return "手机号"
        default: return entityKind?.title ?? ""
        }
    }

    var symbol: String {
        switch self {
        case .email: return "envelope.fill"
        case .phone: return "simcard.fill"
        default: return entityKind?.symbol ?? "square"
        }
    }

    var hex: UInt32 {
        switch self {
        case .email: return 0x0A84FF
        case .phone: return 0x30D158
        default: return entityKind?.hex ?? 0x8E8E93
        }
    }

    var entityKind: EntityKind? {
        switch self {
        case .email, .phone: return nil
        case .card: return .card
        case .server: return .server
        case .subscription: return .subscription
        case .cloudAccount: return .cloudAccount
        case .domain: return .domain
        }
    }
}

// MARK: - 节点（服务器的子项）

struct ProxyNode: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var protocolName: String = "vless"
    var port: String = ""
    var note: String = ""

    static let protocols = ["vless", "vmess", "trojan", "hysteria2", "shadowsocks", "wireguard"]
}

// MARK: - 实体

enum EntityStatus: String, Codable, CaseIterable, Identifiable {
    case active
    case idle
    case frozen
    case closed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: return "在用"
        case .idle: return "闲置"
        case .frozen: return "冻结"
        case .closed: return "已注销"
        }
    }
}

struct Entity: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var kind: EntityKind
    var name: String = ""
    var note: String = ""
    var createdAt: Date = Date()
    var status: EntityStatus = .active

    // 通用
    var expiry: Date?
    var expiryEnabled: Bool = false

    // 卡片 / 服务器 / 域名 / 云账户
    var platform: String = ""      // 发卡平台 / 云厂商 / 注册商
    var brand: String = ""         // 卡组织 / 实例类型
    var last4: String = ""
    var spec: String = ""          // 配置
    var region: String = ""        // "🇯🇵 东京"

    // 订阅
    var amount: String = ""
    var currency: String = "USD"
    var cycle: String = "每月"
    var autoRenew: Bool = true
    var serviceName: String = ""
    var cardEntityID: UUID?

    // 服务器 / 云账户
    var accountIdentityID: UUID?
    var cloudAccountID: UUID?

    // 服务器节点
    var nodes: [ProxyNode] = []

    init(kind: EntityKind) {
        self.kind = kind
        self.expiryEnabled = kind.hasExpiry
    }

    // MARK: 展示

    var subtitle: String {
        switch kind {
        case .card:
            var parts: [String] = []
            if !platform.isEmpty { parts.append(platform) }
            if !brand.isEmpty, !last4.isEmpty { parts.append("\(brand) \(last4)") }
            else if !last4.isEmpty { parts.append("•••• \(last4)") }
            return parts.joined(separator: " · ")
        case .server:
            var parts: [String] = []
            if !region.isEmpty { parts.append(region) }
            if !brand.isEmpty { parts.append(brand) }
            if !spec.isEmpty { parts.append(spec) }
            return parts.joined(separator: " · ")
        case .subscription:
            var parts: [String] = []
            if !amount.isEmpty { parts.append("\(currency) \(amount) / \(cycle)") }
            if !serviceName.isEmpty { parts.append(serviceName) }
            return parts.joined(separator: " · ")
        case .cloudAccount:
            return [platform, region].filter { !$0.isEmpty }.joined(separator: " · ")
        case .domain:
            return [platform, region].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    var expiryState: ExpiryState {
        ExpiryState(date: expiryEnabled ? expiry : nil)
    }
}

// MARK: - 到期状态

enum ExpiryState {
    case none
    case healthy(days: Int)
    case soon(days: Int)
    case urgent(days: Int)
    case overdue(days: Int)

    init(date: Date?) {
        guard let date else { self = .none; return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let target = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: today, to: target).day ?? 0
        if days < 0 { self = .overdue(days: -days) }
        else if days <= 7 { self = .urgent(days: days) }
        else if days <= 30 { self = .soon(days: days) }
        else { self = .healthy(days: days) }
    }

    var isWarning: Bool {
        switch self {
        case .soon, .urgent, .overdue: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .none: return ""
        case .healthy(let d): return "\(d) 天"
        case .soon(let d): return "还有 \(d) 天"
        case .urgent(let d): return d == 0 ? "今天" : "还有 \(d) 天"
        case .overdue(let d): return "已过期 \(d) 天"
        }
    }

    var shortTitle: String {
        switch self {
        case .overdue(let d): return "过期 \(d) 天"
        case .urgent(let d): return d == 0 ? "今天" : "\(d) 天"
        case .soon(let d): return "\(d) 天"
        case .healthy(let d): return "\(d) 天"
        case .none: return ""
        }
    }

    var color: Color {
        switch self {
        case .none, .healthy: return AtlasColor.secondary
        case .soon: return Color(hex: 0xFFD60A)
        case .urgent: return Color(hex: 0xFF9F0A)
        case .overdue: return Color(hex: 0xFF453A)
        }
    }
}

// MARK: - 区域

struct RegionOption: Identifiable, Hashable {
    var id: String { name }
    let flag: String
    let name: String

    var label: String { flag + " " + name }

    static let all: [RegionOption] = [
        RegionOption(flag: "🇭🇰", name: "香港"),
        RegionOption(flag: "🇹🇼", name: "台北"),
        RegionOption(flag: "🇯🇵", name: "东京"),
        RegionOption(flag: "🇯🇵", name: "大阪"),
        RegionOption(flag: "🇰🇷", name: "首尔"),
        RegionOption(flag: "🇸🇬", name: "新加坡"),
        RegionOption(flag: "🇲🇾", name: "吉隆坡"),
        RegionOption(flag: "🇹🇭", name: "曼谷"),
        RegionOption(flag: "🇻🇳", name: "河内"),
        RegionOption(flag: "🇮🇩", name: "雅加达"),
        RegionOption(flag: "🇮🇳", name: "孟买"),
        RegionOption(flag: "🇦🇺", name: "悉尼"),
        RegionOption(flag: "🇺🇸", name: "洛杉矶"),
        RegionOption(flag: "🇺🇸", name: "圣何塞"),
        RegionOption(flag: "🇺🇸", name: "西雅图"),
        RegionOption(flag: "🇺🇸", name: "纽约"),
        RegionOption(flag: "🇺🇸", name: "达拉斯"),
        RegionOption(flag: "🇨🇦", name: "多伦多"),
        RegionOption(flag: "🇬🇧", name: "伦敦"),
        RegionOption(flag: "🇩🇪", name: "法兰克福"),
        RegionOption(flag: "🇳🇱", name: "阿姆斯特丹"),
        RegionOption(flag: "🇫🇷", name: "巴黎"),
        RegionOption(flag: "🇨🇭", name: "苏黎世"),
        RegionOption(flag: "🇸🇪", name: "斯德哥尔摩"),
        RegionOption(flag: "🇷🇺", name: "莫斯科"),
        RegionOption(flag: "🇧🇷", name: "圣保罗"),
        RegionOption(flag: "🇦🇪", name: "迪拜"),
        RegionOption(flag: "🇿🇦", name: "约翰内斯堡")
    ]
}

