import SwiftUI

struct EntitiesView: View {
    @EnvironmentObject private var store: Store

    @State private var selectedRecord: EntityRecord?
    @State private var selectedApp: LinkedApp?
    @State private var selectedIdentity: Identity?
    @State private var showAdd = false

    private struct RecordGroup: Identifiable {
        var id: String { title }
        let title: String
        let records: [EntityRecord]
    }

    private var groups: [RecordGroup] {
        var order: [String] = []
        var map: [String: [EntityRecord]] = [:]
        for record in store.records {
            if map[record.group] == nil {
                map[record.group] = []
                order.append(record.group)
            }
            map[record.group]?.append(record)
        }
        return order.map { RecordGroup(title: $0, records: map[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("邮箱") {
                    ForEach(store.identities.filter { $0.kind == .email }) { identity in
                        Button { selectedIdentity = identity } label: {
                            IdentityRow(identity: identity)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("手机号") {
                    ForEach(store.identities.filter { $0.kind == .phone }) { identity in
                        Button { selectedIdentity = identity } label: {
                            IdentityRow(identity: identity)
                        }
                        .buttonStyle(.plain)
                    }
                }

                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.records) { record in
                            Button { selectedRecord = record } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: record.symbol)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(record.color)
                                        .frame(width: 30, height: 30)
                                        .background(
                                            record.color.opacity(0.16),
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(record.title)
                                            .font(AtlasFont.cell)
                                            .foregroundStyle(AtlasColor.label)
                                        if !record.subtitle.isEmpty {
                                            Text(record.subtitle)
                                                .font(.system(size: 13))
                                                .foregroundStyle(AtlasColor.secondary)
                                        }
                                    }

                                    Spacer(minLength: 0)

                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(AtlasColor.tertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AtlasColor.bg)
            .navigationTitle("实体")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
            }
            .confirmationDialog("添加到", isPresented: $showAdd, titleVisibility: .visible) {
                Button("卡片") { store.addRecord(group: "卡片") }
                Button("服务器") { store.addRecord(group: "服务器") }
                Button("订阅") { store.addRecord(group: "订阅") }
                Button("其他") { store.addRecord(group: "其他") }
                Button("取消", role: .cancel) {}
            }
        }
        .sheet(item: $selectedRecord) { record in
            RecordDetailSheet(record: record)
        }
        .sheet(item: $selectedApp) { app in
            AppDetailSheet(app: app, owner: "")
        }
        .sheet(item: $selectedIdentity) { identity in
            IdentitySheet(identity: identity)
        }
    }
}

private struct IdentityRow: View {
    let identity: Identity

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(identity.skin.gradient)
                Image(systemName: identity.kind.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(identity.value)
                    .font(AtlasFont.cell)
                    .foregroundStyle(AtlasColor.label)
                Text("\(identity.label) · \(identity.linked.count) 个网站")
                    .font(.system(size: 13))
                    .foregroundStyle(AtlasColor.secondary)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(AtlasColor.tertiary)
        }
        .contentShape(Rectangle())
    }
}
