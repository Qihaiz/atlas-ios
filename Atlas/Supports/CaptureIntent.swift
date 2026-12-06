import AppIntents
import Combine
import UIKit

@MainActor
final class CaptureRouter: ObservableObject {
    static let shared = CaptureRouter()
    @Published var isPresented = false
    private var pending = false
    private var delivery: Task<Void, Never>?

    func request() {
        guard !isPresented else { return }
        pending = true
        resume()
    }

    /// Coalesce repeated system requests. Existing sheets and unsaved edits keep control.
    func resume() {
        guard pending, delivery == nil else { return }
        delivery = Task { [weak self] in
            defer { self?.delivery = nil }
            while let self, self.pending, !Task.isCancelled {
                let state = UIApplication.shared.applicationState
                if state == .background { return }
                if state == .active,
                   let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                    .flatMap(\.windows).first(where: \.isKeyWindow),
                   let root = window.rootViewController, root.presentedViewController == nil,
                   !root.isBeingDismissed, !root.isBeingPresented {
                    self.pending = false
                    self.isPresented = true
                    return
                }
                do { try await Task.sleep(nanoseconds: 300_000_000) } catch { return }
            }
        }
    }
}

/// Opens the ordinary protected editor; it never reads, returns or writes private records itself.
struct QuickCaptureIntent: AppIntent {
    static var title: LocalizedStringResource = "在 Atlas 中添加记录"
    static var description = IntentDescription("打开 Atlas 的添加入口，记录账户、资产或随手记。")
    static var openAppWhenRun: Bool = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @MainActor
    func perform() async throws -> some IntentResult {
        CaptureRouter.shared.request()
        return .result()
    }
}

struct AtlasShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: QuickCaptureIntent(), phrases: ["在 \(.applicationName) 中添加记录"], shortTitle: "添加记录", systemImageName: "plus.circle.fill")
    }
}
