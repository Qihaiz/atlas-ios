import SwiftUI

struct EntityDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let entityID: UUID
    @State private var showEdit = false
    @State private var confirmDelete = false

    private var entity: Entity? {
        store.entities.first { $0.id == entityID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let entity {
                    content(entity)
                } else {
                    Color.clear.onAppear { dismiss() }
                }
            }
            .background(AtlasColor.bg.ignoresSafeArea())
            .navigationTitle(entity?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showEdit) {
                if let entity {
                    NavigationStack {
                        EntityEditor(entity: entity, isNew: false) { showEdit = false }
                    }
                }
            }
            .confirmationDialog("删除这个条目？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let entity { store.delete(entity) }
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

    private func content(_ entity: Entity) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                header(entity).staggerIn(0)

                if !infoRows(entity).isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "资料")
                        SheetGroup {
                            let rows = infoRows(entity)
                            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                                if index > 0 { SheetDivider() }
                                ValueRow(title: row.0, value: row.1)
                            }
                        }
                    }
                    .staggerIn(1)
                }

                if entity.kind == .server, !entity.nodes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "节点 · \(entity.nodes.count)")
                        SheetGroup {
                            ForEach(Array(entity.nodes.enumerated()), id: \.element.id) { index, node in
                                if index > 0 { SheetDivider() }
                                HStack(spacing: 10) {
                                    Text(node.protocolName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(AtlasColor.tint)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(AtlasColor.tint.opacity(0.14), in: Capsule())
                                    Text(node.port.isEmpty ? "—" : ":" + node.port)
                                        .font(AtlasFont.cell)
                                        .foregroundStyle(AtlasColor.label)
                                    Spacer(minLength: 8)
                                    Text(node.note)
                                        .font(.system(size: 13))
                                        .foregroundStyle(AtlasColor.secondary)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 50)
                            }
                        }
                    }
                    .staggerIn(2)
                }

                if !entity.note.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "备注")
                        SheetGroup {
                            Text(entity.note)
                                .font(AtlasFont.cell)
                                .foregroundStyle(AtlasColor.label)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(16)
                        }
                    }
                    .staggerIn(3)
                }

                SheetGroup {
                    ValueRow(title: "编辑", tint: AtlasColor.tint) { showEdit = true }
                    SheetDivider()
                    ValueRow(title: "删除", tint: AtlasColor.danger) { confirmDelete = true }
                }
                .staggerIn(4)

                if entity.kind.hasExpiry, let date = entity.expiry {
                    Text("\(entity.kind.expiryLabel)：\(expiryText(entity, date))")
                        .font(.system(size: 12.5))
                        .foregroundStyle(AtlasColor.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
    }

    private func header(_ entity: Entity) -> some View {
        VStack(spacing: 10) {
            Group {
                if entity.kind == .server, let flag = entity.region.split(separator: " ").first {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(AtlasColor.surface2)
                        Text(String(flag)).font(.system(size: 38))
                    }
                    .frame(width: 76, height: 76)
                } else {
                    EntityBadge(kind: entity.kind, size: 76)
                }
            }
            .shadow(color: entity.kind.color.opacity(0.32), radius: 16, y: 8)

            Text(entity.name)
                .font(AtlasFont.hero)
                .tracking(-0.6)
                .foregroundStyle(AtlasColor.label)

            if !entity.subtitle.isEmpty {
                Text(entity.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(AtlasColor.secondary)
                    .multilineTextAlignment(.center)
            }

            if entity.kind.hasExpiry {
                StatusBadge(state: entity.expiryState, showsIcon: true)
            } else {
                Text(entity.status.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AtlasColor.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AtlasColor.surface, in: Capsule())
            }
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
    }

    private func expiryText(_ entity: Entity, _ date: Date) -> String {
        if entity.kind == .card {
            let formatter = DateFormatter()
            formatter.dateFormat = "MM/yyyy"
            return formatter.string(from: date)
        }
        return date.formatted(date: .long, time: .omitted)
    }

    private func infoRows(_ entity: Entity) -> [(String, String)] {
        var rows: [(String, String)] = []

        switch entity.kind {
        case .card:
            if !entity.platform.isEmpty { rows.append(("发卡平台", entity.platform)) }
            if !entity.brand.isEmpty { rows.append(("卡组织", entity.brand)) }
            if !entity.last4.isEmpty { rows.append(("卡号", "•••• " + entity.last4)) }
            if !entity.amount.isEmpty { rows.append(("月费", entity.amount)) }

        case .server:
            if let identity = store.identities.first(where: { $0.id == entity.accountIdentityID }) {
                rows.append(("云账户邮箱", identity.value))
            }
            if let account = store.entity(entity.cloudAccountID) {
                rows.append(("云账户", account.name))
            }
            if !entity.region.isEmpty { rows.append(("区域", entity.region)) }
            if !entity.brand.isEmpty { rows.append(("实例类型", entity.brand)) }
            if !entity.spec.isEmpty { rows.append(("配置", entity.spec)) }
            if !entity.amount.isEmpty { rows.append(("月费", entity.amount)) }
            rows.append(("自动续费", entity.autoRenew ? "开" : "关"))

        case .subscription:
            if !entity.serviceName.isEmpty { rows.append(("服务", entity.serviceName)) }
            if !entity.amount.isEmpty { rows.append(("金额", "\(entity.currency) \(entity.amount)")) }
            rows.append(("周期", entity.cycle))
            if let card = store.entity(entity.cardEntityID) {
                rows.append(("扣款卡", card.name))
            }
            rows.append(("自动续费", entity.autoRenew ? "开" : "关"))

        case .cloudAccount:
            if !entity.platform.isEmpty { rows.append(("厂商", entity.platform)) }
            if !entity.region.isEmpty { rows.append(("默认区域", entity.region)) }
            if let identity = store.identities.first(where: { $0.id == entity.accountIdentityID }) {
                rows.append(("注册邮箱", identity.value))
            }

        case .domain:
            if !entity.platform.isEmpty { rows.append(("注册商", entity.platform)) }
            rows.append(("自动续费", entity.autoRenew ? "开" : "关"))
        }

        return rows
    }
}


