import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: Store

    @State private var kind: IdentityKind = .email
    @State private var selectedIdentity: Identity?
    @State private var selectedApp: LinkedApp?
    @State private var appOwner: String = ""

    private var shown: [Identity] {
        store.identities.filter { $0.kind == kind }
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

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                AtlasColor.bg.ignoresSafeArea()
                GlowBackground(color: shown.first?.skin.color ?? AtlasColor.tint)

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                            .padding(.horizontal, AtlasSpace.gutter)
                            .padding(.top, 10)

                        KindSwitch(kind: $kind, counts: counts)
                            .padding(.top, 20)

                        WalletView(
                            identities: shown,
                            cardWidth: AtlasCard.width(for: geo.size.width)
                        ) { identity in
                            selectedIdentity = identity
                        }
                        .padding(.top, 10)

                        recent
                            .padding(.top, 26)
                    }
                    .padding(.bottom, 120)
                }
                .scrollIndicators(.hidden)
            }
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

    // MARK: 最近添加（可点）

    private struct RecentRow: Identifiable {
        let app: LinkedApp
        let owner: String
        var id: UUID { app.id }
    }

    private var recentRows: [RecentRow] {
        var rows: [RecentRow] = []
        for identity in store.identities {
            for app in identity.linked {
                rows.append(RecentRow(app: app, owner: identity.label))
            }
        }
        return rows.sorted { $0.app.createdAt > $1.app.createdAt }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: AtlasSpace.headGap) {
            Text("最近添加")
                .font(AtlasFont.h2)
                .tracking(-0.44)
                .foregroundStyle(AtlasColor.label)
                .padding(.horizontal, AtlasSpace.gutter)

            VStack(spacing: 0) {
                ForEach(Array(recentRows.prefix(4))) { row in
                    Button {
                        appOwner = row.owner
                        selectedApp = row.app
                    } label: {
                        HStack(spacing: 13) {
                            AppTile(app: row.app, size: 42)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.app.name)
                                    .font(AtlasFont.cell)
                                    .foregroundStyle(AtlasColor.label)
                                Text(row.owner)
                                    .font(AtlasFont.sub)
                                    .foregroundStyle(AtlasColor.secondary)
                            }

                            Spacer(minLength: 0)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AtlasColor.tertiary)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: AtlasSpace.row)
                        .contentShape(Rectangle())
                        .overlay(alignment: .top) {
                            if row.id != recentRows.first?.id {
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
                in: RoundedRectangle(cornerRadius: AtlasRadius.group, style: .continuous)
            )
            .padding(.horizontal, AtlasSpace.gutter)
        }
    }
}

/// 行按压反馈：底色提亮 + 轻微回弹
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                configuration.isPressed ? AtlasColor.fill : Color.clear
            )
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
                    withAnimation(AtlasMotion.bounce) { kind = item }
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
        .padding(.horizontal, AtlasSpace.gutter)
    }
}
