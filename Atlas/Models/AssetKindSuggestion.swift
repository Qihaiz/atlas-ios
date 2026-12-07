import Foundation

/// Conservative, local hints for an unclassified draft. A hint never changes or saves a record.
/// Address support is deliberately limited to ASCII/Punycode DNS names, strict IPv4, and
/// ASCII HTTP(S) URLs (including valid percent-encoded paths). No DNS or ownership lookup occurs.
enum AssetKindSuggestion {
    static let maximumInputBytes = 256

    private struct WordRule {
        let kind: EntityKind
        let chinese: [String]
        let english: String
    }

    private static let wordRules: [WordRule] = [
        WordRule(kind: .card, chinese: ["银行卡", "信用卡", "借记卡", "储蓄卡"],
                 english: "(?<![a-z0-9_])(?:bank[ -]+card|credit[ -]+card|debit[ -]+card)(?![a-z0-9_])"),
        WordRule(kind: .server, chinese: ["服务器", "云主机", "虚拟主机"],
                 english: "(?<![a-z0-9_])(?:server|vps)(?![a-z0-9_])"),
        WordRule(kind: .subscription, chinese: ["订阅"],
                 english: "(?<![a-z0-9_])subscription(?![a-z0-9_])"),
        WordRule(kind: .domain, chinese: ["域名"],
                 english: "(?<![a-z0-9_])domain(?![a-z0-9_])")
    ]

    /// A bare name such as report.zip is ambiguous even when its suffix is also a real TLD.
    /// An explicit HTTP(S) URL is evaluated by its host instead of its path's extension.
    private static let fileExtensions: Set<String> = [
        "txt", "md", "json", "csv", "xml", "yaml", "yml", "toml", "ini", "conf", "log",
        "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx",
        "png", "jpg", "jpeg", "gif", "webp", "heic", "svg", "mp3", "mp4", "mov",
        "zip", "rar", "7z", "tar", "gz", "ipa", "apk", "app", "p12", "cer", "mobileprovision",
        "swift", "js", "py", "html", "css", "sql", "db", "sqlite", "exe"
    ]

    static func suggest(for input: String) -> EntityKind? {
        // Check the original input before trimming. Never classify a truncated prefix.
        guard input.utf8.prefix(maximumInputBytes + 1).count <= maximumInputBytes,
              !input.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else { return nil }
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.allSatisfy({ $0.isNumber }) else { return nil }
        let lower = name.lowercased()

        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return urlKind(name)
        }
        // A valid URL may contain @ in its path or query; only its authority forbids user info.
        // Outside that explicit URL grammar, contact-like input must not become a type hint.
        guard !name.contains("@") else { return nil }
        // Unsupported or incomplete addresses must not fall back to a word such as "server".
        if name.contains(where: { ":/\\?#%[]".contains($0) }) { return nil }
        if let suffix = lower.split(separator: ".", omittingEmptySubsequences: false).last,
           fileExtensions.contains(String(suffix)) { return nil }
        if name.contains(".") { return hostKind(name) }

        let matches = wordRules.filter { rule in
            rule.chinese.contains(where: { name.contains($0) })
                || lower.range(of: rule.english, options: .regularExpression) != nil
        }
        return matches.count == 1 ? matches[0].kind : nil
    }

    private static func urlKind(_ value: String) -> EntityKind? {
        let allowed = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~:/?#[]@!$&'()*+,;=%"
        guard value.utf8.allSatisfy({ $0 < 128 }),
              value.allSatisfy({ allowed.contains($0) }), validPercentEscapes(value),
              let separator = value.range(of: "://") else { return nil }
        let scheme = String(value[..<separator.lowerBound]).lowercased()
        guard scheme == "http" || scheme == "https" else { return nil }
        let authority = value[separator.upperBound...].prefix { !"/?#".contains($0) }
        let parts = authority.split(separator: ":", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), let first = parts.first, !first.isEmpty else { return nil }
        let host = String(first)
        guard let kind = hostKind(host) else { return nil }
        var expectedPort: Int?
        if parts.count == 2 {
            let port = parts[1]
            guard !port.isEmpty, port.utf8.count <= 5,
                  port.utf8.allSatisfy({ (48...57).contains($0) }),
                  let number = Int(port), (1...65_535).contains(number) else { return nil }
            expectedPort = number
        }
        guard let components = URLComponents(string: value),
              components.scheme?.lowercased() == scheme,
              components.user == nil, components.password == nil,
              components.host?.lowercased() == host.lowercased(),
              components.port == expectedPort, components.url != nil else { return nil }
        return kind
    }

    private static func hostKind(_ host: String) -> EntityKind? {
        guard !host.isEmpty, host.utf8.count <= 253, host.utf8.allSatisfy({ $0 < 128 }) else { return nil }
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        if host.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }) {
            guard parts.count == 4, parts.allSatisfy({ part in
                !part.isEmpty && part.count <= 3 && (part.count == 1 || part.first != "0")
                    && Int(part).map({ (0...255).contains($0) }) == true
            }) else { return nil }
            return .server
        }
        guard parts.count >= 2, parts.allSatisfy({ label in
            let bytes = Array(label.utf8)
            guard (1...63).contains(bytes.count), let first = bytes.first, let last = bytes.last,
                  asciiLetterOrDigit(first), asciiLetterOrDigit(last) else { return false }
            return bytes.allSatisfy { asciiLetterOrDigit($0) || $0 == 45 }
        }), let last = parts.last else { return nil }
        let suffix = last.lowercased()
        guard (suffix.utf8.count >= 2 && suffix.utf8.allSatisfy(asciiLetter))
                || (suffix.hasPrefix("xn--") && suffix.utf8.count > 4) else { return nil }
        return .domain
    }

    private static func asciiLetter(_ byte: UInt8) -> Bool {
        (65...90).contains(byte) || (97...122).contains(byte)
    }

    private static func asciiLetterOrDigit(_ byte: UInt8) -> Bool {
        asciiLetter(byte) || (48...57).contains(byte)
    }

    private static func validPercentEscapes(_ value: String) -> Bool {
        let bytes = Array(value.utf8)
        func hex(_ byte: UInt8) -> UInt8? {
            if (48...57).contains(byte) { return byte - 48 }
            if (65...70).contains(byte) { return byte - 55 }
            if (97...102).contains(byte) { return byte - 87 }
            return nil
        }
        var index = 0
        while index < bytes.count {
            if bytes[index] == 37 {
                guard index + 2 < bytes.count,
                      let high = hex(bytes[index + 1]), let low = hex(bytes[index + 2]) else { return false }
                let decoded = high * 16 + low
                guard decoded >= 32, decoded != 127 else { return false }
                index += 3
            } else { index += 1 }
        }
        return true
    }
}
