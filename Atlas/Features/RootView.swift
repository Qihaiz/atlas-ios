import SwiftUI
#if DEBUG
import CryptoKit
#endif

struct RootView: View {
    @StateObject private var store: Store
    @StateObject private var capture = CaptureRouter.shared

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") {
            _store = StateObject(wrappedValue: UITestVault.makeStore())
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
    @State private var showRecovery = false

    var body: some View {
        TabView(selection: $store.tab) {
            Tab("卡包", systemImage: "creditcard.fill", value: 0) {
                HomeView().modifier(TabEntrance(index: 0)).accessibilityIdentifier("atlas.home")
            }
            Tab("记录", systemImage: "square.stack.3d.up.fill", value: 1) {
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
            } else if let notice = store.migrationNotice {
                VStack(alignment: .leading, spacing: 8) {
                    Text(notice).font(.caption)
                    Button("知道了") { store.dismissMigrationNotice() }
                }.padding(12).background(Color.black, in: RoundedRectangle(cornerRadius: 12)).padding(12)
            }
        }
        .sheet(isPresented: $showRecovery) { SettingsSheet().environmentObject(store) }
        .sheet(isPresented: $capture.isPresented) { AddSheet().environmentObject(store) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                store.saveNow()
                CloudBackup.shared.flushPendingOnBackground()
            }
            if phase == .active {
                capture.resume()
                store.refreshTimeSensitiveViews()
                store.refreshAutomaticBackup()
                NotificationScheduler.sync(entities: store.assets)
            }
        }
        .task {
            capture.resume()
            Privacy.on = maskOn
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") { return }
            #endif
            NotificationScheduler.sync(entities: store.assets)
            store.refreshAutomaticBackup()
        }
        .onChange(of: store.assets) { old, new in
            let oldEvents = Set(old.compactMap { ReminderPlanner.identifier(for: $0) })
            let newEvents = Set(new.compactMap { ReminderPlanner.identifier(for: $0) })
            NotificationScheduler.sync(entities: new, requestPermission: !newEvents.subtracting(oldEvents).isEmpty)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            store.refreshTimeSensitiveViews()
            NotificationScheduler.sync(entities: store.assets)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        guard !reduceMotion else { shown = true; return }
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

#if DEBUG
/// Synthetic-only test store. A stable session survives process termination without touching the user's vault.
@MainActor
private enum UITestVault {
    static func makeStore() -> Store {
        let arguments = ProcessInfo.processInfo.arguments
        func argument(_ name: String) -> String? {
            guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }
        let session = argument("--atlas-test-session").flatMap(UUID.init(uuidString:)) ?? UUID()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AtlasUITests", isDirectory: true)
            .appendingPathComponent(session.uuidString, isDirectory: true)
        do {
            if arguments.contains("--atlas-test-reset"), FileManager.default.fileExists(atPath: directory.path) {
                try FileManager.default.removeItem(at: directory)
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let keyURL = directory.appendingPathComponent("synthetic-test-key")
            let key: SymmetricKey
            if FileManager.default.fileExists(atPath: keyURL.path) {
                let data = try Data(contentsOf: keyURL)
                guard data.count == 32 else { throw VaultError.invalidArchive("测试密钥长度错误") }
                key = SymmetricKey(data: data)
            } else {
                key = SymmetricKey(size: .bits256)
                try key.withUnsafeBytes { try Data($0).write(to: keyURL, options: [.atomic, .completeFileProtection]) }
            }
            let seedStorage = VaultStorage(directory: directory, debugKey: key)
            if arguments.contains("--atlas-test-reset"),
               argument("--atlas-test-seed-count") != nil || argument("--atlas-test-seed-identities") != nil
                || arguments.contains("--atlas-test-completeness-fixture") {
                var archive = Store.Archive()
                let assetCount = Int(argument("--atlas-test-seed-count") ?? "0") ?? 0
                let identityCount = Int(argument("--atlas-test-seed-identities") ?? "0") ?? 0
                archive.assets = (0..<min(max(assetCount, 0), 1000)).map { index in
                    var value = Entity(kind: .note)
                    value.name = String(format: "Seed Asset %03d", index + 1)
                    return value
                }
                archive.identities = (0..<min(max(identityCount, 0), 1000)).map { index in
                    Identity(kind: .email, value: String(format: "seed%03d@example.com", index + 1),
                             label: String(format: "Seed Contact %03d", index + 1), skin: .deepSea)
                }
                if arguments.contains("--atlas-test-completeness-fixture") {
                    addCompletenessFixture(to: &archive, includeAssets: arguments.contains("--atlas-test-privacy-assets"))
                }
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.sortedKeys]
                try seedStorage.write(encoder.encode(archive))
            }
            // Arm after Store has loaded: fail one user mutation, never fixture creation or migration.
            var failNextSave = false
            let storage = VaultStorage(directory: directory, debugKey: key) { url in
                if failNextSave && url.lastPathComponent == "atlas.vault" {
                    failNextSave = false
                    throw VaultError.invalidArchive("合成测试：模拟存储写入失败，请重试")
                }
            }
            let store = Store(storage: storage, automaticBackups: false)
            failNextSave = arguments.contains("--atlas-test-fail-first-save")
            return store
        } catch {
            // A broken test fixture must fail its test, never fall back to a real user vault.
            fatalError("Unable to prepare synthetic UI test vault: \(error.localizedDescription)")
        }
    }

    /// Existing synthetic records for detail/credential/privacy UI checks, not a substitute for creation tests.
    /// This entire fixture and its fixed secret are excluded from Release builds.
    private static func addCompletenessFixture(to archive: inout Store.Archive, includeAssets: Bool) {
        func fixtureID(_ suffix: String) -> UUID {
            UUID(uuidString: "10000000-0000-4000-8000-00000000000" + suffix)!
        }
        func notes(_ title: String) -> String {
            ((1...7).map { "\(title) note line \($0)" } + ["\(title.uppercased()) NOTE END"]).joined(separator: "\n")
        }
        let platform = Platform(id: fixtureID("1"), name: "Google", domain: "google.com",
                                category: "工具", hex: 0x4285F4, note: notes("Platform"))
        let email = Identity(id: fixtureID("2"), kind: .email, value: "private-owner@example.com",
                             label: "", skin: .deepSea, note: notes("Contact"))
        let phone = Identity(id: fixtureID("3"), kind: .phone, value: "+86 138 0000 2222",
                             label: "", skin: .lime, note: notes("Contact"))
        let account = Account(id: fixtureID("4"), platformID: platform.id, username: "private-account-42",
                              identityIDs: [email.id, phone.id], loginMethod: .password,
                              credVault: CredentialVault.none, secret: "Synthetic-Only-Atlas-Secret-42!",
                              note: notes("Account"))
        archive.platforms.append(platform)
        archive.identities.append(contentsOf: [email, phone])
        archive.accounts.append(account)
        guard includeAssets else { return }
        var card = Entity(kind: .card)
        card.id = fixtureID("5"); card.name = "Privacy Card"; card.last4 = "2222"; card.expiryEnabled = false
        var server = Entity(kind: .server)
        server.id = fixtureID("6"); server.name = "Privacy Server"; server.expiryEnabled = false
        server.platformID = platform.id; server.accountID = account.id
        var subscription = Entity(kind: .subscription)
        subscription.id = fixtureID("7"); subscription.name = "Privacy Subscription"; subscription.expiryEnabled = false
        subscription.platformID = platform.id; subscription.accountID = account.id; subscription.cardAssetID = card.id
        archive.assets.append(contentsOf: [card, server, subscription])
    }
}
#endif




