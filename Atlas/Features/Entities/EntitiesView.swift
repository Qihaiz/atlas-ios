import SwiftUI

struct EntitiesView: View {
    @EnvironmentObject private var store: Store

    @State private var segment = 0   // 0 平台 / 1 账户 / 2 资产
    @State private var showAdd = false
    @State private var showLibrary = false
    @State private var showTimeline = false
    @State private var selectedPlatform: PlatformRef?
    @State private var selectedAccount: AccountRef?
    @State private var selectedAsset: AssetRef?

    private struct PlatformRef: Identifiable { let id: UUID }
    private struct AccountRef: Identifiable { let id: UUID }
    private struct AssetRef: Identifiable { let id: UUID }

    private var summary: String {
        "\(store.platforms.count) 平台 · \(store.accounts.count) 账户 · \(store.assets.count) 资产"
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                AtlasBackdrop()

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, AtlasSpace.gutter)
                        .padding(.top, 4)

                    segmentBar
                        .padding(.horizontal, AtlasSpace.gutter)
                        .padding(.top, 14)

                    ScrollView {
                        VStack(spacing: 16) {
                            switch segment {
                            case 0: platformList
                            case 1: accountList
                            default: assetList
                            }
                        }
                        .padding(.top, 16)
                        .padding(.bottom, 130)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .navigationTitle("实体")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showTimeline = true } label: {
                        Image(systemName: "clock.arrow.circlepath").font(.system(size: 16, weight: .semibold))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: {
                        Image(systemName: "plus").font(.system(size: 17, weight: .semibold))
                    }
                }
            }
        }
        .sheet(isPresented: $showAdd) { AddSheet() }
        .sheet(isPresented: $showLibrary) { PlatformLibraryView() }
        .sheet(isPresented: $showTimeline) { TimelineSheet() }
        .sheet(item: $selectedPlatform) { ref in PlatformDetailSheet(platformID: ref.id) }
        .sheet(item: $selectedAccount) { ref in AccountDetailSheet(accountID: ref.id) }
        .sheet(item: $selectedAsset) { ref in EntityDetailSheet(entityID: ref.id) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("实体")
                .font(AtlasFont.display)
                .tracking(-0.7)
                .foregroundStyle(AtlasColor.label)
            Text(summary)
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var segmentBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(["平台", "账户", "资产"].enumerated()), id: \.offset) { index, title in
                Button {
                    withAnimation(AtlasMotion.bounce) { segment = index }
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: segment == index ? .semibold : .regular))
                        .foregroundStyle(segment == index ? Color.white : AtlasColor.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            if segment == index {
                                RoundedRectangle(cornerRadius: AtlasRadius.chip, style: .continuous)
                                    .fill(Color(hex: 0x636366))
                                    .matchedGeometryEffect(id: "segThumb", in: segNS)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(AtlasColor.fill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    @Namespace private var segNS

    // MARK: 平台

    private var platformList: some View {
        VStack(spacing: 12) {
            Button {
                showLibrary = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AtlasColor.orange)
                    Text("平台库 · \(PlatformPreset.all.count) 个预置")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(RowButtonStyle())
            .padding(.horizontal, AtlasSpace.gutter)

            SheetGroup {
                ForEach(Array(store.platforms.enumerated()), id: \.element.id) { index, platform in
                    if index > 0 { SheetDivider(inset: 62) }
                    Button {
                        selectedPlatform = PlatformRef(id: platform.id)
                    } label: {
                        HStack(spacing: 12) {
                            PlatformTile(platform: platform, size: 38)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(platform.name)
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                Text(platform.domain.isEmpty ? platform.category : platform.domain)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(AtlasColor.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            Text("\(store.accounts(ofPlatform: platform.id).count)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AtlasColor.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(AtlasColor.surface, in: Capsule())
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if store.platforms.isEmpty {
                empty("还没有平台", "从平台库挑，或者右上角 +")
            }
        }
    }

    // MARK: 账户

    private var accountList: some View {
        VStack(spacing: 12) {
            SheetGroup {
                ForEach(Array(store.accounts.enumerated()), id: \.element.id) { index, account in
                    if index > 0 { SheetDivider(inset: 62) }
                    Button {
                        selectedAccount = AccountRef(id: account.id)
                    } label: {
                        HStack(spacing: 12) {
                            if let platform = store.platform(account.platformID) {
                                PlatformTile(platform: platform, size: 38)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(store.platform(account.platformID)?.name ?? "未知平台")
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                Text(Mask.of(account.username.isEmpty ? account.loginMethod.title : account.username))
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(AtlasColor.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            IdentityDots(identities: store.identities(ofAccount: account))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if store.accounts.isEmpty {
                empty("还没有账户", "点 + 新建，先选平台")
            }
        }
    }

    // MARK: 资产

    private var assetList: some View {
        VStack(spacing: 16) {
            ForEach(EntityKind.allCases) { kind in
                let items = store.assets(ofKind: kind)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SheetHeader(title: "\(kind.title) · \(items.count)")
                        SheetGroup {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, asset in
                                if index > 0 { SheetDivider(inset: 62) }
                                Button {
                                    selectedAsset = AssetRef(id: asset.id)
                                } label: {
                                    HStack(spacing: 12) {
                                        AssetIcon(asset: asset, size: 34)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(asset.name)
                                                .font(AtlasFont.cell)
                                                .foregroundStyle(AtlasColor.label)
                                            Text(asset.subtitle.isEmpty ? (store.platform(asset.platformID)?.name ?? "") : asset.subtitle)
                                                .font(.system(size: 12.5))
                                                .foregroundStyle(AtlasColor.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 6)
                                        StatusBadge(state: asset.expiryState)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(AtlasColor.tertiary)
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 58)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(RowButtonStyle())
                            }
                        }
                    }
                    .padding(.horizontal, AtlasSpace.gutter)
                }
            }

            if store.assets.isEmpty {
                empty("还没有资产", "卡片、服务器、订阅、域名都在这里")
            }
        }
    }

    private func empty(_ title: String, _ hint: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(AtlasColor.tertiary)
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.secondary)
            Text(hint)
                .font(.system(size: 12.5))
                .foregroundStyle(AtlasColor.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }
}

