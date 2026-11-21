import SwiftUI

// MARK: - 网站 / App 详情（对应图五）

struct AppDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let ownerLabel: String
    @State private var nameKey: String
    @State private var fallback: LinkedApp
    @State private var showEdit = false
    @State private var confirmDelete = false

    init(app: LinkedApp, owner: String) {
        _nameKey = State(initialValue: app.name)
        _fallback = State(initialValue: app)
        self.ownerLabel = owner
    }

    private var node: AppNode? {
        store.appNodes.first { $0.name == nameKey }
    }

    private var display: LinkedApp {
        if let node, let first = node.identities.first?.linked.first(where: { $0.name == node.name }) {
            return first
        }
        return fallback
    }

    private var boundIdentities: [Identity] {
        node?.identities ?? []
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        header
                            .staggerIn(0)

                        section("绑定的邮箱与手机号") {
                            if boundIdentities.isEmpty {
                                Text("还没有绑定任何身份")
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 16)
                                    .frame(height: 54)
                            } else {
                                ForEach(Array(boundIdentities.enumerated()), id: \.element.id) { index, identity in
                                    if index > 0 { SheetDivider(inset: 68) }
                                    HStack(spacing: 13) {
                                        IdentityBadge(identity: identity, size: 40)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(identity.label.isEmpty ? identity.value : identity.label)
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Text(identity.value)
                                                .font(.system(size: 13))
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 62)
                                }
                            }
                        }
                        .staggerIn(1)

                        SheetGroup {
                            ValueRow(title: "编辑", tint: AtlasColor.tint) { showEdit = true }
                            SheetDivider()
                            ValueRow(title: "删除", tint: AtlasColor.danger) { confirmDelete = true }
                        }
                        .staggerIn(2)

                        Text("删除后，它不会影响那个网站上的账号，只是少了这条记录。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(AtlasColor.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .staggerIn(3)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(display.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showEdit) {
                AppEditSheet(app: display)
            }
            .confirmationDialog("删除 \(display.name)？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    withAnimation(AtlasMotion.smooth) {
                        store.deleteApp(named: nameKey)
                    }
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("只删除这条记录，不影响你在那个网站上的账号。")
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private var header: some View {
        VStack(spacing: 10) {
            AppTile(app: display, size: 84)
                .shadow(color: display.color.opacity(0.4), radius: 18, y: 10)
            Text(display.name)
                .font(AtlasFont.hero)
                .tracking(-0.75)
                .foregroundStyle(AtlasColor.label)
            if !display.domain.isEmpty {
                Text(display.domain)
                    .font(.system(size: 14))
                    .foregroundStyle(AtlasColor.secondary)
            }
            if !display.category.isEmpty {
                Text(display.category)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AtlasColor.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(AtlasColor.surface, in: Capsule())
            }
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetHeader(title: title)
            SheetGroup { content() }
        }
    }
}

// MARK: - 编辑网站（对应图六）

struct AppEditSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let originalName: String

    @State private var name: String
    @State private var domain: String
    @State private var category: String
    @State private var handle: String
    @State private var notes: String
    @State private var bound: Set<UUID>

    init(app: LinkedApp) {
        self.originalName = app.name
        _name = State(initialValue: app.name)
        _domain = State(initialValue: app.domain)
        _category = State(initialValue: app.category)
        _handle = State(initialValue: app.handle)
        _notes = State(initialValue: app.note)
        _bound = State(initialValue: [])
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        preview
                            .staggerIn(0)

                        SheetGroup {
                            EditField(label: "名称", text: $name, placeholder: "GitHub、淘宝、微信…")
                            SheetDivider()
                            EditField(
                                label: "网址",
                                text: $domain,
                                placeholder: "选填，用来显示图标",
                                keyboard: .URL,
                                autocapitalize: .never
                            )
                            SheetDivider()
                            categoryRow
                            SheetDivider()
                            EditField(
                                label: "账号名",
                                text: $handle,
                                placeholder: "选填，用户名或 UID",
                                autocapitalize: .never
                            )
                        }
                        .staggerIn(1)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "绑定到")
                            SheetGroup {
                                ForEach(Array(store.identities.enumerated()), id: \.element.id) { index, identity in
                                    if index > 0 { SheetDivider(inset: 68) }
                                    bindingRow(identity)
                                }
                            }
                        }
                        .staggerIn(2)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "备注")
                            SheetGroup {
                                NotesEditor(text: $notes, placeholder: "是否开了两步验证、会员到期日")
                            }
                        }
                        .staggerIn(3)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("编辑网站")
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
        }
        .onAppear {
            bound = store.bindings(of: originalName)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private var preview: some View {
        VStack(spacing: 10) {
            AppTile(
                name: name.isEmpty ? "?" : name,
                domain: domain,
                hex: AppPreset.match(name: name)?.hex ?? AppPreset.match(domain: domain)?.hex ?? 0x8E8E93,
                size: 84
            )
            Text(name.isEmpty ? "新网站或 App" : name)
                .font(AtlasFont.h2)
                .tracking(-0.44)
                .foregroundStyle(name.isEmpty ? AtlasColor.tertiary : AtlasColor.label)
        }
        .padding(.top, 8)
        .animation(AtlasMotion.smooth, value: name)
    }

    private var categoryRow: some View {
        HStack(spacing: 12) {
            Text("分类")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .frame(width: 76, alignment: .leading)

            Spacer(minLength: 8)

            Menu {
                ForEach(AppCategory.all, id: \.self) { item in
                    Button {
                        withAnimation(AtlasMotion.quick) { category = item }
                    } label: {
                        if item == category {
                            Label(item, systemImage: "checkmark")
                        } else {
                            Text(item)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(category)
                        .font(AtlasFont.cell)
                        .foregroundStyle(AtlasColor.secondary)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 54)
    }

    private func bindingRow(_ identity: Identity) -> some View {
        HStack(spacing: 13) {
            IdentityBadge(identity: identity, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(identity.label.isEmpty ? identity.value : identity.label)
                    .font(AtlasFont.cell)
                    .foregroundStyle(AtlasColor.label)
                Text(identity.value)
                    .font(.system(size: 13))
                    .foregroundStyle(AtlasColor.secondary)
            }

            Spacer(minLength: 8)

            Toggle("", isOn: Binding(
                get: { bound.contains(identity.id) },
                set: { newValue in
                    withAnimation(AtlasMotion.bounce) {
                        if newValue { bound.insert(identity.id) } else { bound.remove(identity.id) }
                    }
                }
            ))
            .labelsHidden()
            .tint(Color(hex: 0x30D158))
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 62)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedDomain = domain.trimmingCharacters(in: .whitespaces)

        store.updateApp(
            originalName: originalName,
            name: trimmedName,
            domain: trimmedDomain,
            category: category,
            handle: handle,
            note: notes
        )

        let template = LinkedApp(
            name: trimmedName,
            domain: trimmedDomain,
            hex: AppPreset.match(name: trimmedName)?.hex ?? AppPreset.match(domain: trimmedDomain)?.hex ?? 0x8E8E93,
            category: category,
            handle: handle,
            note: notes
        )

        for identity in store.identities {
            store.setBinding(
                appName: trimmedName,
                template: template,
                identityID: identity.id,
                isOn: bound.contains(identity.id)
            )
        }

        dismiss()
    }
}

// MARK: - 实体（卡片 / 服务器 / 订阅）详情

struct RecordDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let original: EntityRecord

    @State private var title: String
    @State private var subtitle: String
    @State private var group: String
    @State private var note: String
    @State private var confirmDelete = false

    init(record: EntityRecord) {
        self.original = record
        _title = State(initialValue: record.title)
        _subtitle = State(initialValue: record.subtitle)
        _group = State(initialValue: record.group)
        _note = State(initialValue: record.note)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        VStack(spacing: 10) {
                            Image(systemName: original.symbol)
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundStyle(original.color)
                                .frame(width: 84, height: 84)
                                .background(
                                    original.color.opacity(0.16),
                                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                                )
                            Text(original.group)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(AtlasColor.secondary)
                        }
                        .padding(.top, 8)
                        .staggerIn(0)

                        SheetGroup {
                            EditField(label: "名称", text: $title, placeholder: "名称")
                            SheetDivider()
                            EditField(label: "摘要", text: $subtitle, placeholder: "如 Visa 虚拟卡 · 2028/09")
                            SheetDivider()
                            EditField(label: "分组", text: $group, placeholder: "卡片 / 服务器 / 订阅")
                        }
                        .staggerIn(1)

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "备注")
                            SheetGroup {
                                NotesEditor(text: $note, placeholder: "扣款卡、注册邮箱、到期日…")
                            }
                        }
                        .staggerIn(2)

                        SheetGroup {
                            ValueRow(title: "删除这条", tint: AtlasColor.danger) { confirmDelete = true }
                        }
                        .staggerIn(3)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(original.title.isEmpty ? "详情" : original.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .foregroundStyle(AtlasColor.secondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "保存", action: save)
                }
            }
            .confirmationDialog("删除这条记录？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    withAnimation(AtlasMotion.smooth) { store.delete(original) }
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func save() {
        var updated = original
        updated.title = title
        updated.subtitle = subtitle
        updated.group = group
        updated.note = note
        store.update(updated)
        dismiss()
    }
}
