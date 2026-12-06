import Foundation
import LocalAuthentication

enum DeviceAuthenticationResult: Equatable {
    case authorized
    case cancelled
    case failed(String)
}

/// Always ask the device owner; absence of a passcode never grants access.
@MainActor
enum Biometrics {
    static func authenticate(_ reason: String = "查看保存的密码") async -> Bool {
        await evaluate(reason) == .authorized
    }

    static func evaluate(_ reason: String) async -> DeviceAuthenticationResult {
        let context = LAContext()
        context.localizedCancelTitle = "取消"
        context.touchIDAuthenticationAllowableReuseDuration = 0
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            if error?.code == LAError.passcodeNotSet.rawValue {
                return .failed("请先在系统设置中设置设备密码，再使用密码查看、备份和恢复。")
            }
            return .failed("设备身份验证暂不可用，请稍后重试。")
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
                ? .authorized : .failed("身份验证未通过，请重试。")
        } catch let error as LAError {
            if [.userCancel, .appCancel, .systemCancel].contains(error.code) { return .cancelled }
            return .failed("身份验证未通过，可使用设备密码后重试。")
        } catch {
            return .failed("身份验证未完成，请重试。")
        }
    }
}
