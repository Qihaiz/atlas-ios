import SwiftUI

/// One-field capture; optional details can be completed later.
struct IdentityEditorBody: View {
    @EnvironmentObject private var store: Store
    @State private var original: Identity
    private let isNew: Bool
    private let onFinish: () -> Void
    @State private var kind: IdentityKind
    @State private var value: String
    @State private var label: String
    @State private var skin: AtlasSkin
    @State private var notes: String
    @State private var labelEdited = false
    @State private var more = false
    @State private var duplicatePrompt = false
    @State private var pendingContinue = false
    @State private var toast: String?

    init(identity: Identity, isNew: Bool = false, onFinish: @escaping () -> Void = {}) {
        _original = State(initialValue: identity)
        self.isNew = isNew
        self.onFinish = onFinish
        _labelEdited = State(initialValue: !identity.label.isEmpty)
        _kind = State(initialValue: identity.kind)
        _value = State(initialValue: identity.value)
        _label = State(initialValue: identity.label)
        _skin = State(initialValue: identity.skin)
        _notes = State(initialValue: identity.note)
        _more = State(initialValue: !isNew)
    }
    private var canSave: Bool { InputFormat.validIdentity(value, kind: kind) && !store.storageBlocked }
    private var normalized: String { kind == .email ? InputFormat.email(value) : InputFormat.phoneStored(value) }
    private var isDirty: Bool {
        value != original.value || label != original.label || skin != original.skin || notes != original.note || kind != original.kind
    }
    private var duplicate: Identity? {
        store.identities.first { $0.id != original.id && $0.kind == kind && $0.value.caseInsensitiveCompare(normalized) == .orderedSame }
    }
    var body: some View {
        ZStack {
            AtlasBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SheetGroup {
                        EditField(label: kind == .email ? "邮箱" : "号码", text: $value,
                                  placeholder: kind == .email ? "name@example.com" : "+86 138 0000 0000",
                                  keyboard: kind == .email ? .emailAddress : .phonePad,
                                  autocapitalize: .never, identifier: "atlas.identity.value")
                    }
                    if duplicate != nil {
                        Label("已有相同记录，保存前可以返回检查。", systemImage: "info.circle")
                            .font(.caption).foregroundStyle(AtlasColor.orange)
                    }
                    DisclosureGroup(isExpanded: $more) {
                        VStack(alignment: .leading, spacing: 18) {
                            SheetGroup {
                                EditField(label: "标签", text: Binding(get: { label }, set: { label = $0; labelEdited = true }), placeholder: "主力、小号、工作（选填）", identifier: "atlas.identity.label")
                            }
                            IdentityCardView(identity: Identity(kind: kind, value: value, label: label, skin: skin, note: notes), width: 280, focused: false)
                                .frame(maxWidth: .infinity)
                            SheetGroup { SkinPicker(skin: $skin).padding(14) }
                            RecordNotesEditor(text: $notes)
                        }.padding(.top, 12)
                    } label: { Text("标签、卡面和备注（选填）").font(.headline) }
                    .accessibilityIdentifier("atlas.editor.more")
                }.padding(18)
            }.scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle(isNew ? "新建\(kind.title)" : "编辑\(kind.title)")
        .navigationBarTitleDisplayMode(.inline)
        .captureActions(isNew: isNew, isDirty: isDirty, canSave: canSave) { continueAdding in
            if duplicate != nil { pendingContinue = continueAdding; duplicatePrompt = true }
            else { save(continueAdding) }
        }
        .storageFailureAlert()
        .overlay { ToastBanner(text: toast) }
        .onChange(of: value) { _, newValue in
            guard !labelEdited else { return }
            label = (kind == .email ? AutoDetect.emailProvider(newValue) : AutoDetect.carrier(newValue)) ?? ""
        }
        .confirmationDialog("已有相同的\(kind.title)", isPresented: $duplicatePrompt, titleVisibility: .visible) {
            Button("仍保存为独立记录") { save(pendingContinue) }
            Button("返回检查", role: .cancel) {}
        } message: { Text("已有记录不会被覆盖或自动合并。") }
    }
    private func save(_ continueAdding: Bool) {
        var result = original
        result.kind = kind; result.value = normalized
        result.label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        result.skin = skin; result.note = notes
        if isNew { result.id = UUID(); result.createdAt = Date() }
        guard (isNew ? store.add(result) : store.update(result)) else { return }
        if isNew && continueAdding {
            value = ""; label = ""; notes = ""; labelEdited = false
            original = Identity(kind: kind, value: "", label: "", skin: skin)
            flashToast($toast, "已保存，可以继续记录")
        } else { onFinish() }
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
                            .font(.caption.weight(.semibold))
                        Text(item.title)
                            .font(.caption.weight(.medium))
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
                        .frame(width: 44, height: 44)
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
                .accessibilityLabel("卡面配色 \(item.name)")
                .accessibilityAddTraits(skin.id == item.id ? .isSelected : [])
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
                .accessibilityLabel("备注")
                .accessibilityIdentifier("atlas.notes.editor")
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.label)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 100)
        }
    }
}




