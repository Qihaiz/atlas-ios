import SwiftUI

struct EntityDetailSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let entityID: UUID
    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var selectedAccount: AccountRef?

    private struct AccountRef: Identifiable { let id: UUID }

    private var asset: Entity? {
        store.assets.first { $0.id == entityID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let asset {
                    content(asset)
                } else {
                    Color.clear.onAppear { dismiss() }
                }
            }
            .background(AtlasBackdrop())
            .navigationTitle(asset?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    SheetDoneButton(title: "完成") { dismiss() }
                }
            }
            .sheet(isPresented: $showEdit) {
                if let asset {
                    NavigationStack {
                        EntityEditor(entity: asset, isNew: false) { showEdit = false }
                    }
                }
            }
            .sheet(item: $selectedAccount) { ref in
                AccountDetailSheet(accountID: ref.id)
            }
            .confirmationDialog("删除这个资产？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let asset, store.delete(asset) { dismiss() }
                }
                Button("取消", role: .cancel) {}
            }
        }
        .storageFailureAlert()
        .undoFeedback()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AtlasRadius.sheet)
        .presentationBackground(AtlasColor.bg)
    }

    private func content(_ asset: Entity) -> some View {
        let platform = store.platform(asset.platformID)
        let account = store.account(asset.accountID)

        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    if let platform {
                        PlatformTile(platform: platform, size: 72)
                            .shadow(color: platform.color.opacity(0.32), radius: 14, y: 6)
                    } else {
                        AssetIcon(asset: asset, size: 72)
                    }

                    Text(asset.name)
                        .font(AtlasFont.hero)
                        .tracking(-0.5)
                        .foregroundStyle(AtlasColor.label)

                    if !asset.subtitle.isEmpty {
                        Text(asset.subtitle)
                            .font(.caption)
                            .foregroundStyle(AtlasColor.secondary)
                    }

                    StatusBadge(state: asset.expiryState, showsIcon: true)
                }
                .padding(.top, 6)
                .staggerIn(0)

                VStack(alignment: .leading, spacing: 8) {
                    SheetHeader(title: "资料")
                    SheetGroup {
                        if let platform {
                            ValueRow(title: "平台", value: platform.name)
                        }
                        if let account {
                            SheetDivider()
                            Button {
                                selectedAccount = AccountRef(id: account.id)
                            } label: {
                                HStack(spacing: 10) {
                                    Text("账户")
                                        .font(AtlasFont.cell)
                                        .foregroundStyle(AtlasColor.label)
                                    Spacer(minLength: 8)
                                    Text(Mask.of(account.username.isEmpty ? "未命名" : account.username))
                                        .font(AtlasFont.cell)
                                        .foregroundStyle(AtlasColor.secondary)
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(AtlasColor.tertiary)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: AtlasSpace.row)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(RowButtonStyle())
                            .accessibilityIdentifier("atlas.asset.accountLink")
                        }
                        ForEach(Array(infoRows(asset).enumerated()), id: \.offset) { _, row in
                            SheetDivider()
                            ValueRow(title: row.0, value: row.1,
                                     valueIdentifier: row.0 == "扣款卡" ? "atlas.asset.paymentCard" : nil)
                        }
                    }
                }
                .staggerIn(1)

                if asset.kind == .server, !asset.nodes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "节点 · \(asset.nodes.count)")
                        SheetGroup {
                            ForEach(Array(asset.nodes.enumerated()), id: \.element.id) { index, node in
                                if index > 0 { SheetDivider() }
                                HStack(spacing: 10) {
                                    Text(node.protocolName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AtlasColor.tint)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(AtlasColor.tint.opacity(0.14), in: Capsule())
                                    Text(node.port.isEmpty ? "—" : ":" + node.port)
                                        .font(AtlasFont.cell)
                                        .foregroundStyle(AtlasColor.label)
                                    Spacer(minLength: 8)
                                    Text(node.note)
                                        .font(.caption)
                                        .foregroundStyle(AtlasColor.secondary)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 48)
                            }
                        }
                    }
                    .staggerIn(2)
                }

                if !asset.note.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "备注")
                        SheetGroup {
                            Text(asset.note)
                                .accessibilityIdentifier("atlas.notes.content")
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

                if asset.kind.hasExpiry && asset.expiryEnabled, let date = asset.expiry {
                    Text("\(asset.kind.expiryLabel)：\(asset.kind == .card ? monthYear(date) : date.formatted(date: .long, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(AtlasColor.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("atlas.asset.detailScroll")
    }

    private func monthYear(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/yyyy"
        return formatter.string(from: date)
    }

    private func infoRows(_ asset: Entity) -> [(String, String)] {
        var rows: [(String, String)] = [("状态", asset.status.title)]

        switch asset.kind {
        case .card:
            if !asset.brand.isEmpty { rows.append(("卡组织", asset.brand)) }
            if !asset.last4.isEmpty { rows.append(("卡号", "•••• " + asset.last4)) }
            if !asset.amount.isEmpty { rows.append(("月费", "\(asset.currency) \(asset.amount)")) }

        case .server:
            if !asset.region.isEmpty { rows.append(("区域", asset.region)) }
            if !asset.brand.isEmpty { rows.append(("实例类型", asset.brand)) }
            if !asset.spec.isEmpty { rows.append(("配置", asset.spec)) }
            if !asset.amount.isEmpty { rows.append(("月费", "\(asset.currency) \(asset.amount)")) }
            rows.append(("自动续费", asset.autoRenew ? "开" : "关"))

        case .subscription:
            if !asset.amount.isEmpty { rows.append(("金额", "\(asset.currency) \(asset.amount)")) }
            rows.append(("周期", asset.cycle))
            if let card = store.asset(asset.cardAssetID) {
                rows.append(("扣款卡", card.name))
            }
            rows.append(("自动续费", asset.autoRenew ? "开" : "关"))

        case .note:
            rows.append(("整理状态", "稍后整理，可在编辑中补充类型"))

        case .domain:
            if !asset.amount.isEmpty { rows.append(("年费", "\(asset.currency) \(asset.amount)")) }
            rows.append(("自动续费", asset.autoRenew ? "开" : "关"))
        }

        return rows
    }
}

