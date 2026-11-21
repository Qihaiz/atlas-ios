import Foundation
import LocalAuthentication

/// Face ID / 设备密码验证：看已保存的密码前必须先过这一关
enum Biometrics {
    static func authenticate(_ reason: String = "查看保存的密码") async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // 设备没有任何解锁方式时不要卡死用户
            return true
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            return false
        }
    }
}
