import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store

    @State private var kind: IdentityKind = .email
    @State private var currentIdentityID: UUID?
    @State private var selectedIdentity: Identity?
    @State private var selectedApp: LinkedApp?
    @State private var appOwner: String = ""
    @State private var showAdd = false
    @State private var showSettings = false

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
        "\(counts[.email] ?? 0) 个邮箱、\(counts[.phone] ?? 0) 个手机号 · \(store.appsCount) 个网站"
    }

    private var boundApps: [LinkedApp] {
        (current?.linked ?? []).sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                AtlasColor.bg.ignoresSafeArea()
                GlowBackground(color: current?.skin.color ?? AtlasColor.tint)

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                            .padding(.horizontal, AtlasSpace.gutter)
                            .padding(.top, 4)

                        if !store.dueThisWeek.isEmpty {
                            dueBanner
                                .padding(.horizontal, AtlasSpace.gutter)
                                .padding(.top, 14)
                        }

                        KindSwitch(kind: $kind, counts: counts)
                            .padding(.top, 14)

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
        .sheet(item: $selectedApp) { app in
            AppDetailSheet(app: app, owner: appOwner)
        }
        .sheet(isPresented: $showAdd) { AddSheet() }
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    // MARK: 头部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("账号")
                    .font(AtlasFont.display)
                    .tracking(-0.7)
                    .foregroundStyle(AtlasColor.label)
                Text(summary)
                    .font(.system(size: 13))
                    .foregroundStyle(AtlasColor.secondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                roundButton(symbol: "plus") { showAdd = true }
                roundButton(symbol: "ellipsis") { showSettings = true }
            }
            .padding(.top, 2)
        }
    }

    private func roundButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AtlasColor.label)
                .frame(width: 34, height: 34)
                .contentShape(Circle())
        }
        .atlasGlass(cornerRadius: 17)
    }

    // MARK: 到期提醒条

    private var dueBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AtlasColor.orange)
                Text("\(store.dueThisWeek.count) 项需要处理")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(AtlasColor.label)
                Spacer(minLength: 0)
            }

            ForEach(store.dueThisWeek.prefix(2)) { entity in
                HStack(spacing: 8) {
                    Text(entity.name)
                        .font(.system(size: 13))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    StatusBadge(state: entity.expiryState)
                }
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

    // MARK: 绑定的网站

    private var boundSection: some View {
        VStack(alignment: .leading, spacing: AtlasSpace.headGap) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("绑定的网站")
                    .font(AtlasFont.h2)
                    .tracking(-0.35)
                    .foregroundStyle(AtlasColor.label)
                Text("· \(boundApps.count)")
                    .font(AtlasFont.h2)
                    .tracking(-0.35)
                    .foregroundStyle(AtlasColor.tertiary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if boundApps.isEmpty {
                Text("还没有记录。点右上角 + 添加。")
                    .font(.system(size: 14))
                    .foregroundStyle(AtlasColor.secondary)
                    .padding(.horizontal, AtlasSpace.gutter)
                    .padding(.vertical, 6)
            } else {
                SheetGroup {
                    ForEach(Array(boundApps.enumerated()), id: \.element.id) { index, app in
                        if index > 0 { SheetDivider(inset: 62) }
                        Button {
                            appOwner = current?.label ?? ""
                            selectedApp = app
                        } label: {
                            HStack(spacing: 12) {
                                AppTile(app: app, size: 38)

                                Text(app.name)
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                    .lineLimit(1)

                                Spacer(minLength: 8)

                                IdentityDots(identities: store.identities(boundTo: app.name))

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
                            .font(.system(size: 12, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 13, weight: .medium))
                        Text("\(counts[item] ?? 0)")
                            .font(.system(size: 12, weight: .semibold))
                            .opacity(0.55)
                    }
                    .foregroundStyle(kind == item ? Color.white : AtlasColor.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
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
