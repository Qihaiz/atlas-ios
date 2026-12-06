import SwiftUI

// MARK: - 平台详情

struct PlatformDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let platformID: UUID
    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var selectedAccount: Account?
    @State private var selectedAsset: EntityRef?

    private struct EntityRef: Identifiable { let id: UUID }

    private var platform: Platform? {
        store.platforms.first { $0.id == platformID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let platform {
                    content(platform)
                } else {
                    Color.clear.onAppear { dismiss() }
                }
            }
            .background(AtlasBackdrop())
            .navigationTitle(platform?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showEdit) {
                if let platform {
                    NavigationStack {
                        PlatformEditor(platform: platform) { showEdit = false }
                    }
                }
            }
            .sheet(item: $selectedAccount) { account in
                AccountDetailSheet(accountID: account.id)
            }
            .sheet(item: $selectedAsset) { ref in
                EntityDetailSheet(entityID: ref.id)
            }
            .confirmationDialog("删除 \(platform?.name ?? "")？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let platform, store.deletePlatform(platform) { dismiss() }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("平台下还有账户或资产时不能删除，先把它们移走。")
            }
        }
        .storageFailureAlert()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func content(_ platform: Platform) -> some View {
        let accounts = store.accounts(ofPlatform: platform.id)
        let assets = store.assets(ofPlatform: platform.id)

        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    PlatformTile(platform: platform, size: 76)
                        .shadow(color: platform.color.opacity(0.35), radius: 16, y: 8)
                    Text(platform.name)
                        .font(AtlasFont.hero)
                        .tracking(-0.6)
                        .foregroundStyle(AtlasColor.label)
                    if !platform.domain.isEmpty {
                        Text(platform.domain)
                            .font(.system(size: 13))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    Text(platform.category)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AtlasColor.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AtlasColor.surface, in: Capsule())
                }
                .padding(.top, 6)
                .staggerIn(0)

                if !accounts.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "账户 · \(accounts.count)")
                        SheetGroup {
                            ForEach(Array(accounts.enumerated()), id: \.element.id) { index, account in
                                if index > 0 { SheetDivider(inset: 16) }
                                Button {
                                    selectedAccount = account
                                } label: {
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(Mask.of(account.username.isEmpty ? "未填用户名" : account.username))
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Text(account.loginMethod.short)
                                                .font(.system(size: 12))
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                        Spacer(minLength: 8)
                                        IdentityDots(identities: store.identities(ofAccount: account))
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(AtlasColor.tertiary)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 50)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(RowButtonStyle())
                            }
                        }
                    }
                    .staggerIn(1)
                }

                if !assets.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "资产 · \(assets.count)")
                        SheetGroup {
                            ForEach(Array(assets.enumerated()), id: \.element.id) { index, asset in
                                if index > 0 { SheetDivider(inset: 16) }
                                Button {
                                    selectedAsset = EntityRef(id: asset.id)
                                } label: {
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
                    .staggerIn(2)
                }

                SheetGroup {
                    ValueRow(title: "编辑", tint: AtlasColor.tint) { showEdit = true }
                    SheetDivider()
                    ValueRow(
                        title: accounts.isEmpty && assets.isEmpty ? "删除" : "删除（先移走子项）",
                        tint: accounts.isEmpty && assets.isEmpty ? AtlasColor.danger : AtlasColor.tertiary
                    ) {
                        guard accounts.isEmpty && assets.isEmpty else { return }
                        confirmDelete = true
                    }
                }
                .staggerIn(3)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - 平台编辑器

struct PlatformEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Platform
    private let onFinish: () -> Void

    init(platform: Platform, onFinish: @escaping () -> Void = {}) {
        _draft = State(initialValue: platform)
        self.onFinish = onFinish
    }

    var body: some View {
        ZStack {
            AtlasBackdrop()
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 10) {
                        PlatformTile(platform: draft, size: 76)
                            .shadow(color: draft.color.opacity(0.3), radius: 16, y: 8)
                            .animation(AtlasMotion.smooth, value: draft.domain)
                        Text(draft.name.isEmpty ? "未命名" : draft.name)
                            .font(AtlasFont.h2)
                            .foregroundStyle(draft.name.isEmpty ? AtlasColor.tertiary : AtlasColor.label)
                    }
                    .padding(.top, 6)

                    SheetGroup {
                        EditField(label: "名称", text: $draft.name, placeholder: "平台名称")
                        SheetDivider()
                        EditField(
                            label: "域名",
                            text: $draft.domain,
                            placeholder: "example.com",
                            keyboard: .URL,
                            autocapitalize: .never
                        )
                        SheetDivider()
                        OptionRow(
                            title: "分类",
                            selection: $draft.category,
                            options: PlatformPreset.categories,
                            label: { $0 }
                        )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "备注")
                        SheetGroup {
                            NotesEditor(text: $draft.note, placeholder: "官网、客服、注意事项…")
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: draft.domain) { _, newValue in
            guard let preset = AutoDetect.platform(domain: newValue) else { return }
            if draft.name.trimmingCharacters(in: .whitespaces).isEmpty { draft.name = preset.name }
            draft.category = preset.category
            draft.hex = preset.hex
        }
        .onChange(of: draft.name) { _, newValue in
            guard draft.domain.isEmpty, let preset = AutoDetect.platform(name: newValue) else { return }
            draft.domain = preset.domain
            draft.category = preset.category
            draft.hex = preset.hex
        }
        .storageFailureAlert()
        .navigationTitle("平台资料")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
                    .foregroundStyle(AtlasColor.secondary)
            }
            ToolbarItem(placement: .confirmationAction) {
                SheetDoneButton(title: "保存") {
                    var result = draft
                    result.name = result.name.trimmingCharacters(in: .whitespaces)
                    if let preset = PlatformPreset.match(domain: result.domain) ?? PlatformPreset.match(name: result.name) {
                        result.hex = preset.hex
                    }
                    if store.upsert(result) { onFinish() }
                }
                .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

