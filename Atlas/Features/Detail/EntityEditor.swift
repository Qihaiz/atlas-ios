import SwiftUI

// MARK: - 添加：先选类型

struct AddSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let identityKinds: [NewKind] = [.email, .phone]
    private let structureKinds: [NewKind] = [.platform, .account]
    private let assetKinds: [NewKind] = [.card, .server, .subscription, .domain]

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasBackdrop()

                ScrollView {
                    VStack(spacing: 20) {
                        group("身份", identityKinds, 0)
                        group("结构", structureKinds, 1)
                        group("资产", assetKinds, 2)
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
                    value: "",
                    label: "",
                    skin: kind == .email ? .deepSea : .lime
                ),
                isNew: true
            ) { dismiss() }

        case .platform:
            PlatformEditor(platform: Platform(name: "", domain: "")) { dismiss() }

        case .account:
            if store.platforms.isEmpty {
                VStack(spacing: 18) {
                    Image(systemName: "square.grid.2x2").font(.largeTitle).foregroundStyle(AtlasColor.tint)
                    Text("先添加一个平台").font(.headline)
                    Text("账户需要知道属于哪个网站或服务。").font(.subheadline).foregroundStyle(AtlasColor.secondary)
                    NavigationLink(value: NewKind.platform) { Text("添加平台").padding() }.buttonStyle(.borderedProminent)
                }.padding().navigationTitle("新增账户")
            } else { AccountEditor(
                account: Account(platformID: store.platforms.first?.id ?? UUID()),
                isNew: true
            ) { dismiss() } }

        default:
            if let entityKind = kind.entityKind {
                EntityEditor(entity: Entity(kind: entityKind), isNew: true) { dismiss() }
            }
        }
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
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color(hex: kind.hex))
                            }
                            .frame(width: 36, height: 36)

                            Text(kind.title)
                                .font(AtlasFont.cell)
                                .foregroundStyle(AtlasColor.label)

                            Spacer(minLength: 8)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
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
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Entity
    private let isNew: Bool
    private let onFinish: () -> Void

    @State private var confirmDelete = false
    @State private var addedCount = 0
    @State private var showContinue = false

    init(entity: Entity, isNew: Bool, onFinish: @escaping () -> Void = {}) {
        var initial = entity
        if isNew && initial.expiry == nil { initial.expiryEnabled = false }
        _draft = State(initialValue: initial)
        self.isNew = isNew
        self.onFinish = onFinish
    }

    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && InputFormat.validAmount(draft.amount) && (draft.kind != .card || draft.last4.isEmpty || (draft.last4.count == 4 && draft.last4.allSatisfy(\.isASCII) && draft.last4.allSatisfy(\.isNumber)))
    }

    private var expiryBinding: Binding<Date> {
        Binding(
            get: { draft.expiry ?? Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date() },
            set: { draft.expiry = $0 }
        )
    }

    private var instanceOptions: [String] {
        var list = AutoDetect.instanceTypes(platformName: store.platform(draft.platformID)?.name ?? "")
        if !draft.brand.isEmpty, !list.contains(draft.brand) { list.insert(draft.brand, at: 0) }
        return list
    }

    /// 候选集按语义过滤：服务器只列云厂商，域名只列注册商，卡片只列支付/加密
    private var platformChoices: [Platform] {
        switch draft.kind {
        case .server:
            return store.platforms.filter { $0.category == "云服务" }
        case .domain:
            return store.platforms.filter { $0.category == "域名" }
        case .card:
            return store.platforms.filter { $0.category == "支付金融" || $0.category == "加密" }
        case .subscription:
            return store.platforms.sorted {
                let a = store.accounts(ofPlatform: $0.id).count
                let b = store.accounts(ofPlatform: $1.id).count
                if (a > 0) != (b > 0) { return a > 0 }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        }
    }

    private var platformEmptyHint: String {
        switch draft.kind {
        case .server: return "还没有云厂商平台，先去平台库加一个"
        case .domain: return "还没有注册商平台，先去平台库加一个"
        case .card: return "还没有发卡平台，先去平台库加一个"
        default: return "还没有平台"
        }
    }

    private var platformAccounts: [Account] {
        guard let id = draft.platformID else { return [] }
        return store.accounts(ofPlatform: id)
    }

    var body: some View {
        ZStack {
            AtlasBackdrop()

            ScrollView {
                VStack(spacing: 20) {
                    preview.staggerIn(0)
                    basicSection.staggerIn(1)
                    typeSection.staggerIn(2)
                    expirySection.staggerIn(3)
                    noteSection.staggerIn(4)
                    if !isNew { deleteSection.staggerIn(5) }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .storageFailureAlert()
        .onChange(of: draft.platformID) { _, _ in
            if let account = store.account(draft.accountID), account.platformID != draft.platformID { draft.accountID = nil }
            guard isNew, let platform = store.platform(draft.platformID) else { return }
            if draft.kind == .subscription && draft.amount.isEmpty {
                draft.currency = AutoDetect.currencyDefault(platformName: platform.name)
            }
            if draft.kind == .server, draft.brand.isEmpty {
                draft.brand = AutoDetect.instanceTypes(platformName: platform.name).first ?? ""
            }
        }
        .navigationTitle(isNew ? "新建\(draft.kind.title)" : "编辑\(draft.kind.title)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
                    .foregroundStyle(AtlasColor.secondary)
            }
            ToolbarItem(placement: .confirmationAction) {
                SheetDoneButton(title: "保存", action: save)
                    .disabled(!canSave || showContinue || store.storageBlocked)
                    .opacity(canSave ? 1 : 0.4)
            }
        }
        .overlay(alignment: .bottom) {
            if showContinue {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AtlasColor.green)
                    Text("已添加 \(addedCount) 个")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                    Spacer(minLength: 8)
                    Button("完成") { onFinish() }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AtlasColor.secondary)
                    Button("继续添加") { withAnimation(AtlasMotion.quick) { showContinue = false } }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AtlasColor.tint)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .confirmationDialog("删除这个资产？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if store.delete(draft) { onFinish() }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var preview: some View {
        VStack(spacing: 10) {
            if let platform = store.platform(draft.platformID) {
                PlatformTile(platform: platform, size: 72)
                    .shadow(color: platform.color.opacity(0.32), radius: 14, y: 6)
            } else {
                EntityBadge(kind: draft.kind, size: 72)
            }

            Text(draft.name.isEmpty ? "未命名" : draft.name)
                .font(AtlasFont.h2)
                .tracking(-0.4)
                .foregroundStyle(draft.name.isEmpty ? AtlasColor.tertiary : AtlasColor.label)

            if !draft.subtitle.isEmpty {
                Text(draft.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(AtlasColor.secondary)
            }

            StatusBadge(state: draft.expiryState, showsIcon: true)
        }
        .padding(.top, 6)
        .animation(AtlasMotion.smooth, value: draft.platformID)
    }

    private var basicSection: some View {
        SheetGroup {
            EditField(label: "名称", text: $draft.name, placeholder: placeholderName)
            SheetDivider()
            platformRow
            SheetDivider()
            accountRow
            SheetDivider()
            OptionRow(title: "状态", selection: $draft.status, options: EntityStatus.allCases, label: { $0.title })
        }
    }

    private var placeholderName: String {
        switch draft.kind {
        case .card: return "OneKey · 4321"
        case .server: return "Lightsail 东京"
        case .subscription: return "Claude Pro"
        case .domain: return "example.com"
        }
    }

    private var platformRow: some View {
        menuRow(
            "平台",
            store.platform(draft.platformID)?.name ?? "",
            placeholder: "选择平台"
        ) {
            Button("不关联") { draft.platformID = nil; draft.accountID = nil }
            ForEach(platformChoices) { platform in
                Button(platform.name) { draft.platformID = platform.id }
            }
            if !store.platforms.isEmpty && platformChoices.count < store.platforms.count {
                Menu("其他平台") { ForEach(store.platforms.filter { candidate in !platformChoices.contains(where: { $0.id == candidate.id }) }) { item in Button(item.name) { draft.platformID = item.id } } }
            }
        }
    }

    private var accountRow: some View {
        menuRow(
            "账户",
            store.account(draft.accountID)?.username ?? "",
            placeholder: "不关联"
        ) {
            Button("不关联") { draft.accountID = nil }
            ForEach(platformAccounts) { account in
                Button(account.username.isEmpty ? "未命名账户" : Mask.of(account.username)) {
                    draft.accountID = account.id
                }
            }
        }
    }

    @ViewBuilder
    private var typeSection: some View {
        switch draft.kind {
        case .card:
            SheetGroup {
                OptionRow(
                    title: "卡组织",
                    selection: $draft.brand,
                    options: ["Visa", "Mastercard", "银联", "Amex", "其他"],
                    label: { $0 },
                    placeholder: "选择"
                )
                SheetDivider()
                EditField(label: "后四位", text: $draft.last4, placeholder: "4321", keyboard: .numberPad)
                SheetDivider()
                EditField(label: "月费", text: $draft.amount, placeholder: "0", keyboard: .decimalPad)
                SheetDivider()
                currencyRow
            }

        case .server:
            VStack(spacing: 20) {
                SheetGroup {
                    OptionRow(
                        title: "区域",
                        selection: $draft.region,
                        options: [""] + RegionOption.all.map(\.label),
                        label: { $0 },
                        placeholder: "选择区域"
                    )
                    SheetDivider()
                    OptionRow(title: "实例类型", selection: $draft.brand, options: instanceOptions, label: { $0 }, placeholder: "选择")
                    SheetDivider()
                    EditField(label: "配置", text: $draft.spec, placeholder: "Linux / 2GB")
                    SheetDivider()
                    EditField(label: "月费", text: $draft.amount, placeholder: "5", keyboard: .decimalPad)
                    SheetDivider()
                    currencyRow
                    SheetDivider()
                    ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
                }
                nodesSection
            }

        case .subscription:
            SheetGroup {
                EditField(label: "金额", text: $draft.amount, placeholder: "20", keyboard: .decimalPad)
                SheetDivider()
                currencyRow
                SheetDivider()
                OptionRow(
                    title: "周期",
                    selection: $draft.cycle,
                    options: ["每月", "每季", "每年", "一次性"],
                    label: { $0 }
                )
                SheetDivider()
                menuRow("扣款卡", store.asset(draft.cardAssetID)?.name ?? "", placeholder: "不关联") {
                    Button("不关联") { draft.cardAssetID = nil }
                    ForEach(store.cards) { card in
                        Button(card.name) { draft.cardAssetID = card.id }
                    }
                }
                SheetDivider()
                ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
            }

        case .domain:
            SheetGroup {
                EditField(label: "年费", text: $draft.amount, placeholder: "0", keyboard: .decimalPad)
                SheetDivider()
                currencyRow
                SheetDivider()
                ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
            }
        }
    }

    private var currencyRow: some View {
        OptionRow(title: "币种", selection: $draft.currency,
                  options: Array(Set(["USD", "CNY", "HKD", "EUR", "JPY", "SGD", "GBP", "AUD", "CAD", draft.currency])).sorted(),
                  label: { $0 })
    }

    private func menuRow<M: View>(
        _ title: String,
        _ value: String,
        placeholder: String,
        @ViewBuilder menu: () -> M
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            Menu {
                menu()
            } label: {
                HStack(spacing: 5) {
                    Text(value.isEmpty ? placeholder : value)
                        .font(AtlasFont.cell)
                        .foregroundStyle(value.isEmpty ? AtlasColor.tertiary : AtlasColor.secondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
    }

    private var nodesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "节点 · \(draft.nodes.count)")
            SheetGroup {
                ForEach(Array(draft.nodes.enumerated()), id: \.element.id) { index, node in
                    if index > 0 { SheetDivider(inset: 16) }
                    HStack(spacing: 10) {
                        Menu {
                            ForEach(ProxyNode.protocols, id: \.self) { proto in
                                Button(proto) { draft.nodes[index].protocolName = proto }
                            }
                        } label: {
                            Text(node.protocolName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AtlasColor.tint)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AtlasColor.tint.opacity(0.14), in: Capsule())
                        }

                        TextField("端口", text: Binding(
                            get: { draft.nodes[index].port },
                            set: { draft.nodes[index].port = $0 }
                        ))
                        .font(AtlasFont.cell)
                        .keyboardType(.numberPad)
                        .frame(width: 64)

                        TextField("备注", text: Binding(
                            get: { draft.nodes[index].note },
                            set: { draft.nodes[index].note = $0 }
                        ))
                        .font(.system(size: 13))
                        .foregroundStyle(AtlasColor.secondary)

                        Spacer(minLength: 0)

                        Button {
                            withAnimation(AtlasMotion.smooth) { _ = draft.nodes.remove(at: index) }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 17))
                                .foregroundStyle(AtlasColor.danger.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                }

                if !draft.nodes.isEmpty { SheetDivider(inset: 16) }

                Button {
                    withAnimation(AtlasMotion.bounce) { draft.nodes.append(ProxyNode()) }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill").foregroundStyle(AtlasColor.tint)
                        Text("添加节点")
                            .font(AtlasFont.cell)
                            .foregroundStyle(AtlasColor.tint)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowButtonStyle())
            }
        }
    }

    @ViewBuilder
    private var expirySection: some View {
        SheetGroup {
            ToggleRow(title: "记录\(draft.kind.expiryLabel)", isOn: $draft.expiryEnabled)
            if draft.expiryEnabled {
                SheetDivider()
                DateRow(title: draft.kind.expiryLabel, date: expiryBinding)
                if draft.expiry != nil {
                    SheetDivider()
                    ValueRow(title: "到期状态", value: draft.expiryState.title)
                }
            }
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "备注")
            SheetGroup {
                NotesEditor(text: $draft.note, placeholder: "两步验证、找回方式、到期提醒…")
            }
        }
    }

    private var deleteSection: some View {
        SheetGroup {
            ValueRow(title: "删除这个\(draft.kind.title)", tint: AtlasColor.danger) {
                confirmDelete = true
            }
        }
    }

    private func save() {
        var result = draft
        result.name = result.name.trimmingCharacters(in: .whitespaces)
        if result.expiryEnabled && result.expiry == nil {
            result.expiry = Calendar.current.date(byAdding: .day, value: 30, to: Date())
        }
        guard store.upsert(result) else { return }

        if isNew {
            addedCount += 1
            showContinue = true
            var next = Entity(kind: result.kind)
            next.expiryEnabled = false
            draft = next
        } else {
            onFinish()
        }
    }
}




