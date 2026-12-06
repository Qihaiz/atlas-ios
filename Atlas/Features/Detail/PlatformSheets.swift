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
        .undoFeedback()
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
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("平台颜色")
                        .accessibilityValue(String(format: "#%06X", platform.hex))
                        .accessibilityIdentifier("atlas.platform.savedColor")
                    Text(platform.name)
                        .font(AtlasFont.hero)
                        .tracking(-0.6)
                        .foregroundStyle(AtlasColor.label)
                    if !platform.domain.isEmpty {
                        Text(platform.domain)
                            .font(.caption)
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    Text(platform.category)
                        .font(.caption2.weight(.semibold))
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
                                                .font(.caption)
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                        Spacer(minLength: 8)
                                        IdentityDots(identities: store.identities(ofAccount: account))
                                        Image(systemName: "chevron.right")
                                            .font(.caption2.weight(.semibold))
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
                    .staggerIn(2)
                }

                RecordNotes(text: platform.note)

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
    @State private var draft: Platform
    @State private var original: Platform
    private let onFinish: () -> Void
    @State private var more = false
    @State private var duplicatePrompt = false
    @State private var pendingContinue = false
    @State private var toast: String?
    @State private var colorEdited = false
    init(platform: Platform, onFinish: @escaping () -> Void = {}) {
        _draft = State(initialValue: platform)
        _original = State(initialValue: platform)
        self.onFinish = onFinish
    }
    private var isNew: Bool { !store.platforms.contains { $0.id == original.id } }
    private var canSave: Bool { !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.storageBlocked }
    private var hasDuplicate: Bool {
        store.platforms.contains { $0.id != draft.id && ($0.name.caseInsensitiveCompare(draft.name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame || (!draft.domain.isEmpty && $0.domain.caseInsensitiveCompare(draft.domain) == .orderedSame)) }
    }
    var body: some View {
        ZStack {
            AtlasBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SheetGroup { EditField(label: "名称", text: $draft.name, placeholder: "平台名称", identifier: "atlas.platform.name") }
                    DisclosureGroup(isExpanded: $more) {
                        VStack(spacing: 18) {
                            SheetGroup {
                                EditField(label: "域名", text: $draft.domain, placeholder: "example.com（选填）", keyboard: .URL, autocapitalize: .never, identifier: "atlas.platform.domain")
                                SheetDivider()
                                OptionRow(title: "分类", selection: $draft.category, options: PlatformPreset.categories, label: { $0 })
                            }
                            colorPicker
                            RecordNotesEditor(text: $draft.note)
                        }.padding(.top, 12)
                    } label: { Text("补充资料（选填）").font(.headline) }
                    .accessibilityIdentifier("atlas.editor.more")
                }.padding(18)
            }.scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("平台资料").navigationBarTitleDisplayMode(.inline)
        .captureActions(isNew: isNew, isDirty: draft != original, canSave: canSave) { continueAdding in
            if hasDuplicate { pendingContinue = continueAdding; duplicatePrompt = true }
            else { save(continueAdding) }
        }
        .onAppear { more = !isNew; suggestInitialColor() }
        .onChange(of: draft.name) { _, _ in suggestInitialColor() }
        .onChange(of: draft.domain) { _, _ in suggestInitialColor() }
        .storageFailureAlert().overlay { ToastBanner(text: toast) }
        .confirmationDialog("已有相似平台", isPresented: $duplicatePrompt, titleVisibility: .visible) {
            Button("仍保存为独立平台") { save(pendingContinue) }
            Button("返回检查", role: .cancel) {}
        } message: { Text("同名或同域名的已有平台不会被合并。") }
    }
    private var colorPicker: some View {
        SheetGroup {
            HStack {
                Text("颜色").font(AtlasFont.cell)
                Spacer()
                Circle().fill(Color(hex: draft.hex)).frame(width: 24, height: 24)
            }
            .padding(16)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("平台颜色")
            .accessibilityValue(String(format: "#%06X", draft.hex))
            .accessibilityIdentifier("atlas.platform.color")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 12)], spacing: 12) {
                ForEach(AtlasSkin.all) { item in
                    Button {
                        draft.hex = item.hex
                        colorEdited = true
                    } label: {
                        Circle().fill(item.color).frame(width: 32, height: 32)
                            .overlay { Circle().strokeBorder(draft.hex == item.hex ? Color.white : Color.clear, lineWidth: 2) }
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("平台颜色 \(item.name)")
                    .accessibilityValue(String(format: "#%06X", item.hex))
                    .accessibilityAddTraits(draft.hex == item.hex ? .isSelected : [])
                    .accessibilityIdentifier("atlas.platform.color." + item.id)
                }
            }.padding(.horizontal, 16).padding(.bottom, 16)
        }
    }
    private func suggestInitialColor() {
        // Suggestions apply only to a new draft until the user chooses a color.
        // Editing a note or domain must never replace the existing platform color.
        guard isNew, !colorEdited else { return }
        let preset = PlatformPreset.match(domain: draft.domain) ?? PlatformPreset.match(name: draft.name)
        draft.hex = preset?.hex ?? original.hex
    }
    private func save(_ continueAdding: Bool) {
        let creating = isNew
        var result = draft
        result.name = result.name.trimmingCharacters(in: .whitespacesAndNewlines)
        result.domain = InputFormat.domain(result.domain)
        if creating, result.domain.isEmpty, let preset = PlatformPreset.match(name: result.name) {
            result.domain = preset.domain
        }
        if creating { result.id = UUID(); result.createdAt = Date() }
        guard store.upsert(result) else { return }
        if creating && continueAdding {
            draft = Platform(name: ""); original = draft; colorEdited = false
            flashToast($toast, "已保存，可以继续记录")
        } else { onFinish() }
    }
}
