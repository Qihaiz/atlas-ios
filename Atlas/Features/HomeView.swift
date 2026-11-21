import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store

    @State private var kind: IdentityKind = .email
    @State private var currentIdentityID: UUID?
    @State private var selectedIdentity: Identity?
    @State private var selectedApp: LinkedApp?
    @State private var appOwner: String = ""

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
        let emails = counts[.email] ?? 0
        let phones = counts[.phone] ?? 0
        return "\(emails) 个邮箱、\(phones) 个手机号，关联着 \(store.appsCount) 个网站与 App"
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
                            .padding(.top, 10)

                        KindSwitch(kind: $kind, counts: counts)
                            .padding(.top, 20)

                        WalletView(
                            identities: shown,
                            cardWidth: AtlasCard.width(for: geo.size.width),
                            currentID: $currentIdentityID
                        ) { identity in
                            selectedIdentity = identity
                        }
                        .padding(.top, 10)

                        boundSection
                            .padding(.top, 22)
                    }
                    .padding(.bottom, 120)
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
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("账号")
                .font(AtlasFont.display)
                .tracking(-0.85)
                .foregroundStyle(AtlasColor.label)
            Text(summary)
                .font(.system(size: 15))
                .foregroundStyle(AtlasColor.secondary)
        }
    }

    // MARK: 绑定的网站（跟随当前卡片）

    private var boundSection: some View {
        VStack(alignment: .leading, spacing: AtlasSpace.headGap) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("绑定的网站")
                    .font(AtlasFont.h2)
                    .tracking(-0.44)
                    .foregroundStyle(AtlasColor.label)
                Text("· \(boundApps.count)")
                    .font(AtlasFont.h2)
                    .tracking(-0.44)
                    .foregroundStyle(AtlasColor.tertiary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if boundApps.isEmpty {
                Text("还没有记录。右上角 + 添加。")
                    .font(.system(size: 15))
                    .foregroundStyle(AtlasColor.secondary)
                    .padding(.horizontal, AtlasSpace.gutter)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(boundApps) { app in
                        Button {
                            appOwner = current?.label ?? ""
                            selectedApp = app
                        } label: {
                            HStack(spacing: 13) {
                                AppTile(app: app, size: 44)

                                Text(app.name)
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                    .lineLimit(1)

                                Spacer(minLength: 8)

                                IdentityDots(identities: store.identities(boundTo: app.name))

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AtlasColor.tertiary)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 62)
                            .contentShape(Rectangle())
                            .overlay(alignment: .top) {
                                if app.id != boundApps.first?.id {
                                    Rectangle()
                                        .fill(AtlasColor.separator)
                                        .frame(height: 0.5)
                                        .padding(.leading, 70)
                                }
                            }
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
                .background(
                    AtlasColor.surface2,
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .padding(.horizontal, AtlasSpace.gutter)
            }
        }
        .animation(AtlasMotion.smooth, value: current?.id)
    }
}

/// 一行右侧的身份彩点：这个 App 被哪些身份绑着
struct IdentityDots: View {
    let identities: [Identity]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(identities.prefix(4))) { identity in
                Circle()
                    .fill(identity.skin.color)
                    .frame(width: 8, height: 8)
            }
        }
    }
}

/// 行按压反馈：底色提亮
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? AtlasColor.fill : Color.clear)
            .animation(AtlasMotion.quick, value: configuration.isPressed)
    }
}

// MARK: - 邮箱 / 手机号 分段控件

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
                    HStack(spacing: 6) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 13, weight: .semibold))
                        Text(item.title)
                            .font(.system(size: 14, weight: .medium))
                        Text("\(counts[item] ?? 0)")
                            .font(.system(size: 13, weight: .semibold))
                            .opacity(0.55)
                    }
                    .foregroundStyle(kind == item ? Color.white : AtlasColor.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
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
        .background(
            AtlasColor.fill,
            in: RoundedRectangle(cornerRadius: AtlasRadius.icon, style: .continuous)
        )
        .animation(AtlasMotion.bounce, value: kind)
        .padding(.horizontal, AtlasSpace.gutter)
    }
}
