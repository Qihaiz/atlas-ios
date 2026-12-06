import SwiftUI
import UIKit

/// A short-lived permit for one user-requested operation, never a global unlocked state.
/// Awaited work must recheck the permit immediately before publishing or writing its result.
@MainActor
final class SensitiveActionAuthorizer: ObservableObject {
    struct Permit {
        fileprivate let generation: UUID
    }

    @Published private(set) var busy = false
    @Published private(set) var failureMessage: String?
    private var generation = UUID()
    private var authenticate: (String) async -> DeviceAuthenticationResult = Biometrics.evaluate
    private var foreground: () -> Bool = { UIApplication.shared.applicationState != .background }

    init() {}

    #if DEBUG
    /// Unit-test injection is not present in Release builds or launch arguments.
    init(authenticate: @escaping (String) async -> DeviceAuthenticationResult,
         foreground: @escaping () -> Bool = { true }) {
        self.authenticate = authenticate
        self.foreground = foreground
    }
    #endif

    func authorize(_ reason: String) async -> Permit? {
        guard !busy, foreground() else {
            failureMessage = "请回到 Atlas 后再试。"
            return nil
        }
        busy = true
        failureMessage = nil
        generation = UUID()
        let requested = generation
        defer { busy = false }
        let result = await authenticate(reason)
        guard requested == generation, foreground() else {
            failureMessage = "操作已取消，请重新验证。"
            return nil
        }
        switch result {
        case .authorized: return Permit(generation: requested)
        case .cancelled: failureMessage = "已取消身份验证，未执行操作。"
        case .failed(let message): failureMessage = message
        }
        return nil
    }

    func isValid(_ permit: Permit) -> Bool {
        permit.generation == generation && foreground()
    }

    func invalidate() {
        generation = UUID()
    }
}
