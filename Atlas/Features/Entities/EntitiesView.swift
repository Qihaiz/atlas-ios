import SwiftUI

struct EntitiesView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dynamicTypeSize) private var dynamicType

    @State private var segment = 0   // 0 账户 / 1 资产 / 2 平台
    @State private var query = ""
    @State private var newestFirst = true
    @State private var status: EntityStatus?
    @State private var pendingOnly = false
    @FocusState private var searching: Bool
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

    private func matches(_ values: [String]) -> Bool {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty || values.contains { $0.localizedCaseInsensitiveContains(term) || Store.initials($0).localizedCaseInsensitiveContains(term) }
    }
    private var filteredPlatforms: [Platform] {
        store.platforms.filter { matches([$0.name, $0.domain, $0.category, $0.note]) }
            .sorted { newestFirst ? $0.createdAt > $1.createdAt : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var filteredAccounts: [Account] {
        store.accounts.filter { account in
            (status == nil || account.status == status) && (!pendingOnly || account.username.isEmpty)
            && matches([account.username, account.note, store.platform(account.platformID)?.name ?? ""] + store.identities(ofAccount: account).map(\.value))
        }.sorted {
            newestFirst ? $0.createdAt > $1.createdAt : (store.platform($0.platformID)?.name ?? "").localizedStandardCompare(store.platform($1.platformID)?.name ?? "") == .orderedAscending
        }
    }
    private var filteredAssets: [Entity] {
        store.assets.filter { asset in
            (status == nil || asset.status == status) && (!pendingOnly || asset.kind == .note)
            && matches([asset.name, asset.note, asset.kind.title, asset.last4, store.platform(asset.platformID)?.name ?? ""])
        }.sorted { newestFirst ? $0.createdAt > $1.createdAt : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var hasFilters: Bool { !query.isEmpty || status != nil || pendingOnly }
    private var controls: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(AtlasColor.secondary)
                TextField("在记录中查找", text: $query).font(.body)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($searching).submitLabel(.search).onSubmit { searching = false }
                    .accessibilityIdentifier("atlas.records.query")
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44) }
                        .accessibilityLabel("清除查找")
                }
            }.padding(.horizontal, 12).frame(minHeight: 46).background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 12))
            filterControls
        }
    }

    @ViewBuilder private var filterControls: some View {
        if dynamicType.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                sortMenu
                if segment != 2 { statusMenu }
                if hasFilters { resetFiltersButton }
            }
        } else {
            HStack {
                sortMenu
                Spacer()
                if segment != 2 { statusMenu }
                if hasFilters { resetFiltersButton }
            }
        }
    }

    private var sortMenu: some View {
        Menu {
            Button("最近添加") { newestFirst = true }
            Button("名称顺序") { newestFirst = false }
        } label: {
            Label(newestFirst ? "最近添加" : "名称顺序", systemImage: "arrow.up.arrow.down")
                .font(.subheadline)
                .frame(maxWidth: dynamicType.isAccessibilitySize ? .infinity : nil, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
    }

    private var statusMenu: some View {
        Menu {
            Button("全部状态") { status = nil }
            ForEach(EntityStatus.allCases) { item in Button(item.title) { status = item } }
            Divider()
            Toggle(segment == 0 ? "仅未填用户名" : "仅随手记", isOn: $pendingOnly)
        } label: {
            Label(pendingOnly ? (segment == 0 ? "未填用户名" : "随手记") : status?.title ?? "全部状态", systemImage: "line.3.horizontal.decrease")
                .font(.subheadline)
                .frame(maxWidth: dynamicType.isAccessibilitySize ? .infinity : nil, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
    }

    private var resetFiltersButton: some View {
        Button {
            query = ""; status = nil; pendingOnly = false
        } label: {
            Text("重置")
                .frame(maxWidth: dynamicType.isAccessibilitySize ? .infinity : nil, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                AtlasBackdrop()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        header.padding(.horizontal, AtlasSpace.gutter)
                        segmentBar.padding(.horizontal, AtlasSpace.gutter)
                        controls.padding(.horizontal, AtlasSpace.gutter)
                        switch segment {
                        case 0: accountList
                        case 1: assetList
                        default: platformList
                        }
                    }.padding(.top, 4).padding(.bottom, 130)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }

            .navigationTitle("记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showTimeline = true } label: {
                        Image(systemName: "clock.arrow.circlepath").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }.accessibilityLabel("添加记录时间线")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    AddRecordButton { showAdd = true }
                }
            }
        }
        .onChange(of: segment) { _, _ in status = nil; pendingOnly = false }
        .sheet(isPresented: $showAdd) { AddSheet(initialText: query) }
        .sheet(isPresented: $showLibrary) { PlatformLibraryView() }
        .sheet(isPresented: $showTimeline) { TimelineSheet() }
        .sheet(item: $selectedPlatform) { ref in PlatformDetailSheet(platformID: ref.id) }
        .sheet(item: $selectedAccount) { ref in AccountDetailSheet(accountID: ref.id) }
        .sheet(item: $selectedAsset) { ref in EntityDetailSheet(entityID: ref.id) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("记录")
                .font(AtlasFont.display)
                .tracking(-0.7)
                .foregroundStyle(AtlasColor.label)
            Text(summary)
                .font(.caption)
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var segmentBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(["账户", "资产", "平台"].enumerated()), id: \.offset) { index, title in
                Button {
                    withAnimation(AtlasMotion.bounce) { segment = index }
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: segment == index ? .semibold : .regular))
                        .foregroundStyle(segment == index ? Color.white : AtlasColor.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AtlasColor.orange)
                    Text("平台库 · \(PlatformPreset.all.count) 个预置")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AtlasColor.label)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(RowButtonStyle())
            .padding(.horizontal, AtlasSpace.gutter)

            SheetGroup {
                ForEach(Array(filteredPlatforms.enumerated()), id: \.element.id) { index, platform in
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
                                    .font(.caption)
                                    .foregroundStyle(AtlasColor.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            Text("\(store.accounts(ofPlatform: platform.id).count)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AtlasColor.secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(AtlasColor.surface, in: Capsule())
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                    .accessibilityIdentifier("atlas.record." + platform.id.uuidString)
                }
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if filteredPlatforms.isEmpty {
                empty(hasFilters ? "没有匹配的平台" : "还没有平台", "添加账户时，填写平台名称即可一起建立。")
            }
        }
    }

    // MARK: 账户

    private var accountList: some View {
        VStack(spacing: 12) {
            SheetGroup {
                ForEach(Array(filteredAccounts.enumerated()), id: \.element.id) { index, account in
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
                                    .font(.caption)
                                    .foregroundStyle(AtlasColor.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            IdentityDots(identities: store.identities(ofAccount: account))
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowButtonStyle())
                    .accessibilityIdentifier("atlas.record." + account.id.uuidString)
                }
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if filteredAccounts.isEmpty {
                empty(hasFilters ? "没有匹配的账户" : "还没有账户", "只记得平台名称，也可以先保存。")
            }
        }
    }

    // MARK: 资产

    private var assetList: some View {
        VStack(spacing: 16) {
            ForEach(EntityKind.allCases) { kind in
                let items = filteredAssets.filter { $0.kind == kind }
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
                                                .font(.caption)
                                                .foregroundStyle(AtlasColor.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 6)
                                        StatusBadge(state: asset.expiryState)
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(AtlasColor.tertiary)
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 58)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(RowButtonStyle())
                    .accessibilityIdentifier("atlas.record." + asset.id.uuidString)
                            }
                        }
                    }
                    .padding(.horizontal, AtlasSpace.gutter)
                }
            }

            if filteredAssets.isEmpty {
                empty(hasFilters ? "没有匹配的记录" : "还没有资产", "只写名称就能保存，未分类的信息可以用随手记。")
            }
        }
    }

    private func empty(_ title: String, _ hint: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.title2.weight(.light))
                .foregroundStyle(AtlasColor.tertiary)
            Text(title)
                .font(AtlasFont.cell)
                .foregroundStyle(AtlasColor.secondary)
            Text(hint)
                .font(.caption)
                .foregroundStyle(AtlasColor.tertiary)
            Button("添加记录") { showAdd = true }.frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }
}

