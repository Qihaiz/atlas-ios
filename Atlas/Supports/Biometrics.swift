import Foundation
import LocalAuthentication

/// Face ID / 设备密码验证：看已保存的密码前必须先过这一关
enum Biometrics {
    static func authenticate(_ reason: String = "查看保存的密码") async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // 设备无解锁方式时不能视为认证成功。
            return false
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            return false
        }
    }
}
