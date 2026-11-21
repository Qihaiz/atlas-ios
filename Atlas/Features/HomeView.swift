import SwiftUI

struct HomeView: View {
    @State private var kind: IdentityKind = .email
    @State private var selected: Identity?

    private var shown: [Identity] {
        Identity.samples.filter { $0.kind == kind }
    }

    private var counts: [IdentityKind: Int] {
        var result: [IdentityKind: Int] = [:]
        for k in IdentityKind.allCases {
            result[k] = Identity.samples.filter { $0.kind == k }.count
        }
        return result
    }

    private var summary: String {
        let e = counts[.email] ?? 0
        let p = counts[.phone] ?? 0
        let a = Identity.samples.reduce(0) { $0 + $1.linked.count }
        return "\(e) 个邮箱、\(p) 个手机号，关联着 \(a) 个网站与 App"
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
                            selected = identity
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
        .sheet(item: $selected) { identity in
            IdentitySheet(identity: identity)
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
                .animation(AtlasMotion.quick, value: summary)
        }
    }

    // MARK: 最近添加

    private struct RecentApp: Identifiable {
        let id = UUID()
        let name: String
        let hex: UInt32
        let owner: String
        var color: Color { Color(hex: hex) }
    }

    private var recentApps: [RecentApp] {
        Identity.samples.flatMap { identity in
            identity.linked.map { RecentApp(name: $0.name, hex: $0.hex, owner: identity.label) }
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: AtlasSpace.headGap) {
            Text("最近添加")
                .font(AtlasFont.h2)
                .tracking(-0.44)
                .foregroundStyle(AtlasColor.label)
                .padding(.horizontal, AtlasSpace.gutter)

            VStack(spacing: 0) {
                ForEach(Array(recentApps.prefix(3))) { app in
                    HStack(spacing: 13) {
                        RoundedRectangle(cornerRadius: AtlasRadius.icon, style: .continuous)
                            .fill(app.color)
                            .frame(width: 42, height: 42)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.name)
                                .font(AtlasFont.cell)
                                .foregroundStyle(AtlasColor.label)
                            Text(app.owner)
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
                    .overlay(alignment: .top) {
                        if app.id != recentApps.first?.id {
                            Rectangle()
                                .fill(AtlasColor.separator)
                                .frame(height: 0.5)
                                .padding(.leading, 70)
                        }
                    }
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
