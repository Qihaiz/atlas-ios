import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store

    @State private var kind: IdentityKind = .email
    @State private var currentIdentityID: UUID?
    @State private var selectedIdentity: Identity?
    @State private var selectedAccount: AccountRef?
    @State private var showAdd = false
    @State private var showSettings = false
    @State private var dueAsset: Entity?
    @State private var showDueList = false
    @State private var showIdentityPicker = false
    @State private var identityQuery = ""

    private struct AccountRef: Identifiable { let id: UUID }

    private var shown: [Identity] {
        store.identities.filter { $0.kind == kind }
    }

    private var current: Identity? {
        if let currentIdentityID, let hit = shown.first(where: { $0.id == currentIdentityID }) {
            return hit
        }
        return shown.first
    }

    private var counts: [IdentityKind: Int] {
        var result: [IdentityKind: Int] = [:]
        for item in IdentityKind.allCases {
            result[item] = store.count(of: item)
        }
        return result
    }

    private var summary: String {
        "\(store.platforms.count) 平台 · \(store.accounts.count) 账户 · \(store.assets.count) 资产"
    }

    private var boundAccounts: [Account] {
        guard let current else { return store.accounts.sorted { $0.createdAt > $1.createdAt } }
        return store.accounts(ofIdentity: current.id).sorted {
            (store.platform($0.platformID)?.name ?? "").localizedStandardCompare(store.platform($1.platformID)?.name ?? "") == .orderedAscending
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                AtlasBackdrop()
                GlowBackground(color: current?.skin.color ?? AtlasColor.tint)

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                            .padding(.horizontal, AtlasSpace.gutter)
                            .padding(.top, 4)

                        if !store.dueThisWeek.isEmpty {
                            dueBanner
                                .padding(.horizontal, AtlasSpace.gutter)
                                .padding(.top, 12)
                        }

                        KindSwitch(kind: $kind, counts: counts)
                            .padding(.top, 14)

                        if !shown.isEmpty {
                            Button { showIdentityPicker = true } label: {
                                Label("查找\(kind.title) · \(shown.count)", systemImage: "list.bullet")
                                    .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                            }.padding(.horizontal, AtlasSpace.gutter).accessibilityIdentifier("atlas.identities.find")
                        }

                        WalletView(
                            identities: shown,
                            cardWidth: AtlasCard.width(for: geo.size.width),
                            currentID: $currentIdentityID
                        ) { identity in
                            selectedIdentity = identity
                        }
                        .padding(.top, 8)

                        boundSection
                            .padding(.top, 18)
                    }
                    .padding(.bottom, 130)
                }
                .scrollIndicators(.hidden)
            }
        }
        .onChange(of: kind) { _, newValue in
            currentIdentityID = store.identities.first { $0.kind == newValue }?.id
        }
        .sheet(item: $selectedIdentity) { identity in
            IdentitySheet(identity: identity)
        }
        .sheet(item: $selectedAccount) { ref in
            AccountDetailSheet(accountID: ref.id)
        }
        .sheet(isPresented: $showAdd) { AddSheet() }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(item: $dueAsset) { EntityDetailSheet(entityID: $0.id) }
        .sheet(isPresented: $showDueList) { dueList }
        .sheet(isPresented: $showIdentityPicker) { identityPicker }
    }

    private var identityPicker: some View {
        NavigationStack {
            List(shown.filter { identityQuery.isEmpty || $0.value.localizedCaseInsensitiveContains(identityQuery) || $0.label.localizedCaseInsensitiveContains(identityQuery) }) { identity in
                Button {
                    currentIdentityID = identity.id
                    showIdentityPicker = false
                } label: {
                    HStack(spacing: 12) {
                        IdentityBadge(identity: identity, size: 32)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(identity.label.isEmpty ? identity.kind.title : identity.label)
                            Text(Mask.of(identity.value)).font(.subheadline).foregroundStyle(AtlasColor.secondary)
                        }
                        Spacer()
                        if current?.id == identity.id { Image(systemName: "checkmark") }
                    }.frame(minHeight: 48)
                }
                .accessibilityIdentifier("atlas.identities.choice." + identity.id.uuidString)
            }.searchable(text: $identityQuery, prompt: "标签、邮箱或号码")
                .navigationTitle("选择\(kind.title)")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { showIdentityPicker = false } } }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("账号")
                    .font(AtlasFont.display)
                    .tracking(-0.7)
                    .foregroundStyle(AtlasColor.label)
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(AtlasColor.secondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                roundButton(symbol: "plus", label: "添加") { showAdd = true }
                roundButton(symbol: "gearshape", label: "设置") { showSettings = true }
            }
            .padding(.top, 2)
        }
    }

    private func roundButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AtlasColor.label)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .atlasGlass(cornerRadius: 22)
        .accessibilityLabel(label)
        .accessibilityIdentifier(symbol == "plus" ? "atlas.add" : "atlas.settings")
    }

    private var dueBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AtlasColor.orange)
                Text("\(store.dueThisWeek.count) 项需要处理")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AtlasColor.label)
                Spacer(minLength: 0)
                Button("全部") { showDueList = true }.font(.caption).frame(minHeight: 44).foregroundStyle(AtlasColor.tint)
            }
            ForEach(store.dueThisWeek.prefix(2)) { asset in
                Button { dueAsset = asset } label: { HStack(spacing: 8) {
                    Text(asset.name)
                        .font(.caption)
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    StatusBadge(state: asset.expiryState)
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(AtlasColor.tertiary)
                }.frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AtlasColor.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AtlasColor.orange.opacity(0.25), lineWidth: 0.5)
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
        .animation(AtlasMotion.smooth, value: store.dueThisWeek.count)
    }

    private var dueList: some View {
        NavigationStack {
            List(store.dueThisWeek) { item in
                Button { showDueList = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { dueAsset = item } } label: {
                    HStack { Text(item.name); Spacer(); StatusBadge(state: item.expiryState) }
                }
            }
            .navigationTitle("待处理")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { showDueList = false } } }
        }
    }

    private var boundSection: some View {
        VStack(alignment: .leading, spacing: AtlasSpace.headGap) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(current == nil ? "最近账户" : "关联的账户")
                    .font(AtlasFont.h2)
                    .tracking(-0.35)
                    .foregroundStyle(AtlasColor.label)
                Text("· \(boundAccounts.count)")
                    .font(AtlasFont.h2)
                    .tracking(-0.35)
                    .foregroundStyle(AtlasColor.tertiary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if boundAccounts.isEmpty {
                Text(current == nil ? "想到一个账户，就点右上角 + 记下来。" : "还没有关联账户。编辑账户可以补充邮箱和手机号。")
                    .font(.subheadline)
                    .foregroundStyle(AtlasColor.secondary)
                    .padding(.horizontal, AtlasSpace.gutter)
                    .padding(.vertical, 6)
            } else {
                SheetGroup {
                    ForEach(Array(boundAccounts.enumerated()), id: \.element.id) { index, account in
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
                                        .lineLimit(1)
                                    if !account.username.isEmpty {
                                        Text(Mask.of(account.username))
                                            .font(.caption)
                                            .foregroundStyle(AtlasColor.secondary)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer(minLength: 8)

                                Image(systemName: account.loginMethod.symbol)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AtlasColor.tertiary)

                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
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
            }
        }
        .animation(AtlasMotion.smooth, value: current?.id)
    }
}

/// 一行右侧的身份彩点
struct IdentityDots: View {
    let identities: [Identity]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(identities.prefix(4))) { identity in
                Circle()
                    .fill(identity.skin.color)
                    .frame(width: 7, height: 7)
            }
        }
    }
}

// MARK: - 分段控件

struct KindSwitch: View {
    @Binding var kind: IdentityKind
    let counts: [IdentityKind: Int]

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(IdentityKind.allCases) { item in
                Button {
                    kind = item
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.symbol)
                            .font(.caption.weight(.semibold))
                        Text(item.title)
                            .font(.caption.weight(.medium))
                        Text("\(counts[item] ?? 0)")
                            .font(.caption.weight(.semibold))
                            .opacity(0.55)
                    }
                    .foregroundStyle(kind == item ? Color.white : AtlasColor.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background {
                        if kind == item {
                            RoundedRectangle(cornerRadius: AtlasRadius.chip, style: .continuous)
                                .fill(Color(hex: 0x636366))
                                .matchedGeometryEffect(id: "thumb", in: namespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(AtlasColor.fill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .animation(AtlasMotion.bounce, value: kind)
        .padding(.horizontal, AtlasSpace.gutter)
    }
}
