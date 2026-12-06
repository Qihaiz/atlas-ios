import SwiftUI
import UIKit
import LocalAuthentication

struct AppLock: ViewModifier {
    @AppStorage("atlas.requireUnlock") private var enabled = false
    @Environment(\.scenePhase) private var phase
    @State private var unlocked = false
    @State private var busy = false
    @State private var failed = false
    func body(content: Content) -> some View {
        Group {
            if enabled && !unlocked {
                ZStack {
                    Color.black.ignoresSafeArea()
                    VStack(spacing: 18) {
                        Image(systemName: "lock.shield.fill").font(.system(size: 44)).foregroundStyle(AtlasColor.tint)
                        Text("Atlas 已锁定").font(.headline)
                        Button("解锁") { Task { await unlock() } }.buttonStyle(.borderedProminent).disabled(busy)
                        if failed { Text("需要设备密码或 Face ID，请重试。").font(.caption).foregroundStyle(.secondary) }
                    }
                }
                .task { if phase == .active { await unlock() } }
            } else { content }
        }
        .onChange(of: enabled) { _, new in unlocked = !new }
        .onChange(of: phase) { _, new in
            if new == .background && enabled { unlocked = false }
            if new == .active && enabled && !unlocked && !busy { Task { await unlock() } }
        }
    }
    @MainActor private func unlock() async {
        guard enabled, !busy else { return }
        busy = true
        let success = await Biometrics.authenticate("解锁 Atlas")
        busy = false
        unlocked = success && phase != .background
        failed = !unlocked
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
