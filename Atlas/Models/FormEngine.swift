import Foundation

/// 一个"会被自动推导"的字段。
/// 规则：自动值永远来自推导；用户改过就锁定；可以一键恢复自动。
struct AutoField: Equatable {
    var auto: String = ""
    var locked: String?
    var isManual: Bool { locked != nil }

    var value: String { locked ?? auto }

    init(auto: String = "", locked: String? = nil) {
        self.auto = auto
        self.locked = locked
    }

    /// 推导出新值（不覆盖锁定）
    mutating func derive(_ newValue: String) {
        auto = newValue
    }

    /// 用户手动编辑
    mutating func edit(_ newValue: String) {
        let trimmed = newValue.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            locked = nil
        } else {
            locked = trimmed == auto ? nil : trimmed
        }
    }

    mutating func reset() {
        locked = nil
    }
}

/// 输入规范化：入库前统一格式，显示层不再依赖手写样例
enum InputFormat {
    static func validIdentity(_ raw: String, kind: IdentityKind) -> Bool {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .email:
            return text.range(of: #"^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$"#, options: .regularExpression) != nil
        case .phone:
            return text.range(of: #"^\+?[0-9][0-9 ()-]*$"#, options: .regularExpression) != nil && (7...15).contains(digits(text).count)
        }
    }
    static func validAmount(_ raw: String) -> Bool {
        if raw.isEmpty { return true }
        guard raw.range(of: #"^[0-9]+(?:\.[0-9]{1,8})?$"#, options: .regularExpression) != nil,
              let n = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")) else { return false }
        return n >= 0 && n <= 1_000_000_000
    }


    // MARK: 邮箱

    static func email(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .lowercased()
    }

    // MARK: 手机号

    /// 只保留数字
    static func digits(_ raw: String) -> String {
        raw.filter(\.isNumber)
    }

    /// 显示用：138 0000 1234
    static func phoneDisplay(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        var body = digits(raw)
        var prefix = ""

        if trimmed.hasPrefix("+") {
            // 境外号：+CC 保留
            if trimmed.hasPrefix("+86"), body.count == 13 {
                prefix = "+86"; body = String(body.dropFirst(2))
            } else if let match = trimmed.range(of: "^\\+\\d{1,3}(?=\\s|[-(])", options: .regularExpression) {
                prefix = String(trimmed[match])
                body = String(digits(String(trimmed[match.upperBound...])))
            }
        } else if body.hasPrefix("86"), body.count == 13 {
            prefix = "+86"
            body = String(body.dropFirst(2))
        } else if body.count == 11 {
            prefix = "+86"
        }

        if prefix == "+86", body.count >= 3 {
            let a = String(body.prefix(3))
            let rest = body.dropFirst(3)
            var chunks: [String] = []
            var buffer = ""
            for ch in rest {
                buffer.append(ch)
                if buffer.count == 4 {
                    chunks.append(buffer)
                    buffer = ""
                }
            }
            if !buffer.isEmpty { chunks.append(buffer) }
            return "+86 " + a + (chunks.isEmpty ? "" : " " + chunks.joined(separator: " "))
        }

        if !prefix.isEmpty {
            return prefix + " " + body
        }
        return trimmed.hasPrefix("+") ? "+" + body : body
    }

    /// 入库用：+86 138 0000 1234（统一带国家码与分组）
    static func phoneStored(_ raw: String) -> String {
        phoneDisplay(raw)
    }

    // MARK: 域名

    static func domain(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespaces)
            .lowercased()
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .replacingOccurrences(of: "www.", with: "")
            .split(separator: "/").first.map(String.init) ?? ""
    }
}

/// 连续添加：保存后不退出，而是问「继续吗」
enum SaveOutcome {
    case done
    case addedAnother
}
