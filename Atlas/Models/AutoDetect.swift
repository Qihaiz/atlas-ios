import Foundation

/// 少输入的关键：能从已有信息推出来的，就别让人再填一遍。
enum AutoDetect {

    // MARK: 邮箱服务商

    static func emailProvider(_ value: String) -> String? {
        guard let at = value.firstIndex(of: "@") else { return nil }
        let domain = String(value[value.index(after: at)...]).lowercased()
        let table: [String: String] = [
            "gmail.com": "Gmail",
            "googlemail.com": "Gmail",
            "outlook.com": "Outlook",
            "hotmail.com": "Outlook",
            "live.com": "Outlook",
            "qq.com": "QQ 邮箱",
            "foxmail.com": "QQ 邮箱",
            "163.com": "网易邮箱",
            "126.com": "网易邮箱",
            "yeah.net": "网易邮箱",
            "icloud.com": "iCloud",
            "me.com": "iCloud",
            "proton.me": "Proton",
            "protonmail.com": "Proton",
            "yahoo.com": "Yahoo",
            "yandex.com": "Yandex",
            "zoho.com": "Zoho",
            "fastmail.com": "Fastmail",
            "aliyun.com": "阿里邮箱"
        ]
        if let hit = table[domain] { return hit }
        // 自建域名邮箱：取域名主体
        let parts = domain.split(separator: ".")
        if parts.count >= 2 { return String(parts[parts.count - 2]).capitalized + " 邮箱" }
        return nil
    }

    // MARK: 手机号运营商（国内）

    static func carrier(_ value: String) -> String? {
        let digits = value.filter(\.isNumber)
        let normalized: String
        if digits.hasPrefix("86"), digits.count == 13 {
            normalized = String(digits.dropFirst(2))
        } else {
            normalized = digits
        }
        guard normalized.count == 11, normalized.hasPrefix("1") else {
            if value.trimmingCharacters(in: .whitespaces).hasPrefix("+") {
                return "境外号码"
            }
            return nil
        }
        let p3 = String(normalized.prefix(3))
        let p4 = String(normalized.prefix(4))

        if p3 == "192" { return "中国广电" }
        if ["134", "135", "136", "137", "138", "139", "147", "148", "150", "151", "152", "157", "158", "159",
            "172", "178", "182", "183", "184", "187", "188", "195", "197", "198"].contains(p3) {
            return "中国移动"
        }
        if ["130", "131", "132", "145", "146", "155", "156", "166", "167", "171", "175", "176", "185", "186", "196"].contains(p3) {
            return "中国联通"
        }
        if ["133", "149", "153", "173", "177", "180", "181", "189", "190", "191", "193", "199"].contains(p3) || p4 == "1349" {
            return "中国电信"
        }
        return nil
    }

    /// 标签 → 服务商域名（用来取图标）
    static func providerDomain(label: String) -> String? {
        let key = label.lowercased()
        if key.contains("gmail") || key.contains("google") { return "gmail.com" }
        if key.contains("outlook") || key.contains("hotmail") { return "outlook.com" }
        if key.contains("qq") { return "qq.com" }
        if key.contains("网易") || key.contains("163") { return "mail.163.com" }
        if key.contains("icloud") { return "icloud.com" }
        if key.contains("proton") { return "proton.me" }
        if key.contains("yahoo") { return "mail.yahoo.com" }
        if key.contains("yandex") { return "yandex.com" }
        if key.contains("zoho") { return "zoho.com" }
        if key.contains("移动") { return "10086.cn" }
        if key.contains("联通") { return "10010.com" }
        if key.contains("电信") { return "189.cn" }
        return nil
    }

    // MARK: 平台

    /// 域名 → 预置平台
    static func platform(domain raw: String) -> PlatformPreset? {
        let domain = raw
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .replacingOccurrences(of: "www.", with: "")
            .split(separator: "/").first.map(String.init) ?? ""
        guard !domain.isEmpty else { return nil }
        return PlatformPreset.match(domain: domain)
    }

    /// 名称 → 预置平台
    static func platform(name: String) -> PlatformPreset? {
        PlatformPreset.match(name: name.trimmingCharacters(in: .whitespaces))
    }

    // MARK: 类型相关的候选值

    static func instanceTypes(platformName: String) -> [String] {
        let name = platformName.lowercased()
        if name.contains("aws") { return ["Lightsail", "EC2", "独立服务器"] }
        if name.contains("阿里云") { return ["轻量应用服务器", "ECS", "独立服务器"] }
        if name.contains("腾讯云") { return ["轻量应用服务器", "CVM", "独立服务器"] }
        if name.contains("vultr") || name.contains("linode") || name.contains("digitalocean")
            || name.contains("hetzner") || name.contains("oracle") {
            return ["VPS", "独立服务器"]
        }
        return ["Lightsail", "EC2", "轻量应用服务器", "VPS", "独立服务器", "NAS"]
    }

    static func currencyDefault(platformName: String) -> String {
        let name = platformName.lowercased()
        if name.contains("微信") || name.contains("支付宝") || name.contains("淘宝")
            || name.contains("京东") || name.contains("阿里") || name.contains("腾讯") {
            return "CNY"
        }
        if name.contains("binance") || name.contains("okx") || name.contains("bybit") { return "USD" }
        return "USD"
    }

    static func loginDefault(platformName: String) -> LoginMethod {
        let name = platformName.lowercased()
        if name.contains("google") || name.contains("youtube") || name.contains("gmail") {
            return .google
        }
        if name.contains("apple") || name.contains("icloud") { return .apple }
        if name.contains("微信") || name.contains("wechat") { return .wechat }
        return .password
    }

    /// 用户名占位：不同平台叫法不一样
    static func usernamePlaceholder(platformName: String) -> String {
        let name = platformName.lowercased()
        if name.contains("binance") || name.contains("okx") || name.contains("bybit") { return "UID / 邮箱" }
        if name.contains("aws") { return "账户 ID / 邮箱" }
        if name.contains("github") || name.contains("gitlab") { return "用户名" }
        if name.contains("微信") { return "微信号" }
        return "账号名 / UID / 邮箱"
    }
}

