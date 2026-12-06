import SwiftUI
#if DEBUG
import CryptoKit
#endif

struct RootView: View {
    @StateObject private var store: Store

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") {
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            _store = StateObject(wrappedValue: Store(storage: VaultStorage(directory: directory, debugKey: SymmetricKey(size: .bits256)), automaticBackups: false))
            return
        }
        #endif
        _store = StateObject(wrappedValue: Store())
    }
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("atlas.mask") private var maskOn = false
    @AppStorage("atlas.onboarded") private var onboarded = false
    @State private var showGuide = false
    @AppStorage("atlas.onboardStarted") private var started = false
    @State private var undoTask: Task<Void, Never>?
    @State private var showRecovery = false

    var body: some View {
        TabView(selection: $store.tab) {
            Tab("卡包", systemImage: "creditcard.fill", value: 0) {
                HomeView().modifier(TabEntrance(index: 0)).accessibilityIdentifier("atlas.home")
            }
            Tab("实体", systemImage: "square.stack.3d.up.fill", value: 1) {
                EntitiesView().modifier(TabEntrance(index: 1))
            }
            Tab("关系", systemImage: "point.3.connected.trianglepath.dotted", value: 2) {
                ThreadsView().modifier(TabEntrance(index: 2))
            }
            Tab("搜索", systemImage: "magnifyingglass", value: 3) {
                SearchView().modifier(TabEntrance(index: 3))
            }
        }
        .id(maskOn)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(AtlasColor.tint)
        .environmentObject(store)
        .fullScreenCover(isPresented: $showGuide) {
            OnboardingView().environmentObject(store)
        }
        .onChange(of: store.tab) { old, new in
            store.previousTab = old
        }
        .overlay { PrivacyShield(isActive: scenePhase == .active).allowsHitTesting(false) }
        .overlay {
            UndoBanner(text: store.undoMessage) {
                store.undo()
            } onDismiss: {
                store.undoMessage = nil
            }
        }
        .onChange(of: store.undoMessage) { _, newValue in
            undoTask?.cancel()
            guard newValue != nil else { return }
            undoTask = Task {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else { return }
                store.undoMessage = nil
            }
        }
        .onAppear {
            Privacy.on = maskOn
            if !store.storageBlocked && !onboarded && (started || store.launchedFresh || store.isEmpty) { showGuide = true }
        }
        .onChange(of: maskOn) { _, new in Privacy.on = new }
        .overlay(alignment: .top) {
            if let error = store.storageError {
                VStack(spacing: 8) {
                    Text(error).font(.caption).multilineTextAlignment(.leading)
                    HStack { Button("重试") { store.retryLoad() }; Spacer(); Button("备份与恢复") { showRecovery = true } }
                }.padding(12).background(Color.black, in: RoundedRectangle(cornerRadius: 12)).padding(12)
            }
        }
        .sheet(isPresented: $showRecovery) { SettingsSheet().environmentObject(store) }
        .onChange(of: scenePhase) { _, phase in
            // 一进后台立刻落盘，不等 350ms 节流
            if phase == .background { store.saveNow() }
            if phase == .active { store.refreshAutomaticBackup(); NotificationScheduler.sync(entities: store.assets) }
        }
        .task {
            Privacy.on = maskOn
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") { return }
            #endif
            NotificationScheduler.sync(entities: store.assets)
            store.refreshAutomaticBackup()
        }
        .onChange(of: store.assets) { _, new in
            NotificationScheduler.sync(entities: new)
        }
        .appLock()
        .modifier(WindowPrivacyModifier())
    }
}

/// 切 Tab 时内容按方向滑入（左来 +26 / 右来 −26），对应原 Web 的 viewInR / viewInL
struct TabEntrance: ViewModifier {
    let index: Int
    @EnvironmentObject private var store: Store
    @State private var shown = false

    private var direction: CGFloat {
        index >= store.previousTab ? 1 : -1
    }

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(x: shown ? 0 : direction * 26)
            .onAppear { play() }
            .onChange(of: store.tab) { _, newValue in
                if newValue == index { play() }
            }
    }

    private func play() {
        shown = false
        withAnimation(AtlasMotion.smooth) { shown = true }
    }
}

/// 进后台时遮住内容，避免录制 / 任务切换器露出号码
struct PrivacyShield: View {
    let isActive: Bool

    var body: some View {
        Group {
            if isActive {
                Color.clear
            } else {
                ZStack {
                    Rectangle().fill(Color.black)
                    VStack(spacing: 10) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(AtlasColor.secondary)
                        Text("Atlas")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .animation(AtlasMotion.quick, value: isActive)
    }
}




