import SwiftUI
import UIKit

/// Shared, predictable save/cancel behavior. A saved record is never a draft.
struct CaptureEditorActions: ViewModifier {
    let isNew: Bool
    let isDirty: Bool
    let canSave: Bool
    let save: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDiscard = false

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .interactiveDismissDisabled(isDirty)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if isDirty { confirmDiscard = true } else { dismiss() }
                    }
                    .accessibilityIdentifier("atlas.editor.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save(false) }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                        .accessibilityIdentifier("atlas.editor.save")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("收起键盘") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isNew {
                    Button { save(true) } label: {
                        Label("保存并继续", systemImage: "plus.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .disabled(!canSave)
                    .accessibilityIdentifier("atlas.editor.saveContinue")
                    .padding(.horizontal, 18)
                    .background(.regularMaterial)
                }
            }
            .confirmationDialog("放弃未保存的修改？", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("放弃修改", role: .destructive) { dismiss() }
                    .accessibilityIdentifier("atlas.editor.discard")
                Button("继续编辑", role: .cancel) {}
            } message: {
                Text("此前已经保存的记录会保留。")
            }
    }
}

extension View {
    func captureActions(isNew: Bool, isDirty: Bool, canSave: Bool, save: @escaping (Bool) -> Void) -> some View {
        modifier(CaptureEditorActions(isNew: isNew, isDirty: isDirty, canSave: canSave, save: save))
    }
}

struct AddRecordButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .atlasGlass(cornerRadius: 22)
        .accessibilityLabel("添加记录")
        .accessibilityIdentifier("atlas.add")
    }
}

/// Platform selection is a local suggestion. Saving is the only write boundary.
struct PlatformNameInput: View {
    @EnvironmentObject private var store: Store
    @Binding var name: String
    @Binding var domain: String
    var identifier = "atlas.account.platformName"
    var onSelect: (Platform) -> Void = { _ in }

    private var keyword: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var matches: [Platform] {
        guard !keyword.isEmpty else { return [] }
        return Array(store.platforms.filter {
            $0.name.localizedCaseInsensitiveContains(keyword) || $0.domain.localizedCaseInsensitiveContains(keyword)
        }.prefix(5))
    }
    private var presets: [PlatformPreset] {
        guard !keyword.isEmpty else { return [] }
        return Array(PlatformPreset.all.filter { preset in
            (preset.name.localizedCaseInsensitiveContains(keyword) || preset.domain.localizedCaseInsensitiveContains(keyword))
            && !matches.contains(where: { $0.domain == preset.domain || $0.name.caseInsensitiveCompare(preset.name) == .orderedSame })
        }.prefix(4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetGroup {
                EditField(label: "平台", text: Binding(get: { name }, set: { name = $0; domain = "" }), placeholder: "网站、App 或服务名称", autocapitalize: .never, identifier: identifier)
            }
            if !matches.isEmpty || !presets.isEmpty {
                SheetGroup {
                    ForEach(matches) { item in
                        Button {
                            name = item.name; domain = item.domain; onSelect(item)
                        } label: {
                            Label("使用已有：\(item.name)", systemImage: "checkmark.circle")
                                .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .padding(.horizontal, 16)
                        }.buttonStyle(RowButtonStyle())
                    }
                    ForEach(presets) { preset in
                        Button {
                            name = preset.name; domain = preset.domain
                        } label: {
                            Label(preset.name, systemImage: "sparkle")
                                .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .padding(.horizontal, 16)
                        }.buttonStyle(RowButtonStyle())
                    }
                }
            }
            Text("先写名称就能保存，其他资料以后再补。")
                .font(.caption).foregroundStyle(AtlasColor.secondary)
        }
    }
}

struct InlineIdentityEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    var existingDrafts: [Identity] = []
    var onSelect: (Identity, Bool) -> Void
    @State private var kind: IdentityKind = .email
    @State private var value = ""
    @State private var label = ""
    @State private var discard = false

    private var normalized: String {
        kind == .email ? InputFormat.email(value) : InputFormat.phoneStored(value)
    }
    private var existing: Identity? {
        (store.identities + existingDrafts).first { $0.kind == kind && $0.value.caseInsensitiveCompare(normalized) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("类型", selection: $kind) {
                    ForEach(IdentityKind.allCases) { item in Text(item.title).tag(item) }
                }.pickerStyle(.segmented)
                    .accessibilityIdentifier("atlas.inlineIdentity.kind")
                TextField(kind == .email ? "邮箱地址" : "手机号", text: $value)
                    .keyboardType(kind == .email ? .emailAddress : .phonePad)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .accessibilityIdentifier("atlas.inlineIdentity.value")
                TextField("标签（选填）", text: $label)
                if let existing {
                    Text("已有这条\(kind.title)，将关联已有记录。")
                    Text(existing.label.isEmpty ? Mask.of(existing.value) : existing.label)
                }
                Text("先加到当前草稿，保存账户时才一起保存。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .navigationTitle("添加邮箱或手机号")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { if value.isEmpty && label.isEmpty { dismiss() } else { discard = true } }
                        .accessibilityIdentifier("atlas.inlineIdentity.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入") {
                        if let existing { onSelect(existing, false) }
                        else {
                            onSelect(Identity(kind: kind, value: normalized, label: label, skin: kind == .email ? .deepSea : .lime), true)
                        }
                        dismiss()
                    }
                    .disabled(!InputFormat.validIdentity(value, kind: kind))
                    .accessibilityIdentifier("atlas.inlineIdentity.confirm")
                }
            }
        }
        .interactiveDismissDisabled(!value.isEmpty || !label.isEmpty)
        .confirmationDialog("放弃未保存的联系方式？", isPresented: $discard) {
            Button("放弃修改", role: .destructive) { dismiss() }
                .accessibilityIdentifier("atlas.inlineIdentity.discard")
            Button("继续编辑", role: .cancel) {}
        }
    }
}

struct RecordNotes: View {
    let text: String
    @State private var copied = false
    @State private var feedbackTask: Task<Void, Never>?

    var body: some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(title: "备注")
                SheetGroup {
                    Text(text).font(AtlasFont.cell).foregroundStyle(AtlasColor.label)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
                        .accessibilityIdentifier("atlas.notes.content")
                    SheetDivider()
                    Button {
                        SecureClipboard.copy(text)
                        copied = true
                        feedbackTask?.cancel()
                        feedbackTask = Task {
                            try? await Task.sleep(nanoseconds: 1_600_000_000)
                            guard !Task.isCancelled else { return }
                            copied = false
                        }
                    } label: {
                        Label(copied ? "已复制，60秒后过期" : "复制备注", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.horizontal, 16)
                    }.accessibilityIdentifier("atlas.notes.copy")
                }
            }
            .onDisappear { feedbackTask?.cancel(); copied = false }
        }
    }
}
