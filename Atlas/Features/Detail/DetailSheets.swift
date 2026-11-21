import SwiftUI

/// 账号（网站 / App）详情与编辑：原生 Form，可直接改名称、域名、分类、备注。
struct AppDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: LinkedApp
    private let owner: String

    init(app: LinkedApp, owner: String) {
        _draft = State(initialValue: app)
        self.owner = owner
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        AppTile(app: draft, size: 56)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(draft.name)
                                .font(.system(size: 17, weight: .semibold))
                            Text("用 \(owner) 注册")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("资料") {
                    TextField("名称", text: $draft.name)
                    TextField("域名", text: $draft.domain)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("分类", text: $draft.category)
                }

                Section("备注") {
                    TextEditor(text: $draft.note)
                        .frame(minHeight: 90)
                }
            }
            .navigationTitle(draft.name.isEmpty ? "账号" : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.update(draft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// 卡片 / 服务器 / 订阅 等实体：同样走原生 Form，可编辑、可删除。
struct RecordDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: EntityRecord

    init(record: EntityRecord) {
        _draft = State(initialValue: record)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: draft.symbol)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(draft.color)
                            .frame(width: 52, height: 52)
                            .background(
                                draft.color.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                            )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(draft.group)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                            Text(draft.title)
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("资料") {
                    TextField("名称", text: $draft.title)
                    TextField("摘要", text: $draft.subtitle)
                    TextField("分组", text: $draft.group)
                }

                Section("备注") {
                    TextEditor(text: $draft.note)
                        .frame(minHeight: 90)
                }

                Section {
                    Button("删除这条", role: .destructive) {
                        store.delete(draft)
                        dismiss()
                    }
                }
            }
            .navigationTitle(draft.title.isEmpty ? "详情" : draft.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.update(draft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
