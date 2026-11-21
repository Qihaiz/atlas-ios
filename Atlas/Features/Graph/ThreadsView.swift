import SwiftUI

/// 关系图。
/// - 默认：左列全部身份、右列全部 App（App **按名称排序，不按归属**，所以连线是交织的）
/// - 点身份：其他身份与无关 App 隐藏，该身份平滑移到第一位，它的 App 一起上移
/// - 点 App：该 App 移到左侧第一位，它的身份对向移到右列
/// 所有节点在同一个坐标系里，切换焦点时位置变化由 SwiftUI 平滑补间，
/// 位移路径额外叠加一条正弦"弓形"，让移动不是直线。
struct ThreadsView: View {
    @EnvironmentObject private var store: Store

    @State private var focus: Focus = .none
    @State private var phase: Double = 1
    @State private var detailIdentity: Identity?
    @State private var detailApp: LinkedApp?

    enum Focus: Equatable {
        case none
        case identity(UUID)
        case app(String)
    }

    private enum NodeKind: Equatable {
        case identity(Identity)
        case app(AppNode)

        var id: String {
            switch self {
            case .identity(let value): return "id-" + value.id.uuidString
            case .app(let value): return "app-" + value.name
            }
        }
    }

    private struct PositionedNode: Identifiable {
        let kind: NodeKind
        let point: CGPoint
        let width: CGFloat
        var id: String { kind.id }
    }

    private struct Link: Identifiable {
        let id: String
        let from: CGPoint
        let to: CGPoint
        let color: Color
    }

    private var appNodes: [AppNode] {
        store.appNodes.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private var summary: String {
        let multi = appNodes.filter { $0.identities.count > 1 }.count
        var text = "\(store.identities.count) 个身份，\(appNodes.count) 个网站与 App"
        if multi > 0 { text += "，\(multi) 个绑了不止一个" }
        return text
    }

    var body: some View {
        ZStack(alignment: .top) {
            AtlasColor.bg.ignoresSafeArea()
            GlowBackground(color: focusColor ?? AtlasColor.tint)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("关系")
                            .font(AtlasFont.display)
                            .tracking(-0.85)
                            .foregroundStyle(AtlasColor.label)
                        Text(summary)
                            .font(.system(size: 15))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    .padding(.horizontal, AtlasSpace.gutter)
                    .padding(.top, 10)

                    canvas
                        .padding(.horizontal, 12)

                    Text(hint)
                        .font(.footnote)
                        .foregroundStyle(AtlasColor.tertiary)
                        .padding(.horizontal, AtlasSpace.gutter)
                }
                .padding(.bottom, 130)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: focus) { _, _ in
            phase = 0
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.55)) { phase = 1 }
            }
        }
        .sheet(item: $detailIdentity) { identity in
            IdentitySheet(identity: identity)
        }
        .sheet(item: $detailApp) { app in
            AppDetailSheet(app: app, owner: store.identities(boundTo: app.name).first?.label ?? "")
        }
    }

    private var hint: String {
        switch focus {
        case .none: return "点一个身份或网站，只看它连着的；再点一次打开详情。"
        case .identity: return "再点一次这张卡打开详情，点空白处返回。"
        case .app: return "再点一次打开详情，点空白处返回。"
        }
    }

    private var focusColor: Color? {
        switch focus {
        case .none:
            return nil
        case .identity(let id):
            return store.identities.first { $0.id == id }?.skin.color
        case .app(let name):
            return appNodes.first { $0.name == name }?.color
        }
    }

    // MARK: - 画布

    private var canvas: some View {
        GeometryReader { geo in
            let layout = makeLayout(in: geo.size)

            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(AtlasMotion.cover) { focus = .none }
                    }

                ForEach(layout.links) { link in
                    Path { path in
                        let mid = (link.from.x + link.to.x) / 2
                        path.move(to: link.from)
                        path.addCurve(
                            to: link.to,
                            control1: CGPoint(x: mid, y: link.from.y),
                            control2: CGPoint(x: mid, y: link.to.y)
                        )
                    }
                    .stroke(link.color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .transition(.opacity)
                }

                ForEach(layout.nodes) { item in
                    nodeView(item, height: geo.size.height)
                        .position(item.point)
                        .transition(.opacity)
                }
            }
            .animation(AtlasMotion.cover, value: focus)
        }
        .frame(height: canvasHeight)
    }

    @ViewBuilder
    private func nodeView(_ item: PositionedNode, height: CGFloat) -> some View {
        switch item.kind {
        case .identity(let identity):
            Button {
                tapIdentity(identity)
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(identity.skin.color)
                        .frame(width: 8, height: 8)
                    Text(identity.label)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .frame(width: item.width, height: 44)
                .background(
                    identity.skin.color.opacity(isFocused(identity) ? 0.26 : 0.14),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(
                            identity.skin.color.opacity(isFocused(identity) ? 0.95 : 0.34),
                            lineWidth: isFocused(identity) ? 1.4 : 0.5
                        )
                }
            }
            .buttonStyle(.plain)
            .modifier(BowMove(phase: phase, vector: bow(for: identity.id)))

        case .app(let node):
            Button {
                tapApp(node)
            } label: {
                HStack(spacing: 9) {
                    AppTile(name: node.name, domain: node.domain, hex: node.hex, size: 26)
                    Text(node.name)
                        .font(.system(size: 13))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .frame(width: item.width, height: 40)
                .background(
                    AtlasColor.surface,
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(node.color.opacity(isFocused(node) ? 0.9 : 0), lineWidth: 1.2)
                }
            }
            .buttonStyle(.plain)
            .modifier(BowMove(phase: phase, vector: bow(for: node.name)))
        }
    }

    // MARK: - 布局

    private func makeLayout(in size: CGSize) -> (nodes: [PositionedNode], links: [Link]) {
        let leftWidth = size.width * 0.40
        let rightWidth = size.width * 0.42
        let leftCenterX = leftWidth / 2
        let rightCenterX = size.width - rightWidth / 2

        var leftItems: [NodeKind] = []
        var rightItems: [NodeKind] = []

        switch focus {
        case .none:
            leftItems = store.identities.map { .identity($0) }
            rightItems = appNodes.map { .app($0) }

        case .identity(let id):
            guard let identity = store.identities.first(where: { $0.id == id }) else {
                return ([], [])
            }
            let mine = appNodes.filter { node in
                node.identities.contains { $0.id == identity.id }
            }
            leftItems = [.identity(identity)]
            rightItems = mine.map { .app($0) }

        case .app(let name):
            guard let node = appNodes.first(where: { $0.name == name }) else {
                return ([], [])
            }
            leftItems = [.app(node)]
            rightItems = node.identities.map { .identity($0) }
        }

        let leftYs = distribute(count: leftItems.count, height: canvasHeight, inset: 40)
        let rightYs = distribute(count: rightItems.count, height: canvasHeight, inset: 34)

        var nodes: [PositionedNode] = []
        for (index, item) in leftItems.enumerated() {
            nodes.append(PositionedNode(
                kind: item,
                point: CGPoint(x: leftCenterX, y: y(leftYs, index)),
                width: leftWidth
            ))
        }
        for (index, item) in rightItems.enumerated() {
            nodes.append(PositionedNode(
                kind: item,
                point: CGPoint(x: rightCenterX, y: y(rightYs, index)),
                width: rightWidth
            ))
        }

        var links: [Link] = []
        let startX = leftCenterX + leftWidth / 2 + 6
        let endX = rightCenterX - rightWidth / 2 - 6

        for (rightIndex, rightItem) in rightItems.enumerated() {
            guard case .app(let app) = rightItem else { continue }
            let endY = y(rightYs, rightIndex)
            for identity in app.identities {
                guard let leftIndex = leftItems.firstIndex(where: {
                    if case .identity(let candidate) = $0 { return candidate.id == identity.id }
                    return false
                }) else { continue }
                links.append(Link(
                    id: "\(identity.id)-\(app.name)",
                    from: CGPoint(x: startX, y: y(leftYs, leftIndex)),
                    to: CGPoint(x: endX, y: endY),
                    color: identity.skin.color.opacity(0.55)
                ))
            }
        }

        if case .app(let appName) = focus,
           let node = appNodes.first(where: { $0.name == appName }) {
            for (index, identity) in node.identities.enumerated() {
                links.append(Link(
                    id: "\(appName)-\(identity.id)",
                    from: CGPoint(x: startX, y: y(leftYs, 0)),
                    to: CGPoint(x: endX, y: y(rightYs, index)),
                    color: identity.skin.color.opacity(0.7)
                ))
            }
        }

        return (nodes, links)
    }


    private var canvasHeight: CGFloat {
        let count: Int
        switch focus {
        case .none:
            count = max(store.identities.count, appNodes.count)
        case .identity(let id):
            count = max(1, appNodes.filter { node in
                node.identities.contains { $0.id == id }
            }.count)
        case .app(let name):
            count = max(1, appNodes.first { $0.name == name }?.identities.count ?? 1)
        }
        return max(CGFloat(count) * 58 + 40, 260)
    }

    private func distribute(count: Int, height: CGFloat, inset: CGFloat) -> [CGFloat] {
        guard count > 0 else { return [] }
        let usable = max(height - inset * 2, 1)
        if count == 1 { return [height / 2] }
        let step = usable / CGFloat(count - 1)
        return (0..<count).map { inset + CGFloat($0) * step }
    }

    private func y(_ values: [CGFloat], _ index: Int) -> CGFloat {
        values.indices.contains(index) ? values[index] : 0
    }

    private func bow(for key: Any) -> CGSize {
        // 由 id 派生一个稳定的伪随机弓形方向，让每次移动的弧线都不一样
        var hasher = Hasher()
        hasher.combine(String(describing: key))
        let value = abs(hasher.finalize())
        let dx = CGFloat((value % 41) - 20)
        let dy = CGFloat(((value / 41) % 41) - 20)
        return CGSize(width: dx, height: dy)
    }

    // MARK: - 交互

    private func isFocused(_ identity: Identity) -> Bool {
        if case .identity(let id) = focus { return id == identity.id }
        return false
    }

    private func isFocused(_ node: AppNode) -> Bool {
        if case .app(let name) = focus { return name == node.name }
        return false
    }

    private func tapIdentity(_ identity: Identity) {
        if case .identity(let id) = focus, id == identity.id {
            detailIdentity = identity
        } else {
            withAnimation(AtlasMotion.cover) { focus = .identity(identity.id) }
        }
    }

    private func tapApp(_ node: AppNode) {
        if case .app(let name) = focus, name == node.name {
            detailApp = LinkedApp(
                name: node.name,
                domain: node.domain,
                hex: node.hex,
                category: node.category
            )
        } else {
            withAnimation(AtlasMotion.cover) { focus = .app(node.name) }
        }
    }
}

/// 弓形位移：phase 0→1 时，先向一侧偏出再回到 0，让位移不是直线。
struct BowMove: AnimatableModifier {
    var phase: Double
    let vector: CGSize

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func body(content: Content) -> some View {
        content.offset(
            x: sin(phase * .pi) * vector.width,
            y: sin(phase * .pi) * vector.height
        )
    }
}

