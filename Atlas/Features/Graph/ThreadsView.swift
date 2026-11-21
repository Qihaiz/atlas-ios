import SwiftUI

/// 关系图预览：连线用 Path.trim 逐条描边绘制（对应 app.js:1134，700ms + 18ms 阶梯）。
struct ThreadsView: View {
    @State private var progress: CGFloat = 0

    private let leftNodes: [(String, UInt32)] = [
        ("me@gmail.com", 0x0A84FF),
        ("dev@outlook.com", 0xBF5AF2),
        ("+86 138…1234", 0x30D158)
    ]

    private let rightNodes: [(String, UInt32)] = [
        ("GitHub", 0x6E40C9),
        ("Claude", 0xD97757),
        ("Cloudflare", 0xF38020),
        ("微信", 0x07C160)
    ]

    /// (左侧序号, 右侧序号)
    private let links: [(Int, Int)] = [(0, 0), (0, 1), (1, 2), (2, 3), (2, 0)]

    private let canvasHeight: CGFloat = 380

    var body: some View {
        ZStack(alignment: .top) {
            AtlasColor.bg.ignoresSafeArea()
            GlowBackground(color: AtlasColor.tint)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("关系")
                            .font(AtlasFont.display)
                            .tracking(-0.85)
                            .foregroundStyle(AtlasColor.label)
                        Text("3 个身份，12 个网站与 App，4 个绑了不止一个")
                            .font(.system(size: 15))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    .padding(.horizontal, AtlasSpace.gutter)
                    .padding(.top, 10)

                    graph
                        .frame(height: canvasHeight)
                        .padding(.horizontal, 12)

                    Text("点一张卡片，只看它连着的；再点一下打开详情。")
                        .font(.footnote)
                        .foregroundStyle(AtlasColor.tertiary)
                        .padding(.horizontal, AtlasSpace.gutter)
                }
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear { replay() }
    }

    private func replay() {
        progress = 0
        withAnimation(.easeOut(duration: 1.1)) { progress = 1 }
    }

    private var graph: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let leftW = w * 0.46
            let rightX = w - 4
            let leftY: [CGFloat] = [0.16, 0.48, 0.80].map { $0 * h }
            let rightY: [CGFloat] = [0.10, 0.32, 0.58, 0.84].map { $0 * h }

            ZStack {
                // 连线
                ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                    let y1 = leftY[link.0]
                    let y2 = rightY[link.1]
                    let x1 = leftW + 2
                    let mid = (x1 + rightX) / 2
                    Path { path in
                        path.move(to: CGPoint(x: x1, y: y1))
                        path.addCurve(
                            to: CGPoint(x: rightX, y: y2),
                            control1: CGPoint(x: mid, y: y1),
                            control2: CGPoint(x: mid, y: y2)
                        )
                    }
                    .trim(from: 0, to: progress)
                    .stroke(
                        Color(hex: leftNodes[link.0].1).opacity(0.75),
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                    )
                }

                // 左侧身份
                ForEach(Array(leftNodes.enumerated()), id: \.offset) { index, node in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: node.1))
                            .frame(width: 8, height: 8)
                        Text(node.0)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AtlasColor.label)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(width: leftW, height: 44)
                    .background(
                        Color(hex: node.1).opacity(0.14),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color(hex: node.1).opacity(0.35), lineWidth: 0.5)
                    }
                    .position(x: leftW / 2, y: leftY[index])
                }

                // 右侧应用
                ForEach(Array(rightNodes.enumerated()), id: \.offset) { index, node in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color(hex: node.1))
                            .frame(width: 26, height: 26)
                        Text(node.0)
                            .font(.system(size: 13))
                            .foregroundStyle(AtlasColor.label)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .frame(width: w * 0.40, height: 44)
                    .position(x: rightX - w * 0.20, y: rightY[index])
                }
            }
        }
    }
}
