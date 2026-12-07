import SwiftUI

// MARK: - 添加：先选类型

struct AddSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    var initialText: String = ""
    private let identityKinds: [NewKind] = [.account, .email, .phone, .note]
    private let structureKinds: [NewKind] = [.platform]
    private let assetKinds: [NewKind] = [.card, .server, .subscription, .domain]

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasBackdrop()

                ScrollView {
                    VStack(spacing: 20) {
                        group("记一条", identityKinds, 0)
                        group("资产", assetKinds, 1)
                        group("其他", structureKinds, 2)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("添加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("atlas.add.cancel")
                        .foregroundStyle(AtlasColor.secondary)
                }
            }
            .navigationDestination(for: NewKind.self) { kind in
                destination(kind)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    @ViewBuilder
    private func destination(_ kind: NewKind) -> some View {
        switch kind {
        case .email, .phone:
            IdentityEditorBody(
                identity: Identity(
                    kind: kind == .email ? .email : .phone,
                    value: initialText,
                    label: "",
                    skin: kind == .email ? .deepSea : .lime
                ),
                isNew: true
            ) { dismiss() }

        case .platform:
            PlatformEditor(platform: Platform(name: "", domain: "")) { dismiss() }

        case .account:
            AccountEditor(account: Account(platformID: UUID()), isNew: true, initialPlatformName: initialText) { dismiss() }

        default:
            if let entityKind = kind.entityKind {
                EntityEditor(entity: newAsset(entityKind), isNew: true) { dismiss() }
            }
        }
    }

    private func newAsset(_ kind: EntityKind) -> Entity {
        var result = Entity(kind: kind)
        result.name = initialText
        return result
    }

    private func group(_ title: String, _ kinds: [NewKind], _ index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: title)
            SheetGroup {
                ForEach(Array(kinds.enumerated()), id: \.element.id) { position, kind in
                    if position > 0 { SheetDivider(inset: 62) }
                    NavigationLink(value: kind) {
                        HStack(spacing: 13) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(hex: kind.hex).opacity(0.18))
                                Image(systemName: kind.symbol)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color(hex: kind.hex))
                            }
                            .frame(width: 36, height: 36)

                            Text(kind.title)
                                .font(AtlasFont.cell)
                                .foregroundStyle(AtlasColor.label)

                            Spacer(minLength: 8)

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                    .accessibilityIdentifier("atlas.new." + kind.rawValue)
                }
            }
        }
        .staggerIn(index)
    }
}

// MARK: - 资产编辑器

struct EntityEditor: View {
    @EnvironmentObject private var store: Store
    @State private var draft: Entity
    @State private var original: Entity
    private let isNew: Bool
    private let onFinish: () -> Void
    @State private var more = false
    @State private var showRelationship = false
    @State private var newPlatform: Platform?
    @State private var newAccount: Account?
    @State private var duplicatePrompt = false
    @State private var pendingContinue = false
    @State private var toast: String?

    init(entity: Entity, isNew: Bool, onFinish: @escaping () -> Void = {}) {
        var initial = entity
        if isNew && initial.expiry == nil { initial.expiryEnabled = false }
        _draft = State(initialValue: initial)
        _original = State(initialValue: initial)
        _more = State(initialValue: !isNew)
        self.isNew = isNew
        self.onFinish = onFinish
    }
    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && InputFormat.validAmount(draft.amount) && !store.storageBlocked
        && (draft.kind != .card || draft.last4.isEmpty || (draft.last4.count == 4 && draft.last4.allSatisfy(\.isASCII) && draft.last4.allSatisfy(\.isNumber)))
    }
    private var isDirty: Bool { draft != original || newPlatform != nil || newAccount != nil }
    private var selectedPlatform: Platform? { store.platform(draft.platformID) ?? newPlatform }
    private var selectedAccount: Account? { store.account(draft.accountID) ?? newAccount }
    private var platformAccounts: [Account] {
        store.accounts.filter { $0.platformID == draft.platformID } + (newAccount.map { [$0] } ?? [])
    }
    private var expiryBinding: Binding<Date> {
        Binding(get: { draft.expiry ?? Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date() }, set: { draft.expiry = $0 })
    }
    private var hasDuplicate: Bool {
        store.assets.contains { $0.id != draft.id && $0.kind == draft.kind && $0.name.caseInsensitiveCompare(draft.name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
    }
    var body: some View {
        ZStack {
            AtlasBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SheetGroup {
                        EditField(label: "名称", text: $draft.name, placeholder: draft.kind == .note ? "先记下你知道的内容" : "\(draft.kind.title)名称", identifier: "atlas.asset.name")
                        if original.kind == .note || isNew {
                            SheetDivider()
                            OptionRow(title: "类型", selection: $draft.kind, options: EntityKind.allCases, label: { $0.title })
                                .accessibilityIdentifier("atlas.asset.kind")
                        }
                    }
                    if draft.kind == .note {
                        Text("暂时不分类也可以。以后编辑这条记录，就能补充类型和关联。")
                            .font(.caption).foregroundStyle(AtlasColor.secondary)
                        if let suggestion = AssetKindSuggestion.suggest(for: draft.name) {
                            Button { draft.kind = suggestion } label: {
                                Label("看起来是\(suggestion.title)，改为\(suggestion.title)", systemImage: "sparkle")
                                    .font(.subheadline).frame(minHeight: 44)
                            }
                            .accessibilityIdentifier("atlas.asset.kindSuggestion")
                            .accessibilityValue(suggestion.title)
                        }
                        RecordNotesEditor(text: $draft.note)
                    }
                    if hasDuplicate {
                        Label("已有同名记录，保存时可以保留为独立记录。", systemImage: "info.circle")
                            .font(.caption).foregroundStyle(AtlasColor.orange)
                    }
                    DisclosureGroup(isExpanded: $more) {
                        VStack(alignment: .leading, spacing: 18) {
                            relationships
                            SheetGroup { OptionRow(title: "状态", selection: $draft.status, options: EntityStatus.allCases, label: { $0.title }) }
                            typeSection
                            if draft.kind.hasExpiry { expirySection }
                            if draft.kind != .note { RecordNotesEditor(text: $draft.note) }
                        }.padding(.top, 12)
                    } label: { Text("补充资料（选填）").font(.headline) }
                    .accessibilityIdentifier("atlas.editor.more")
                }.padding(18).padding(.bottom, 24)
            }.scrollDismissesKeyboard(.interactively)
                .accessibilityIdentifier("atlas.editor.scroll")
        }
        .navigationTitle(isNew ? "新建\(draft.kind.title)" : "编辑\(draft.kind.title)")
        .navigationBarTitleDisplayMode(.inline)
        .captureActions(isNew: isNew, isDirty: isDirty, canSave: canSave) { continueAdding in
            if hasDuplicate { pendingContinue = continueAdding; duplicatePrompt = true }
            else { save(continueAdding) }
        }
        .storageFailureAlert()
        .overlay { ToastBanner(text: toast) }
        .sheet(isPresented: $showRelationship) {
            InlineAssetRelationshipEditor { platform, account, platformIsNew in
                newPlatform = platformIsNew ? platform : nil
                newAccount = account
                draft.platformID = platform.id
                draft.accountID = account?.id
            }
        }
        .confirmationDialog("发现同名记录", isPresented: $duplicatePrompt, titleVisibility: .visible) {
            Button("仍保存为独立记录") { save(pendingContinue) }
            Button("返回检查", role: .cancel) {}
        } message: { Text("已有记录不会被覆盖或自动合并。") }
    }
    private var relationships: some View {
        SheetGroup {
            menuRow("平台", selectedPlatform?.name ?? "", placeholder: "不关联") {
                Button("不关联") { draft.platformID = nil; draft.accountID = nil; newPlatform = nil; newAccount = nil }
                ForEach(store.platforms) { platform in
                    Button(platform.name) {
                        draft.platformID = platform.id; draft.accountID = nil; newPlatform = nil; newAccount = nil
                    }
                }
            }
            SheetDivider()
            menuRow("账户", selectedAccount.map { Mask.of($0.username.isEmpty ? "未填用户名" : $0.username) } ?? "", placeholder: "不关联") {
                Button("不关联") { draft.accountID = nil; newAccount = nil }
                ForEach(platformAccounts) { account in
                    Button(account.username.isEmpty ? "未填用户名" : Mask.of(account.username)) { draft.accountID = account.id; if newAccount?.id != account.id { newAccount = nil } }
                }
            }
            SheetDivider()
            Button { showRelationship = true } label: {
                Label("新建平台或账户并关联", systemImage: "plus.circle")
                    .font(AtlasFont.cell).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).padding(.horizontal, 16)
            }.accessibilityIdentifier("atlas.asset.addRelationship")
        }
    }
    @ViewBuilder private var typeSection: some View {
        switch draft.kind {
        case .card:
            SheetGroup {
                OptionRow(title: "卡组织", selection: $draft.brand, options: ["", "Visa", "Mastercard", "银联", "Amex", "其他"], label: { $0 }, placeholder: "选填")
                SheetDivider()
                EditField(label: "后四位", text: $draft.last4, placeholder: "4321（选填）", keyboard: .numberPad)
                SheetDivider()
                EditField(label: "月费", text: $draft.amount, placeholder: "未知可留空", keyboard: .decimalPad)
                SheetDivider(); currencyRow
            }
        case .server:
            VStack(spacing: 18) {
                SheetGroup {
                    OptionRow(title: "区域", selection: $draft.region, options: [""] + RegionOption.all.map(\.label), label: { $0 }, placeholder: "选填")
                    SheetDivider()
                    EditField(label: "实例类型", text: $draft.brand, placeholder: "选填")
                    SheetDivider()
                    EditField(label: "配置", text: $draft.spec, placeholder: "Linux / 2GB（选填）")
                    SheetDivider()
                    EditField(label: "月费", text: $draft.amount, placeholder: "未知可留空", keyboard: .decimalPad)
                    SheetDivider(); currencyRow
                    SheetDivider(); ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
                }
                nodesSection
            }
        case .subscription:
            SheetGroup {
                EditField(label: "金额", text: $draft.amount, placeholder: "未知可留空", keyboard: .decimalPad)
                SheetDivider(); currencyRow
                SheetDivider()
                OptionRow(title: "周期", selection: $draft.cycle, options: ["每月", "每季", "每年", "一次性"], label: { $0 })
                SheetDivider()
                menuRow("扣款卡", store.asset(draft.cardAssetID)?.name ?? "", placeholder: "不关联") {
                    Button("不关联") { draft.cardAssetID = nil }
                    ForEach(store.cards.filter { $0.id != draft.id }) { card in Button(card.name) { draft.cardAssetID = card.id } }
                }
                SheetDivider(); ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
            }
        case .domain:
            SheetGroup {
                EditField(label: "年费", text: $draft.amount, placeholder: "未知可留空", keyboard: .decimalPad)
                SheetDivider(); currencyRow
                SheetDivider(); ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
            }
        case .note: EmptyView()
        }
    }
    private var currencyRow: some View {
        OptionRow(title: "币种", selection: $draft.currency,
                  options: Array(Set(["USD", "CNY", "HKD", "EUR", "JPY", "SGD", "GBP", "AUD", "CAD", draft.currency])).sorted(), label: { $0 })
    }
    private func menuRow<M: View>(_ title: String, _ value: String, placeholder: String, @ViewBuilder menu: () -> M) -> some View {
        Menu { menu() } label: {
            HStack(spacing: 10) {
                Text(title).foregroundStyle(AtlasColor.label)
                Spacer(minLength: 8)
                Text(value.isEmpty ? placeholder : value).foregroundStyle(AtlasColor.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }.font(AtlasFont.cell).padding(.horizontal, 16).padding(.vertical, 8)
                .frame(minHeight: AtlasSpace.row).contentShape(Rectangle())
        }.accessibilityLabel(title).accessibilityValue(value.isEmpty ? placeholder : value)
    }
    private var nodesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "节点 · \(draft.nodes.count)")
            SheetGroup {
                ForEach(draft.nodes) { node in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Menu(node.protocolName) {
                                ForEach(ProxyNode.protocols, id: \.self) { proto in
                                    Button(proto) { updateNode(node.id) { $0.protocolName = proto } }
                                }
                            }.frame(minHeight: 44).accessibilityLabel("节点协议")
                            Spacer()
                            Button(role: .destructive) { draft.nodes.removeAll { $0.id == node.id } } label: {
                                Image(systemName: "minus.circle.fill").frame(width: 44, height: 44)
                            }.accessibilityLabel("删除节点")
                                .accessibilityIdentifier("atlas.node.delete." + node.id.uuidString)
                        }
                        TextField("端口", text: nodeBinding(node.id, \.port)).keyboardType(.numberPad).accessibilityLabel("节点端口")
                            .accessibilityIdentifier("atlas.node.port." + node.id.uuidString)
                        TextField("备注", text: nodeBinding(node.id, \.note)).accessibilityLabel("节点备注")
                    }.padding(16)
                    SheetDivider()
                }
                Button { draft.nodes.append(ProxyNode()) } label: {
                    Label("添加节点", systemImage: "plus.circle").font(AtlasFont.cell)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).padding(.horizontal, 16)
                }
                .accessibilityIdentifier("atlas.node.add")
            }
        }
    }
    private func updateNode(_ id: UUID, change: (inout ProxyNode) -> Void) {
        guard let index = draft.nodes.firstIndex(where: { $0.id == id }) else { return }
        change(&draft.nodes[index])
    }
    private func nodeBinding(_ id: UUID, _ keyPath: WritableKeyPath<ProxyNode, String>) -> Binding<String> {
        Binding(get: { draft.nodes.first { $0.id == id }?[keyPath: keyPath] ?? "" },
                set: { value in updateNode(id) { $0[keyPath: keyPath] = value } })
    }
    private var expirySection: some View {
        SheetGroup {
            ToggleRow(title: "记录\(draft.kind.expiryLabel)", isOn: $draft.expiryEnabled)
            if draft.expiryEnabled {
                SheetDivider(); DateRow(title: draft.kind.expiryLabel, date: expiryBinding)
            }
        }
    }
    private func save(_ continueAdding: Bool) {
        var result = draft
        result.name = result.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if isNew { result.id = UUID(); result.createdAt = Date() }
        if result.kind == .note { result.expiryEnabled = false }
        if result.expiryEnabled && result.expiry == nil { result.expiry = Calendar.current.date(byAdding: .day, value: 30, to: Date()) }
        guard store.saveAsset(result, newPlatform: newPlatform, newAccount: newAccount) else { return }
        if isNew && continueAdding {
            var next = Entity(kind: result.kind); next.expiryEnabled = false
            draft = next; original = next; newPlatform = nil; newAccount = nil
            flashToast($toast, "已保存，可以继续记录")
        } else { onFinish() }
    }
}

/// The inline relationship only returns a draft; the asset save commits all records together.
struct InlineAssetRelationshipEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let onSelect: (Platform, Account?, Bool) -> Void
    @State private var name = ""
    @State private var domain = ""
    @State private var selectedID: UUID?
    @State private var includeAccount = true
    @State private var username = ""
    @State private var discard = false
    @State private var message: String?
    @State private var duplicateAccount = false
    private var dirty: Bool { !name.isEmpty || !username.isEmpty }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    PlatformNameInput(name: $name, domain: $domain, identifier: "atlas.inlineAsset.platformName") { selectedID = $0.id }
                    SheetGroup {
                        ToggleRow(title: "同时新建账户", isOn: $includeAccount)
                        if includeAccount { EditField(label: "用户名", text: $username, placeholder: "选填", autocapitalize: .never, identifier: "atlas.inlineAsset.username") }
                    }
                    if let message { Text(message).font(.caption).foregroundStyle(AtlasColor.orange) }
                    Text("这些信息先保留在当前草稿，保存记录时一起保存。").font(.caption).foregroundStyle(AtlasColor.secondary)
                }.padding(18)
            }
            .background(AtlasBackdrop()).navigationTitle("添加关联")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { if dirty { discard = true } else { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入") { apply() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("atlas.inlineAsset.confirm")
                }
            }
        }.interactiveDismissDisabled(dirty)
        .confirmationDialog("已有相同用户名的账户", isPresented: $duplicateAccount, titleVisibility: .visible) {
            Button("仍新建独立账户") { apply(allowDuplicate: true) }
            Button("返回检查", role: .cancel) {}
        } message: { Text("这会新建一条独立账户，不会合并或覆盖已有记录。") }
        .confirmationDialog("放弃未保存的关联？", isPresented: $discard) {
            Button("放弃修改", role: .destructive) { dismiss() }
            Button("继续编辑", role: .cancel) {}
        }
    }
    private func apply(allowDuplicate: Bool = false) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidates = store.platforms.filter { $0.name.caseInsensitiveCompare(clean) == .orderedSame }
        let selected = candidates.first { $0.id == selectedID }
        if candidates.count > 1 && selected == nil {
            message = "已有多个同名平台，请从上方建议中明确选择。"
            return
        }
        let existing = selected ?? candidates.first
        if !allowDuplicate, includeAccount, let existing,
           !store.duplicateAccounts(platformID: existing.id, username: username).isEmpty {
            duplicateAccount = true
            return
        }
        let preset = AutoDetect.platform(name: clean) ?? AutoDetect.platform(domain: domain)
        let platform = existing ?? Platform(name: clean, domain: domain, category: preset?.category ?? "其他", hex: preset?.hex ?? 0x8E8E93)
        var account: Account?
        if includeAccount { account = Account(platformID: platform.id); account?.username = username.trimmingCharacters(in: .whitespacesAndNewlines) }
        onSelect(platform, account, existing == nil)
        dismiss()
    }
}
