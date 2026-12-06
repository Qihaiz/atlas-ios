import SwiftUI
import UIKit
import LocalAuthentication

struct AppLock: ViewModifier {
    @AppStorage("atlas.requireUnlock") private var enabled = false
    @Environment(\.scenePhase) private var phase
    @State private var unlocked = false
    @State private var automaticUnlockPending = true
    @StateObject private var authorization = SensitiveActionAuthorizer()
    func body(content: Content) -> some View {
        Group {
            if enabled && !unlocked {
                ZStack {
                    Color.black.ignoresSafeArea()
                    VStack(spacing: 18) {
                        Image(systemName: "lock.shield.fill").font(.system(size: 44)).foregroundStyle(AtlasColor.tint)
                        Text("Atlas 已锁定").font(.headline)
                        Button("解锁") {
                            automaticUnlockPending = false
                            Task { await unlock() }
                        }.buttonStyle(.borderedProminent).disabled(authorization.busy)
                        if let failure = authorization.failureMessage {
                            Text(failure).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                    }
                }
                .task { await attemptAutomaticUnlock() }
            } else { content }
        }
        .onChange(of: enabled) { _, new in
            authorization.invalidate()
            unlocked = !new
            automaticUnlockPending = new
        }
        .onChange(of: phase) { _, new in
            if new == .background {
                authorization.invalidate()
                automaticUnlockPending = enabled
                if enabled { unlocked = false }
            }
            if new == .active { Task { await attemptAutomaticUnlock() } }
        }
        .onChange(of: authorization.busy) { _, busy in
            if !busy { Task { await attemptAutomaticUnlock() } }
        }
    }
    @MainActor private func attemptAutomaticUnlock() async {
        guard automaticUnlockPending, enabled, !unlocked, !authorization.busy, phase == .active else { return }
        // Consume before awaiting: LocalAuthentication itself causes inactive/active transitions.
        automaticUnlockPending = false
        await unlock()
    }
    @MainActor private func unlock() async {
        guard enabled, !authorization.busy, phase != .background else { return }
        guard let permit = await authorization.authorize("解锁 Atlas") else { return }
        unlocked = enabled && authorization.isValid(permit) && phase != .background
    }
}
extension View {
    func appLock() -> some View { modifier(AppLock()) }
}

// 使用窗口级不透明遮罩，覆盖已打开的 sheet 和任务切换器。
struct WindowPrivacyModifier: ViewModifier {
    private let tag = 481621
    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                    for window in scene.windows where window.isKeyWindow {
                        guard window.viewWithTag(tag) == nil else { continue }
                        let shield = UIView(frame: window.bounds)
                        shield.tag = tag
                        shield.backgroundColor = .black
                        shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                        window.addSubview(shield)
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                    for window in scene.windows { window.viewWithTag(tag)?.removeFromSuperview() }
                }
            }
    }
}
