import SwiftUI

/// 身份卡：渐变 + 模糊海报 + 扫光 + 双层内高光 + 带色外投影。
/// 视觉参数全部来自 styles.css .wcard（圆角 22 / 比例 1.586 / 投影 color-mix 55%）。
struct IdentityCardView: View {
    let identity: Identity
    var width: CGFloat = 320
    var focused: Bool = false

    @State private var sheenShift: CGFloat = -1.2

    private var height: CGFloat { width / AtlasCard.aspect }

    var body: some View {
        ZStack {
            identity.skin.gradient
            poster
            sheen
            content
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: AtlasRadius.card, style: .continuous))
        .overlay(alignment: .top) {
            // inset 0 2px 0 rgba(255,255,255,.25) —— 顶部一条受光边
            LinearGradient(
                colors: [Color.white.opacity(0.28), Color.white.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height * 0.20)
            .allowsHitTesting(false)
        }
        .overlay {
            RoundedRectangle(cornerRadius: AtlasRadius.card, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: AtlasRadius.card, style: .continuous))
        .shadow(color: identity.skin.color.opacity(focused ? 0.60 : 0.42),
                radius: focused ? 30 : 22,
                x: 0,
                y: focused ? 22 : 16)
        .animation(AtlasMotion.smooth, value: focused)
        .task(id: focused) { await runSheen() }
    }

    // MARK: 海报层（inset -30%、blur 26、saturate 1.7、opacity .55、rotate -12°）

    private var poster: some View {
        let tiles = identity.linked.isEmpty
            ? [LinkedApp(name: identity.label, hex: identity.skin.hex)]
            : identity.linked

        return GeometryReader { geo in
            let span = max(geo.size.width, geo.size.height) * 1.9
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3),
                spacing: 0
            ) {
                ForEach(0..<9, id: \.self) { index in
                    Rectangle()
                        .fill(tiles[index % tiles.count].color)
                }
            }
            .frame(width: span, height: span)
            .rotationEffect(.degrees(-12))
            .blur(radius: 26)
            .saturation(1.7)
            .opacity(0.55)
            .offset(x: -span * 0.28, y: -span * 0.30)
        }
        .allowsHitTesting(false)
    }

    // MARK: 扫光层（105°，白 22% 在 48% 处）

    private var sheen: some View {
        GeometryReader { geo in
            let w = geo.size.width
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.34),
                    .init(color: .white.opacity(0.24), location: 0.48),
                    .init(color: .clear, location: 0.62)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: w * 2.2, height: geo.size.height * 1.6)
            .rotationEffect(.degrees(8))
            .offset(x: sheenShift * w, y: -geo.size.height * 0.3)
        }
        .allowsHitTesting(false)
    }

    private func runSheen() async {
        guard focused else {
            withAnimation(.easeOut(duration: 0.4)) { sheenShift = -1.2 }
            return
        }
        while !Task.isCancelled {
            sheenShift = -1.2
            withAnimation(.easeInOut(duration: 2.4)) { sheenShift = 1.4 }
            try? await Task.sleep(nanoseconds: 3_200_000_000)
        }
    }

    // MARK: 内容层

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: identity.kind.symbol)
                        .font(.system(size: 15, weight: .semibold))
                    Text(identity.label)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(Color.white.opacity(0.95))

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: -1) {
                    Text("\(identity.linked.count)")
                        .font(AtlasFont.count)
                        .tracking(-0.9)
                    Text("个网站与 App")
                        .font(AtlasFont.mini)
                        .opacity(0.75)
                }
                .foregroundStyle(.white)
            }

            Spacer(minLength: 0)

            Text(identity.value)
                .font(AtlasFont.value)
                .tracking(-0.2)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .shadow(color: .black.opacity(0.25), radius: 4, x: 0, y: 1)

            HStack(spacing: 8) {
                Text(identity.note)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(1)
                Spacer(minLength: 0)
                stackedIcons
            }
            .padding(.top, 7)
        }
        .padding(18)
    }

    private var stackedIcons: some View {
        HStack(spacing: -8) {
            if identity.linked.count > 4 {
                Text("+\(identity.linked.count - 4)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(
                        Color.black.opacity(0.4),
                        in: RoundedRectangle(cornerRadius: AtlasRadius.stack, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: AtlasRadius.stack, style: .continuous)
                            .strokeBorder(identity.skin.color.opacity(0.75), lineWidth: 1.5)
                    }
            }

            ForEach(Array(identity.linked.prefix(4))) { app in
                AppTile(app: app, size: 26)
                    .overlay {
                        RoundedRectangle(cornerRadius: AtlasRadius.stack, style: .continuous)
                            .strokeBorder(identity.skin.color.opacity(0.75), lineWidth: 1.5)
                    }
            }
        }
    }
}
