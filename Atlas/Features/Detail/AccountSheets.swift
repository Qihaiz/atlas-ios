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
    @StateObject private var sensitiveActions = SensitiveActionAuthorizer()
    @Environment(\.scenePhase) private var scenePhase
    @State private var authenticationError = false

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
                Text("关联的邮箱和手机号会保留。")
            }
        }
        .storageFailureAlert()
        .undoFeedback()
        .onChange(of: scenePhase) { _, phase in if phase == .background { sensitiveActions.invalidate() } }
        .onDisappear { sensitiveActions.invalidate() }
        .alert("身份验证", isPresented: $authenticationError) {
            Button("好", role: .cancel) {}
        } message: { Text(sensitiveActions.failureMessage ?? "身份验证未完成，请重试。") }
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
                            .font(.caption)
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    HStack(spacing: 6) {
                        Image(systemName: account.loginMethod.symbol)
                            .font(.caption2.weight(.bold))
                        Text(account.loginMethod.short)
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(AtlasColor.tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AtlasColor.tint.opacity(0.14), in: Capsule())
                }
                .padding(.top, 6)
                .staggerIn(0)

                VStack(alignment: .leading, spacing: 8) {
                    SheetHeader(title: "邮箱和手机号 · \(identities.count)")
                    SheetGroup {
                        if identities.isEmpty {
                            Text("还没有关联邮箱或手机号")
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
                                                .font(.caption)
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                        Spacer(minLength: 6)
                                        Image(systemName: "chevron.right")
                                            .font(.caption2.weight(.semibold))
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
                        if let secret = account.secret, !secret.isEmpty {
                            SheetDivider()
                            SecretRow(secret: secret)
                        }
                        if let item = account.credItem, !item.isEmpty {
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
                                                .font(.caption)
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

                RecordNotes(text: account.note)

                SheetGroup {
                    ValueRow(title: "编辑", tint: AtlasColor.tint) {
                        Task {
                            if account.secret?.isEmpty != false { showEdit = true }
                            else if let permit = await sensitiveActions.authorize("编辑保存的密码"), sensitiveActions.isValid(permit) {
                                showEdit = true
                            } else { authenticationError = true }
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
        .accessibilityIdentifier("atlas.account.detailScroll")
    }
}

// MARK: - 账户编辑器

struct AccountEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Account
    @State private var original: Account
    private let isNew: Bool
    private let onFinish: () -> Void
    @State private var bound: Set<UUID>
    @State private var platformName = ""
    @State private var platformDomain = ""
    @State private var initialPlatformName = ""
    @State private var initialized = false
    @State private var more = false
    @State private var showIdentity = false
    @State private var pendingIdentities: [Identity] = []
    @State private var duplicatePrompt = false
    @State private var pendingContinue = false
    @State private var clearSecretPrompt = false
    @State private var toast: String?

    init(account: Account, isNew: Bool = false, initialPlatformName: String = "", onFinish: @escaping () -> Void = {}) {
        _original = State(initialValue: account)
        _draft = State(initialValue: account)
        self.isNew = isNew
        self.onFinish = onFinish
        _bound = State(initialValue: Set(account.identityIDs))
        _platformName = State(initialValue: initialPlatformName)
        _more = State(initialValue: !isNew)
    }

    private var allIdentities: [Identity] { store.identities + pendingIdentities }
    private var canSave: Bool {
        !platformName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.storageBlocked
    }
    private var isDirty: Bool {
        draft != original || bound != Set(original.identityIDs) || !pendingIdentities.isEmpty
            || (initialized && platformName != initialPlatformName)
    }
    private var duplicateAccounts: [Account] {
        let user = draft.username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty else { return [] }
        return store.accounts.filter { account in
            account.id != draft.id && account.username.caseInsensitiveCompare(user) == .orderedSame
                && store.platform(account.platformID)?.name.caseInsensitiveCompare(platformName.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
        }
    }
    static let totpOptions = ["未开", "1Password", "Bitwarden", "iCloud 钥匙串", "Google Authenticator", "其他"]
    static let recoveryOptions = ["没有", "1Password", "Bitwarden", "纸质记录", "iCloud 钥匙串", "其他"]

    var body: some View {
        ZStack {
            AtlasBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    PlatformNameInput(name: $platformName, domain: $platformDomain) { platform in
                        draft.platformID = platform.id
                    }
                    SheetGroup {
                        EditField(label: "用户名", text: $draft.username, placeholder: "账号名、邮箱或 UID（选填）", autocapitalize: .never, identifier: "atlas.account.username")
                    }
                    if !duplicateAccounts.isEmpty {
                        Label("已有相似账户，保存时可以选择保留新记录。", systemImage: "info.circle")
                            .font(.caption).foregroundStyle(AtlasColor.orange)
                    }
                    DisclosureGroup(isExpanded: $more) {
                        VStack(alignment: .leading, spacing: 18) {
                            contacts
                            SheetGroup {
                                OptionRow(title: "登录方式", selection: $draft.loginMethod, options: LoginMethod.allCases, label: { $0.title })
                                SheetDivider()
                                OptionRow(title: "状态", selection: $draft.status, options: EntityStatus.allCases, label: { $0.title })
                            }
                            credentials
                            RecordNotesEditor(text: $draft.note)
                        }.padding(.top, 12)
                    } label: {
                        Text("补充资料（选填）").font(.headline)
                    }
                    .accessibilityIdentifier("atlas.editor.more")
                    .tint(AtlasColor.tint)
                }.padding(18).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .accessibilityIdentifier("atlas.editor.scroll")
        }
        .navigationTitle(isNew ? "新建账户" : "编辑账户")
        .navigationBarTitleDisplayMode(.inline)
        .captureActions(isNew: isNew, isDirty: isDirty, canSave: canSave, save: requestSave)
        .storageFailureAlert()
        .overlay { ToastBanner(text: toast) }
        .onAppear {
            guard !initialized else { return }
            if let platform = store.platform(draft.platformID) {
                platformName = platform.name; platformDomain = platform.domain
            }
            initialPlatformName = platformName
            initialized = true
        }
        .sheet(isPresented: $showIdentity) {
            InlineIdentityEditor(existingDrafts: pendingIdentities) { identity, isNewIdentity in
                if isNewIdentity && !pendingIdentities.contains(where: { $0.id == identity.id }) {
                    pendingIdentities.append(identity)
                }
                bound.insert(identity.id)
            }
        }
        .confirmationDialog("发现相似账户", isPresented: $duplicatePrompt, titleVisibility: .visible) {
            Button("仍保存为独立账户") { performSave(pendingContinue) }
                .accessibilityIdentifier("atlas.account.duplicate.keep")
            Button("返回检查", role: .cancel) {}
                .accessibilityIdentifier("atlas.account.duplicate.cancel")
        } message: {
            Text("同一平台已有相同用户名的记录。Atlas 不会自动合并，也不会覆盖已有账户。")
        }
        .confirmationDialog("清除保存的密码？", isPresented: $clearSecretPrompt, titleVisibility: .visible) {
            Button("清除密码", role: .destructive) { draft.secret = nil }
            Button("取消", role: .cancel) {}
        } message: { Text("保存此表单后生效。切换登录方式不会自动删除密码。") }
    }

    private var contacts: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "邮箱和手机号")
            SheetGroup {
                ForEach(allIdentities) { identity in
                    Toggle(isOn: Binding(
                        get: { bound.contains(identity.id) },
                        set: { if $0 { bound.insert(identity.id) } else { bound.remove(identity.id) } }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(identity.label.isEmpty ? identity.kind.title : identity.label)
                            Text(Mask.of(identity.value)).font(.caption).foregroundStyle(AtlasColor.secondary)
                        }
                    }
                    .tint(AtlasColor.green).padding(.horizontal, 16).padding(.vertical, 8)
                    .accessibilityLabel("关联 \(identity.label.isEmpty ? Mask.of(identity.value) : identity.label)")
                }
                Button { showIdentity = true } label: {
                    Label("添加邮箱或手机号", systemImage: "plus.circle")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.horizontal, 16)
                }.accessibilityIdentifier("atlas.account.addIdentity")
            }
        }
    }

    private var credentials: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "凭据")
            SheetGroup {
                OptionRow(title: "保存位置", selection: Binding(get: { draft.credVault ?? .none }, set: { draft.credVault = $0 }), options: CredentialVault.allCases, label: { $0.title })
                if (draft.credVault ?? .none).storesSecret || draft.secret?.isEmpty == false {
                    SheetDivider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text("密码（选填）").font(.subheadline)
                        SecureField("在 Atlas 加密保存", text: Binding(get: { draft.secret ?? "" }, set: { draft.secret = $0 }))
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityLabel("密码")
                            .accessibilityIdentifier("atlas.account.secret")
                        if draft.secret?.isEmpty == false {
                            Button("清除密码", role: .destructive) { clearSecretPrompt = true }.frame(minHeight: 44)
                        }
                        Text("更改登录方式或保存位置不会自动删除已有密码。")
                            .font(.caption).foregroundStyle(AtlasColor.secondary)
                    }.padding(16)
                }
                if !(draft.credVault ?? .none).storesSecret {
                    SheetDivider()
                    EditField(label: "条目名", text: Binding(get: { draft.credItem ?? "" }, set: { draft.credItem = $0 }), placeholder: "密码管理器中的位置（选填）")
                }
                SheetDivider()
                EditField(label: "两步验证", text: $draft.totpIn, placeholder: "验证器或保存位置（选填）")
                SheetDivider()
                EditField(label: "恢复码位置", text: $draft.recoveryIn, placeholder: "记录保存在哪里（选填）")
            }
        }
    }

    private func requestSave(_ continueAdding: Bool) {
        guard canSave else { return }
        if isNew && !duplicateAccounts.isEmpty {
            pendingContinue = continueAdding; duplicatePrompt = true
        } else { performSave(continueAdding) }
    }

    private func performSave(_ continueAdding: Bool) {
        var result = draft
        result.identityIDs = Array(bound)
        result.username = result.username.trimmingCharacters(in: .whitespacesAndNewlines)
        if isNew { result.id = UUID(); result.createdAt = Date() }
        guard store.saveAccount(result, platformName: platformName, platformDomain: platformDomain,
                                newIdentities: pendingIdentities.filter { bound.contains($0.id) }) else { return }
        if isNew && continueAdding {
            let saved = store.account(result.id) ?? result
            draft = Account(platformID: saved.platformID)
            original = draft
            bound = []; pendingIdentities = []
            initialPlatformName = platformName
            flashToast($toast, "已保存，可以继续记录")
        } else { onFinish() }
    }
}

struct RecordNotesEditor: View {
    @Binding var text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "备注")
            SheetGroup { NotesEditor(text: $text, placeholder: "想到的补充信息…") }
        }
    }
}

/// Every reveal or copy is authorized for this view and invalidated on background or dismissal.
struct SecretRow: View {
    let secret: String
    @StateObject private var sensitiveActions = SensitiveActionAuthorizer()
    @State private var revealed = false
    @State private var actionTask: Task<Void, Never>?
    @State private var copied = false
    @State private var authenticationError: String?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HStack(spacing: 8) {
            Text("密码")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)

            Spacer(minLength: 6)

            Text(revealed ? secret : "••••••••••")
                .font(.body.monospaced())
                .foregroundStyle(revealed ? AtlasColor.label : AtlasColor.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Button {
                if revealed { invalidate() }
                else { authorizeAndPerform(copy: false) }
            } label: {
                Image(systemName: revealed ? "eye.slash.fill" : "faceid")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AtlasColor.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(sensitiveActions.busy)
            .accessibilityLabel(revealed ? "隐藏密码" : "验证后查看密码")
            .accessibilityIdentifier("atlas.secret.reveal")

            Button { authorizeAndPerform(copy: true) } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.subheadline)
                    .foregroundStyle(AtlasColor.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(sensitiveActions.busy)
            .accessibilityLabel(copied ? "密码已复制，60秒后过期" : "验证后复制密码")
            .accessibilityIdentifier("atlas.secret.copy")
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { revealed = false }
            // LocalAuthentication briefly makes the scene inactive itself.
            if phase == .background { invalidate() }
        }
        .onChange(of: secret) { _, _ in invalidate() }
        .onDisappear { invalidate() }
        .alert("身份验证", isPresented: Binding(get: { authenticationError != nil }, set: { if !$0 { authenticationError = nil } })) {
            Button("好", role: .cancel) { authenticationError = nil }
        } message: { Text(authenticationError ?? "身份验证未完成，请重试。") }
    }

    private func authorizeAndPerform(copy: Bool) {
        guard !sensitiveActions.busy else { return }
        actionTask?.cancel()
        revealed = false
        copied = false
        authenticationError = nil
        actionTask = Task {
            guard let permit = await sensitiveActions.authorize(copy ? "复制密码" : "查看密码"),
                  !Task.isCancelled, sensitiveActions.isValid(permit) else {
                guard !Task.isCancelled, scenePhase != .background else { return }
                authenticationError = sensitiveActions.failureMessage ?? "身份验证未完成，请重试。"
                return
            }
            if copy {
                SecureClipboard.copy(secret)
                copied = true
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                guard !Task.isCancelled else { return }
                copied = false
            } else {
                revealed = true
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                guard !Task.isCancelled else { return }
                revealed = false
            }
        }
    }

    private func invalidate() {
        sensitiveActions.invalidate()
        actionTask?.cancel()
        actionTask = nil
        revealed = false
        copied = false
        authenticationError = nil
    }
}
