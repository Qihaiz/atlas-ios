import SwiftUI

/// 编辑身份的内容体（可被 push 或包在 sheet 里）
struct IdentityEditorBody: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let original: Identity
    private let isNew: Bool
    private let onFinish: () -> Void

    @State private var kind: IdentityKind
    @State private var value: String
    @State private var label: String
    @State private var skin: AtlasSkin
    @State private var notes: String
    @State private var labelEdited = false
    @State private var addedCount = 0
    @State private var showContinue = false

    init(identity: Identity, isNew: Bool = false, onFinish: @escaping () -> Void = {}) {
        self.original = identity
        self.isNew = isNew
        self.onFinish = onFinish
        _labelEdited = State(initialValue: !isNew && !identity.label.isEmpty)
        _kind = State(initialValue: identity.kind)
        _value = State(initialValue: identity.value)
        _label = State(initialValue: identity.label)
        _skin = State(initialValue: identity.skin)
        _notes = State(initialValue: identity.note)
    }

    private var canSave: Bool {
        InputFormat.validIdentity(value, kind: kind)
    }

    var body: some View {
        ZStack {
            AtlasBackdrop()

            ScrollView {
                VStack(spacing: 20) {
                    IdentityCardView(
                        identity: Identity(
                            kind: kind,
                            value: value.isEmpty ? (kind == .email ? "name@example.com" : "+86 138 0000 0000") : value,
                            label: label,
                            skin: skin,
                            note: notes,
                            linked: original.linked
                        ),
                        width: 290,
                        focused: false
                    )
                    .padding(.top, 4)
                    .animation(AtlasMotion.smooth, value: skin)
                    .staggerIn(0)


                    SheetGroup {
                        EditField(
                            label: kind == .email ? "地址" : "号码",
                            text: $value,
                            placeholder: kind == .email ? "name@example.com" : "+86 138 0000 0000",
                            keyboard: kind == .email ? .emailAddress : .phonePad,
                            autocapitalize: .never
                        )
                        if kind == .phone, !value.trimmingCharacters(in: .whitespaces).isEmpty {
                            SheetDivider()
                            HStack(spacing: 8) {
                                Text("保存为")
                                    .font(.system(size: 13))
                                    .foregroundStyle(AtlasColor.secondary)
                                Spacer(minLength: 6)
                                Text(InputFormat.phoneStored(value))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(AtlasColor.label)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 34)
                        }
                        SheetDivider()
                        EditField(
                            label: "标签",
                            text: Binding(
                                get: { label },
                                set: { newValue in
                                    label = newValue
                                    let trimmed = newValue.trimmingCharacters(in: .whitespaces)
                                    labelEdited = !trimmed.isEmpty
                                }
                            ),
                            placeholder: "主力、小号、工作…"
                        )
                    }
                    .staggerIn(2)

                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "卡面")
                        SheetGroup {
                            SkinPicker(skin: $skin)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 14)
                        }
                    }
                    .staggerIn(3)

                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "备注")
                        SheetGroup {
                            NotesEditor(text: $notes, placeholder: "运营商、是否实名、找回方式")
                        }
                    }
                    .staggerIn(4)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .storageFailureAlert()
        .onChange(of: value) { _, newValue in
            guard !labelEdited else { return }
            let detected = kind == .email
                ? AutoDetect.emailProvider(newValue)
                : AutoDetect.carrier(newValue)
            withAnimation(AtlasMotion.quick) {
                label = detected ?? ""
            }
        }
        .overlay(alignment: .bottom) {
            ContinueBar(count: addedCount, isShown: showContinue) {
                onFinish()
            } onContinue: {
                showContinue = false
            }
        }
        .navigationTitle(title)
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
    }

    private var title: String {
        if isNew { return "新建\(kind.title)" }
        return original.label.isEmpty ? "编辑身份" : "编辑 \(original.label)"
    }

    private func save() {
        var updated = original
        updated.kind = kind
        updated.value = kind == .email ? InputFormat.email(value) : InputFormat.phoneStored(value)
        updated.label = label.trimmingCharacters(in: .whitespaces)
        updated.skin = skin
        updated.note = notes
        if isNew {
            updated.id = UUID()
            updated.createdAt = Date()
            guard store.add(updated) else { return }
            addedCount += 1
            showContinue = true
            value = ""
            label = ""
            notes = ""
            labelEdited = false
        } else {
            guard store.update(updated) else { return }
            onFinish()
        }
    }
}

/// 以 sheet 形式打开时的外壳
struct IdentityEditSheet: View {
    let identity: Identity
    var isNew: Bool = false
    var onFinish: () -> Void = {}

    var body: some View {
        NavigationStack {
            IdentityEditorBody(identity: identity, isNew: isNew, onFinish: onFinish)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }
}

// MARK: - 类型切换

struct KindPicker: View {
    @Binding var kind: IdentityKind
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(IdentityKind.allCases) { item in
                Button {
                    withAnimation(AtlasMotion.bounce) { kind = item }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 12, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 13, weight: .medium))
                    }
                    .foregroundStyle(kind == item ? Color.white : AtlasColor.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background {
                        if kind == item {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(hex: 0x636366))
                                .matchedGeometryEffect(id: "kindThumb", in: namespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(AtlasColor.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - 卡面配色（网格，绝不溢出）

struct SkinPicker: View {
    @Binding var skin: AtlasSkin

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(AtlasSkin.all) { item in
                Button {
                    withAnimation(AtlasMotion.bounce) { skin = item }
                } label: {
                    Circle()
                        .fill(item.gradient)
                        .frame(width: 34, height: 34)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    skin.id == item.id ? Color.white.opacity(0.95) : Color.clear,
                                    lineWidth: 2
                                )
                                .padding(-4)
                        }
                        .scaleEffect(skin.id == item.id ? 1.05 : 1)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 备注编辑器

struct NotesEditor: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(AtlasFont.cell)
                    .foregroundStyle(AtlasColor.tertiary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 100)
        }
    }
}




