import SwiftUI

// MARK: - 添加：先选类型

struct AddSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        group("身份", kinds: [.email, .phone], index: 0)
                        group("资产", kinds: [.card, .server, .subscription, .cloudAccount, .domain], index: 1)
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
                if let entityKind = kind.entityKind {
                    EntityEditor(entity: Entity(kind: entityKind), isNew: true) { dismiss() }
                } else {
                    IdentityEditorBody(
                        identity: Identity(
                            kind: kind == .email ? .email : .phone,
                            value: "",
                            label: "",
                            skin: kind == .email ? .deepSea : .lime
                        ),
                        isNew: true
                    ) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func group(_ title: String, kinds: [NewKind], index: Int) -> some View {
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
                }
            }
        }
        .staggerIn(index)
    }
}

// MARK: - 实体编辑器（按类型给不同表单）

struct EntityEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Entity
    private let isNew: Bool
    private let onFinish: () -> Void

    @State private var confirmDelete = false
    @State private var newProtocol = "vless"
    @State private var newPort = ""

    init(entity: Entity, isNew: Bool, onFinish: @escaping () -> Void = {}) {
        _draft = State(initialValue: entity)
        self.isNew = isNew
        self.onFinish = onFinish
    }

    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var expiryBinding: Binding<Date> {
        Binding(
            get: { draft.expiry ?? Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date() },
            set: { draft.expiry = $0 }
        )
    }

    var body: some View {
        ZStack {
            AtlasColor.bg.ignoresSafeArea()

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
        .navigationTitle(isNew ? "新建\(draft.kind.title)" : "编辑\(draft.kind.title)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
                    .foregroundStyle(AtlasColor.secondary)
            }
            ToolbarItem(placement: .confirmationAction) {
                SheetDoneButton(title: "保存", action: save)
                    .disabled(!canSave)
                    .opacity(canSave ? 1 : 0.4)
            }
        }
        .confirmationDialog("删除这个\(draft.kind.title)？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                store.delete(draft)
                onFinish()
            }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: 顶部预览

    private var preview: some View {
        VStack(spacing: 10) {
            Group {
                if draft.kind == .subscription,
                   let node = store.appNodes.first(where: { $0.name == draft.serviceName }) {
                    AppTile(name: node.name, domain: node.domain, hex: node.hex, size: 76)
                } else if let flag = draft.region.split(separator: " ").first, draft.kind == .server {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(AtlasColor.surface2)
                        Text(String(flag))
                            .font(.system(size: 40))
                    }
                    .frame(width: 76, height: 76)
                } else {
                    EntityBadge(kind: draft.kind, size: 76)
                }
            }
            .shadow(color: draft.kind.color.opacity(0.35), radius: 16, y: 8)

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
        .animation(AtlasMotion.smooth, value: draft.kind)
        .animation(AtlasMotion.smooth, value: draft.region)
    }

    // MARK: 基础

    private var basicSection: some View {
        SheetGroup {
            EditField(label: "名称", text: $draft.name, placeholder: placeholderName)
            if draft.kind != .subscription {
                SheetDivider()
                OptionRow(
                    title: "状态",
                    selection: $draft.status,
                    options: EntityStatus.allCases,
                    label: { $0.title }
                )
            }
        }
    }

    private var placeholderName: String {
        switch draft.kind {
        case .card: return "OneKey · 4321"
        case .server: return "Lightsail 东京"
        case .subscription: return "Claude Pro"
        case .cloudAccount: return "AWS"
        case .domain: return "example.com"
        }
    }

    // MARK: 分类型

    @ViewBuilder
    private var typeSection: some View {
        switch draft.kind {
        case .card:
            SheetGroup {
                EditField(label: "发卡平台", text: $draft.platform, placeholder: "OneKey / Depay / 招商银行")
                SheetDivider()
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
            }

        case .server:
            VStack(spacing: 20) {
                SheetGroup {
                    cloudAccountRow
                    SheetDivider()
                    OptionRow(
                        title: "区域",
                        selection: $draft.region,
                        options: ["", ] + RegionOption.all.map(\.label),
                        label: { $0 },
                        placeholder: "选择区域"
                    )
                    SheetDivider()
                    EditField(label: "实例类型", text: $draft.brand, placeholder: "Lightsail / EC2 / 独立服务器")
                    SheetDivider()
                    EditField(label: "配置", text: $draft.spec, placeholder: "Linux / 2GB")
                    SheetDivider()
                    EditField(label: "月费", text: $draft.amount, placeholder: "5", keyboard: .decimalPad)
                    SheetDivider()
                    ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
                }
                nodesSection
            }

        case .subscription:
            SheetGroup {
                OptionRow(
                    title: "服务",
                    selection: $draft.serviceName,
                    options: [""] + store.appNodes.map(\.name),
                    label: { $0 },
                    placeholder: "选择网站或 App"
                )
                SheetDivider()
                EditField(label: "金额", text: $draft.amount, placeholder: "20", keyboard: .decimalPad)
                SheetDivider()
                OptionRow(
                    title: "币种",
                    selection: $draft.currency,
                    options: ["USD", "CNY", "HKD", "EUR", "JPY", "SGD"],
                    label: { $0 }
                )
                SheetDivider()
                OptionRow(
                    title: "周期",
                    selection: $draft.cycle,
                    options: ["每月", "每季", "每年", "一次性"],
                    label: { $0 }
                )
                SheetDivider()
                cardPickerRow
                SheetDivider()
                ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
            }

        case .cloudAccount:
            SheetGroup {
                EditField(label: "厂商", text: $draft.platform, placeholder: "Amazon Web Services")
                SheetDivider()
                OptionRow(
                    title: "区域",
                    selection: $draft.region,
                    options: [""] + RegionOption.all.map(\.label),
                    label: { $0 },
                    placeholder: "选择区域"
                )
                SheetDivider()
                identityPickerRow
            }

        case .domain:
            SheetGroup {
                EditField(label: "注册商", text: $draft.platform, placeholder: "Cloudflare / Namecheap")
                SheetDivider()
                ToggleRow(title: "自动续费", isOn: $draft.autoRenew)
            }
        }
    }

    private var cloudAccountRow: some View {
        HStack(spacing: 10) {
            Text("云账户")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            Menu {
                Button("不关联") { draft.cloudAccountID = nil }
                ForEach(store.cloudAccounts) { account in
                    Button(account.name) { draft.cloudAccountID = account.id }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(cloudLabel)
                        .font(AtlasFont.cell)
                        .foregroundStyle(AtlasColor.secondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: AtlasSpace.row)
    }

    private var cloudLabel: String {
        guard let account = store.entity(draft.cloudAccountID) else { return "不关联" }
        return account.name
    }

    private var identityPickerRow: some View {
        HStack(spacing: 10) {
            Text("注册邮箱")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            Menu {
                Button("不关联") { draft.accountIdentityID = nil }
                ForEach(store.identities) { identity in
                    Button(identity.value) { draft.accountIdentityID = identity.id }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(identityLabel)
                        .font(AtlasFont.cell)
                        .foregroundStyle(AtlasColor.secondary)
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

    private var identityLabel: String {
        guard let id = draft.accountIdentityID,
              let identity = store.identities.first(where: { $0.id == id }) else { return "不关联" }
        return identity.value
    }

    private var cardPickerRow: some View {
        HStack(spacing: 10) {
            Text("扣款卡")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
            Spacer(minLength: 8)
            Menu {
                Button("不关联") { draft.cardEntityID = nil }
                ForEach(store.cards) { card in
                    Button(card.name) { draft.cardEntityID = card.id }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(cardLabel)
                        .font(AtlasFont.cell)
                        .foregroundStyle(AtlasColor.secondary)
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

    private var cardLabel: String {
        guard let card = store.entity(draft.cardEntityID) else { return "不关联" }
        return card.name
    }

    // MARK: 节点（服务器子项）

    private var nodesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SheetHeader(title: "节点 · \(draft.nodes.count)")
                Spacer()
            }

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
                        .frame(width: 70)

                        TextField("备注", text: Binding(
                            get: { draft.nodes[index].note },
                            set: { draft.nodes[index].note = $0 }
                        ))
                        .font(.system(size: 14))
                        .foregroundStyle(AtlasColor.secondary)

                        Spacer(minLength: 0)

                        Button {
                            withAnimation(AtlasMotion.smooth) {
                                _ = draft.nodes.remove(at: index)
                            }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 18))
                                .foregroundStyle(AtlasColor.danger.opacity(0.8))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                }

                if !draft.nodes.isEmpty { SheetDivider(inset: 16) }

                Button {
                    withAnimation(AtlasMotion.bounce) {
                        var node = ProxyNode()
                        node.protocolName = "vless"
                        draft.nodes.append(node)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(AtlasColor.tint)
                        Text("添加节点")
                            .font(AtlasFont.cell)
                            .foregroundStyle(AtlasColor.tint)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowButtonStyle())
            }
        }
    }

    // MARK: 到期

    @ViewBuilder
    private var expirySection: some View {
        if draft.kind == .card {
            SheetGroup {
                DateRow(title: "有效期", date: expiryBinding, components: .date)
                SheetDivider()
                if let expiry = draft.expiry {
                    ValueRow(title: "剩余", value: ExpiryState(date: expiry).title)
                }
            }
        } else if draft.kind.hasExpiry {
            SheetGroup {
                ToggleRow(title: "记录\(draft.kind.expiryLabel)", isOn: $draft.expiryEnabled)
                if draft.expiryEnabled {
                    SheetDivider()
                    DateRow(title: draft.kind.expiryLabel, date: expiryBinding)
                    SheetDivider()
                    ValueRow(title: "状态", value: draft.expiryState.title)
                }
            }
        }
    }

    // MARK: 备注

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: "备注")
            SheetGroup {
                NotesEditor(text: $draft.note, placeholder: "两步验证、到期提醒、找回方式…")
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

    // MARK: 保存

    private func save() {
        var result = draft
        result.name = result.name.trimmingCharacters(in: .whitespaces)
        if result.kind == .card, result.expiry == nil {
            result.expiry = Calendar.current.date(byAdding: .year, value: 2, to: Date())
        }
        if result.kind.hasExpiry, result.expiry == nil {
            result.expiry = Calendar.current.date(byAdding: .day, value: 30, to: Date())
        }
        store.upsert(result)
        onFinish()
    }
}




