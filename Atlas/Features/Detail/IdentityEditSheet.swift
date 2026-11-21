import SwiftUI

/// 编辑身份：类型 / 号码地址 / 标签 / 卡面配色 / 备注
struct IdentityEditSheet: View {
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

    init(identity: Identity, isNew: Bool = false, onFinish: @escaping () -> Void = {}) {
        self.original = identity
        self.isNew = isNew
        self.onFinish = onFinish
        _kind = State(initialValue: identity.kind)
        _value = State(initialValue: identity.value)
        _label = State(initialValue: identity.label)
        _skin = State(initialValue: identity.skin)
        _notes = State(initialValue: identity.note)
    }

    private var canSave: Bool {
        !value.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtlasColor.bg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 22) {
                        IdentityCardView(
                            identity: Identity(
                                kind: kind,
                                value: value.isEmpty ? "name@example.com" : value,
                                label: label,
                                skin: skin,
                                note: notes,
                                linked: original.linked
                            ),
                            width: 300,
                            focused: false
                        )
                        .padding(.top, 4)
                        .animation(AtlasMotion.smooth, value: skin)
                        .animation(AtlasMotion.smooth, value: kind)

                        KindPicker(kind: $kind)

                        SheetGroup {
                            EditField(
                                label: kind == .email ? "地址" : "号码",
                                text: $value,
                                placeholder: kind == .email ? "name@example.com" : "+86 138 0000 0000",
                                keyboard: kind == .email ? .emailAddress : .phonePad
                            )
                            SheetDivider()
                            EditField(label: "标签", text: $label, placeholder: "主力、小号、工作…")
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "卡面")
                            SheetGroup {
                                SkinPicker(skin: $skin)
                                    .padding(.vertical, 14)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            SheetHeader(title: "备注")
                            SheetGroup {
                                NotesEditor(text: $notes, placeholder: "运营商、是否实名、找回方式")
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(isNew ? "新建\(kind.title)" : (original.label.isEmpty ? "编辑身份" : "编辑 \(original.label)"))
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
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func save() {
        var updated = original
        updated.kind = kind
        updated.value = value.trimmingCharacters(in: .whitespaces)
        updated.label = label.trimmingCharacters(in: .whitespaces)
        updated.skin = skin
        updated.note = notes
        if isNew {
            store.add(updated)
        } else {
            store.update(updated)
        }
        onFinish()
    }
}

// MARK: - 类型切换（原生分段 + 滑块）

struct KindPicker: View {
    @Binding var kind: IdentityKind
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(IdentityKind.allCases) { item in
                Button {
                    withAnimation(AtlasMotion.bounce) { kind = item }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 13, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(kind == item ? Color.white : AtlasColor.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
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

// MARK: - 卡面配色

struct SkinPicker: View {
    @Binding var skin: AtlasSkin

    var body: some View {
        HStack(spacing: 12) {
            ForEach(AtlasSkin.all) { item in
                Button {
                    withAnimation(AtlasMotion.bounce) { skin = item }
                } label: {
                    Circle()
                        .fill(item.gradient)
                        .frame(width: 30, height: 30)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    skin.id == item.id ? Color.white.opacity(0.95) : Color.clear,
                                    lineWidth: 2
                                )
                                .padding(-4)
                        }
                        .scaleEffect(skin.id == item.id ? 1.06 : 1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - 备注编辑器（带占位符）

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
                    .padding(.vertical, 16)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 110)
        }
    }
}

