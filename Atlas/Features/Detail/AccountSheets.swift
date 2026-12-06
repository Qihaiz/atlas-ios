import SwiftUI
import UIKit

// MARK: - 账户详情

struct AccountDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let accountID: UUID
    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var selectedAsset: EntityRef?
    @State private var selectedIdentity: Identity?
    @State private var revealed = false

    private struct EntityRef: Identifiable { let id: UUID }

    private var account: Account? {
        store.accounts.first { $0.id == accountID }
    }

    private var accountTitle: String {
        guard let account, !account.username.isEmpty else { return "账户" }
        return Mask.of(account.username)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let account {
                    content(account)
                } else {
                    Color.clear.onAppear { dismiss() }
                }
            }
            .background(AtlasBackdrop())
            .navigationTitle(accountTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showEdit) {
                if let account {
                    NavigationStack {
                        AccountEditor(account: account, isNew: false) { showEdit = false }
                    }
                }
            }
            .sheet(item: $selectedAsset) { ref in
                EntityDetailSheet(entityID: ref.id)
            }
            .sheet(item: $selectedIdentity) { identity in
                IdentitySheet(identity: identity)
            }
            .confirmationDialog("删除这个账户？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let account, store.deleteAccount(account) { dismiss() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("绑定的身份不受影响，只是少了一条账户记录。")
            }
        }
        .storageFailureAlert()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func content(_ account: Account) -> some View {
        let platform = store.platform(account.platformID)
        let identities = store.identities(ofAccount: account)
        let assets = store.assets(ofAccount: account.id)

        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    if let platform {
                        PlatformTile(platform: platform, size: 72)
                            .shadow(color: platform.color.opacity(0.32), radius: 16, y: 8)
                    }
                    Text(Mask.of(account.username.isEmpty ? "未填用户名" : account.username))
                        .font(AtlasFont.hero)
                        .tracking(-0.5)
                        .foregroundStyle(AtlasColor.label)
                    if let platform {
                        Text(platform.name)
                            .font(.system(size: 13))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    HStack(spacing: 6) {
                        Image(systemName: account.loginMethod.symbol)
                            .font(.system(size: 10, weight: .bold))
                        Text(account.loginMethod.short)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(AtlasColor.tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AtlasColor.tint.opacity(0.14), in: Capsule())
                }
                .padding(.top, 6)
                .staggerIn(0)

                VStack(alignment: .leading, spacing: 8) {
                    SheetHeader(title: "绑定的身份 · \(identities.count)")
                    SheetGroup {
                        if identities.isEmpty {
                            Text("还没有绑定任何身份")
                                .font(AtlasFont.cell)
                                .foregroundStyle(AtlasColor.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(16)
                        } else {
                            ForEach(Array(identities.enumerated()), id: \.element.id) { index, identity in
                                if index > 0 { SheetDivider(inset: 58) }
                                Button { selectedIdentity = identity } label: {
                                    HStack(spacing: 10) {
                                        IdentityBadge(identity: identity, size: 32)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(identity.label.isEmpty ? Mask.of(identity.value) : identity.label)
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Text(Mask.of(identity.value))
                                                .font(.system(size: 12))
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                        Spacer(minLength: 6)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(AtlasColor.tertiary)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 52)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(RowButtonStyle())
                            }
                        }
                    }
                }
                .staggerIn(1)

                VStack(alignment: .leading, spacing: 8) {
                    SheetHeader(title: "资料")
                    SheetGroup {
                        ValueRow(title: "登录方式", value: account.loginMethod.title)
                        SheetDivider()
                        ValueRow(title: "保存位置", value: (account.credVault ?? .none).title)
                        if (account.credVault ?? .none).storesSecret {
                            if let secret = account.secret, !secret.isEmpty {
                                SheetDivider()
                                SecretRow(secret: secret)
                            }
                        } else if let item = account.credItem, !item.isEmpty {
                            SheetDivider()
                            ValueRow(title: "条目名", value: item)
                        }
                        if !account.totpIn.isEmpty {
                            SheetDivider()
                            ValueRow(title: "2FA 在", value: account.totpIn)
                        }
                        if !account.recoveryIn.isEmpty {
                            SheetDivider()
                            ValueRow(title: "恢复码在", value: account.recoveryIn)
                        }
                        SheetDivider()
                        ValueRow(title: "状态", value: account.status.title)
                    }
                }
                .staggerIn(2)

                if !assets.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "这个账户下的资产 · \(assets.count)")
                        SheetGroup {
                            ForEach(Array(assets.enumerated()), id: \.element.id) { index, asset in
                                if index > 0 { SheetDivider(inset: 16) }
                                Button { selectedAsset = EntityRef(id: asset.id) } label: {
                                    HStack(spacing: 10) {
                                        EntityBadge(kind: asset.kind, size: 30)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(asset.name)
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Text(asset.subtitle)
                                                .font(.system(size: 12))
                                                .foregroundStyle(AtlasColor.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 6)
                                        StatusBadge(state: asset.expiryState)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 52)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(RowButtonStyle())
                            }
                        }
                    }
                    .staggerIn(3)
                }

                SheetGroup {
                    ValueRow(title: "编辑", tint: AtlasColor.tint) {
                        Task {
                            if account.secret?.isEmpty != false { showEdit = true }
                            else if await Biometrics.authenticate("编辑保存的密码") { showEdit = true }
                        }
                    }
                    SheetDivider()
                    ValueRow(title: "删除", tint: AtlasColor.danger) { confirmDelete = true }
                }
                .staggerIn(4)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - 账户编辑器

struct AccountEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Account
    private let isNew: Bool
    private let onFinish: () -> Void
    @State private var bound: Set<UUID>
    @State private var addedCount = 0
    @State private var showContinue = false

    init(account: Account, isNew: Bool = false, onFinish: @escaping () -> Void = {}) {
        _draft = State(initialValue: account)
        self.isNew = isNew
        self.onFinish = onFinish
        _bound = State(initialValue: Set(account.identityIDs))
    }

    private var platform: Platform? { store.platform(draft.platformID) }
    static let totpOptions = ["未开", "1Password", "Bitwarden", "iCloud 钥匙串", "Google Authenticator", "其他"]
    static let recoveryOptions = ["没有", "1Password", "Bitwarden", "纸质记录", "iCloud 钥匙串", "其他"]

    private var vaultItemPlaceholder: String {
        switch draft.credVault ?? .none {
        case .onePassword: return "1Password 里的条目名"
        case .bitwarden: return "Bitwarden 里的条目名"
        case .keychain: return "钥匙串里的站点"
        case .paper: return "哪张纸、哪本本子"
        case .other: return "写清楚存在哪"
        case .none: return "条目名"
        }
    }

    var body: some View {
        ZStack {
            AtlasBackdrop()

            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 10) {
                        if let platform {
                            PlatformTile(platform: platform, size: 68)
                                .shadow(color: platform.color.opacity(0.3), radius: 14, y: 6)
                        }
                        Text(draft.username.isEmpty ? "新账户" : Mask.of(draft.username))
                            .font(AtlasFont.h2)
                            .foregroundStyle(draft.username.isEmpty ? AtlasColor.tertiary : AtlasColor.label)
                        if let platform {
                            Text(platform.name)
                                .font(.system(size: 12.5))
                                .foregroundStyle(AtlasColor.secondary)
                        }
                    }
                    .padding(.top, 6)

                    SheetGroup {
                        platformRow
                        SheetDivider()
                        EditField(
                            label: "用户名",
                            text: $draft.username,
                            placeholder: AutoDetect.usernamePlaceholder(platformName: platform?.name ?? ""),
                            autocapitalize: .never
                        )
                        SheetDivider()
                        OptionRow(
                            title: "登录方式",
                            selection: $draft.loginMethod,
                            options: LoginMethod.allCases,
                            label: { $0.title }
                        )
                        SheetDivider()
                        OptionRow(title: "状态", selection: $draft.status, options: EntityStatus.allCases, label: { $0.title })
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "绑定到")
                        SheetGroup {
                            if store.identities.isEmpty {
                                Text("还没有身份")
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(16)
                            } else {
                                ForEach(Array(store.identities.enumerated()), id: \.element.id) { index, identity in
                                    if index > 0 { SheetDivider(inset: 58) }
                                    HStack(spacing: 10) {
                                        IdentityBadge(identity: identity, size: 32)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(identity.label.isEmpty ? Mask.of(identity.value) : identity.label)
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Text(Mask.of(identity.value))
                                                .font(.system(size: 12))
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                        Spacer(minLength: 6)
                                        Toggle("", isOn: Binding(
                                            get: { bound.contains(identity.id) },
                                            set: { value in
                                                withAnimation(AtlasMotion.bounce) {
                                                    if value { bound.insert(identity.id) }
                                                    else { bound.remove(identity.id) }
                                                }
                                            }
                                        ))
                                        .labelsHidden()
                                        .tint(AtlasColor.green)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 52)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "凭据")
                        SheetGroup {
                            if draft.loginMethod != .password {
                                HStack(spacing: 8) {
                                    Image(systemName: draft.loginMethod.symbol)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(AtlasColor.tint)
                                    Text("通过 \(draft.loginMethod.title) 登录，密码不在你这里")
                                        .font(.system(size: 13))
                                        .foregroundStyle(AtlasColor.secondary)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: AtlasSpace.row)
                            }
                            if draft.loginMethod == .password {
                            OptionRow(
                                title: "保存位置",
                                selection: Binding(
                                    get: { draft.credVault ?? .none },
                                    set: { draft.credVault = $0 }
                                ),
                                options: CredentialVault.allCases,
                                label: { $0.title }
                            )

                            if (draft.credVault ?? .none).storesSecret {
                                SheetDivider()
                                HStack(spacing: 10) {
                                    Text("密码")
                                        .font(AtlasFont.cell)
                                        .foregroundStyle(AtlasColor.label)
                                    Spacer(minLength: 8)
                                    SecureField("存一份在这里", text: Binding(
                                        get: { draft.secret ?? "" },
                                        set: { draft.secret = $0 }
                                    ))
                                    .font(AtlasFont.cell)
                                    .multilineTextAlignment(.trailing)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: AtlasSpace.row)

                                Text("在本地加密保存；查看或复制需要设备身份验证。")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(AtlasColor.tertiary)
                                    .padding(.horizontal, 16)
                                    .padding(.bottom, 10)
                            } else {
                                SheetDivider()
                                EditField(label: "条目名", text: Binding(
                                    get: { draft.credItem ?? "" },
                                    set: { draft.credItem = $0 }
                                ), placeholder: vaultItemPlaceholder)
                            }
                            }

                            SheetDivider()
                            OptionRow(title: "2FA 在", selection: $draft.totpIn, options: Self.totpOptions, label: { $0 })
                            if !Self.totpOptions.contains(draft.totpIn) || draft.totpIn == "其他" {
                                SheetDivider()
                                EditField(label: "写在哪", text: $draft.totpIn, placeholder: "具体位置")
                            }
                            SheetDivider()
                            OptionRow(title: "恢复码", selection: $draft.recoveryIn, options: Self.recoveryOptions, label: { $0 })
                            if !Self.recoveryOptions.contains(draft.recoveryIn) || draft.recoveryIn == "其他" {
                                SheetDivider()
                                EditField(label: "写在哪", text: $draft.recoveryIn, placeholder: "纸质 #3 / 密码本条目")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "备注")
                        SheetGroup {
                            NotesEditor(text: $draft.note, placeholder: "注册日期、注意事项…")
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .storageFailureAlert()
        .onChange(of: draft.platformID) { _, _ in
            guard isNew, let platform else { return }
            let suggested = AutoDetect.loginDefault(platformName: platform.name)
            draft.loginMethod = suggested
        }
        .overlay(alignment: .bottom) {
            ContinueBar(count: addedCount, isShown: showContinue) {
                onFinish()
            } onContinue: {
                showContinue = false
            }
        }
        .navigationTitle(isNew ? "新建账户" : "编辑账户")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
                    .foregroundStyle(AtlasColor.secondary)
            }
            ToolbarItem(placement: .confirmationAction) {
                SheetDoneButton(title: "保存", action: save)
                    .disabled(platform == nil || showContinue || store.storageBlocked)
                    .opacity(platform == nil ? 0.4 : 1)
            }
        }
    }

    private var platformRow: some View {
        HStack(spacing: 10) {
            Text("平台")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            Menu {
                ForEach(store.platforms) { item in
                    Button(item.name) { draft.platformID = item.id }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(platform?.name ?? "选择平台")
                        .font(AtlasFont.cell)
                        .foregroundStyle(platform == nil ? AtlasColor.tertiary : AtlasColor.secondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
    }

    private func save() {
        var result = draft
        result.identityIDs = Array(bound)
        result.username = result.username.trimmingCharacters(in: .whitespaces)
        guard platform != nil else { return }
        if result.loginMethod != .password {
            result.secret = nil
            result.credVault = nil
            result.credItem = nil
        } else if !(result.credVault ?? .none).storesSecret {
            result.secret = nil
        }
        if isNew {
            result.id = UUID()
            result.createdAt = Date()
        }
        guard store.upsert(result) else { return }
        if isNew {
            addedCount += 1
            showContinue = true
            draft = Account(platformID: result.platformID)
            draft.loginMethod = AutoDetect.loginDefault(platformName: platform?.name ?? "")
            bound = []
        } else {
            onFinish()
        }
    }
}


/// 保存的密码：点 Face ID 才显示，20 秒后自动收回
struct SecretRow: View {
    let secret: String
    @State private var revealed = false
    @State private var revealTask: Task<Void, Never>?
    @State private var authenticating = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HStack(spacing: 8) {
            Text("密码")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)

            Spacer(minLength: 6)

            Text(revealed ? secret : "••••••••••")
                .font(.system(size: 15, design: .monospaced))
                .foregroundStyle(revealed ? AtlasColor.label : AtlasColor.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Button {
                revealTask?.cancel()
                if revealed { revealed = false; return }
                revealTask = Task {
                    guard !authenticating else { return }
                    authenticating = true
                    let allowed = await Biometrics.authenticate()
                    authenticating = false
                    guard allowed, !Task.isCancelled, scenePhase == .active else { return }
                    revealed = true
                    try? await Task.sleep(nanoseconds: 20_000_000_000)
                    guard !Task.isCancelled else { return }
                    revealed = false
                }
            } label: {
                Image(systemName: revealed ? "eye.slash.fill" : "faceid")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AtlasColor.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                Task {
                    guard !authenticating else { return }
                    authenticating = true
                    let allowed = await Biometrics.authenticate("复制密码")
                    authenticating = false
                    guard allowed, scenePhase == .active else { return }
                    UIPasteboard.general.setItems([["public.utf8-plain-text": secret]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
                }
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 14))
                    .foregroundStyle(AtlasColor.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { revealTask?.cancel(); revealed = false }
        }
        .onDisappear { revealTask?.cancel(); revealed = false }
    }
}




