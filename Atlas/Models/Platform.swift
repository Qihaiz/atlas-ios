import SwiftUI

// MARK: - 登录方式

enum LoginMethod: String, Codable, CaseIterable, Identifiable {
    case password
    case google
    case apple
    case wechat
    case sms
    case passkey
    case none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .password: return "密码"
        case .google: return "Google 登录"
        case .apple: return "Apple 登录"
        case .wechat: return "微信登录"
        case .sms: return "短信验证码"
        case .passkey: return "Passkey"
        case .none: return "无"
        }
    }

    var short: String {
        switch self {
        case .password: return "密码"
        case .google: return "Google"
        case .apple: return "Apple"
        case .wechat: return "微信"
        case .sms: return "短信"
        case .passkey: return "Passkey"
        case .none: return "—"
        }
    }

    var symbol: String {
        switch self {
        case .password: return "key.fill"
        case .google: return "g.circle.fill"
        case .apple: return "apple.logo"
        case .wechat: return "message.fill"
        case .sms: return "iphone"
        case .passkey: return "person.badge.key.fill"
        case .none: return "minus"
        }
    }
}

// MARK: - 平台

struct Platform: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var domain: String = ""
    var category: String = "其他"
    var hex: UInt32 = 0x8E8E93
    var note: String = ""
    var createdAt: Date = Date()

    var color: Color { Color(hex: hex) }

    init(
        id: UUID = UUID(),
        name: String,
        domain: String = "",
        category: String = "其他",
        hex: UInt32 = 0x8E8E93,
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.domain = domain
        self.category = category
        self.hex = hex
        self.note = note
        self.createdAt = createdAt
    }

    init(from preset: PlatformPreset) {
        self.init(
            name: preset.name,
            domain: preset.domain,
            category: preset.category,
            hex: preset.hex
        )
    }
}

// MARK: - 账户

struct Account: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var platformID: UUID
    var username: String = ""
    var identityIDs: [UUID] = []
    var loginMethod: LoginMethod = .password
    var totpIn: String = ""
    var recoveryIn: String = ""
    var credIn: String = ""
    var credVault: CredentialVault?
    var credItem: String?
    var secret: String?
    var note: String = ""
    var status: EntityStatus = .active
    var registeredAt: Date?
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        platformID: UUID,
        username: String = "",
        identityIDs: [UUID] = [],
        loginMethod: LoginMethod = .password,
        totpIn: String = "",
        recoveryIn: String = "",
        credIn: String = "",
        credVault: CredentialVault? = nil,
        credItem: String? = nil,
        secret: String? = nil,
        note: String = "",
        status: EntityStatus = .active,
        registeredAt: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.platformID = platformID
        self.username = username
        self.identityIDs = identityIDs
        self.loginMethod = loginMethod
        self.totpIn = totpIn
        self.recoveryIn = recoveryIn
        self.credIn = credIn
        self.credVault = credVault
        self.credItem = credItem
        self.secret = secret
        self.note = note
        self.status = status
        self.registeredAt = registeredAt
        self.createdAt = createdAt
    }
}

// MARK: - 四层节点

enum GraphNode: Identifiable {
    case identity(Identity)
    case account(Account)
    case platform(Platform)
    case asset(Entity)

    var id: String {
        switch self {
        case .identity(let value): return "id-" + value.id.uuidString
        case .account(let value): return "ac-" + value.id.uuidString
        case .platform(let value): return "pf-" + value.id.uuidString
        case .asset(let value): return "as-" + value.id.uuidString
        }
    }

    var layer: Int {
        switch self {
        case .identity: return 0
        case .account: return 1
        case .platform: return 2
        case .asset: return 3
        }
    }

    var layerName: String {
        switch self {
        case .identity: return "联系方式"
        case .account: return "账户"
        case .platform: return "平台"
        case .asset: return "资产"
        }
    }

    var layerColor: Color {
        switch self {
        case .identity: return AtlasColor.tint
        case .account: return Color(hex: 0x30D158)
        case .platform: return Color(hex: 0xFF9F0A)
        case .asset: return Color(hex: 0xBF5AF2)
        }
    }
}

// MARK: - 凭据保存位置

enum CredentialVault: String, Codable, CaseIterable, Identifiable {
    case onePassword
    case bitwarden
    case keychain
    case paper
    case none
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onePassword: return "1Password"
        case .bitwarden: return "Bitwarden"
        case .keychain: return "iCloud 钥匙串"
        case .paper: return "纸质记录"
        case .none: return "Atlas 加密保险库"
        case .other: return "其他"
        }
    }

    /// 选「不记录」时，改成本地保存密码
    var storesSecret: Bool { self == .none }
}
