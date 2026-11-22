import SwiftUI

/// 启动锁：可选，默认关。开启后冷启动 / 回前台要求 Face ID。
struct AppLock: ViewModifier {
    @AppStorage("atlas.requireUnlock") private var enabled = false
    @Environment(\.scenePhase) private var phase
    @State private var unlocked = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if enabled && !unlocked {
                    ZStack {
                        AtlasColor.bg.ignoresSafeArea()
                        VStack(spacing: 16) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 42, weight: .semibold))
                                .foregroundStyle(AtlasColor.tint)
                            Text("Atlas 已锁定")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AtlasColor.label)
                            Button {
                                Task {
                                    if await Biometrics.authenticate("解锁 Atlas") { unlocked = true }
                                }
                            } label: {
                                Text("解锁")
                                    .font(.system(size: 14, weight: .semibold))
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 9)
                            }
                            .atlasGlass(cornerRadius: 999, tint: AtlasColor.tint)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .task {
                guard enabled else { unlocked = true; return }
                if await Biometrics.authenticate("解锁 Atlas") { unlocked = true }
            }
            .onChange(of: phase) { _, newValue in
                if newValue == .background, enabled { unlocked = false }
            }
            .animation(AtlasMotion.quick, value: unlocked)
    }
}

extension View {
    func appLock() -> some View { modifier(AppLock()) }
}
