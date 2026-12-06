import SwiftUI

struct ThreadsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var showAdd = false

    @State private var mode = 1        // 0 配对 / 1 邻居 / 2 体检
    @State private var pairing = 0     // 0 身份·账户 / 1 账户·平台 / 2 平台·资产
    @State private var selected: String?
    @State private var neighborRoot: String?
    @State private var phase: Double = 1

    @State private var detailIdentity: Identity?
    @State private var detailAccount: AccountRef?
    @State private var detailPlatform: PlatformRef?
    @State private var detailAsset: AssetRef?

    private struct AccountRef: Identifiable { let id: UUID }
    private struct PlatformRef: Identifiable { let id: UUID }
    private struct AssetRef: Identifiable { let id: UUID }

    // MARK: 数据

    private var pairTitle: String {
        ["联系方式 · 账户", "账户 · 平台", "平台 · 资产"][pairing]
    }

    var body: some View {
        ZStack(alignment: .top) {
            AtlasBackdrop()
            GlowBackground(color: AtlasColor.tint)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header

                    modeBar

                    switch mode {
                    case 0:
                        pairBar
                        if dynamicType.isAccessibilitySize {
                            NeighborBoard(centerID: $neighborRoot) { openDetail($0) }
                        } else { pairCanvas }
                    case 1:
                        NeighborBoard(centerID: $neighborRoot) { node in
                            openDetail(node)
                        }
                    default:
                        healthPanel
                    }

                    Text(hint)
                        .font(.footnote)
                        .foregroundStyle(AtlasColor.tertiary)
                        .padding(.horizontal, AtlasSpace.gutter)
                }
                .padding(.bottom, 130)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: mode) { _, _ in
            selected = nil
            replay()
        }
        .onChange(of: pairing) { _, _ in
            if let current = selected, !pairExists(current) {
                selected = nil
            }
            replay()
        }
        .onChange(of: selected) { _, _ in
            replay()
        }
        .sheet(isPresented: $showAdd) { AddSheet() }
        .sheet(item: $detailIdentity) { IdentitySheet(identity: $0) }
        .sheet(item: $detailAccount) { AccountDetailSheet(accountID: $0.id) }
        .sheet(item: $detailPlatform) { PlatformDetailSheet(platformID: $0.id) }
        .sheet(item: $detailAsset) { EntityDetailSheet(entityID: $0.id) }
    }

    private var header: some View {
        HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 3) {
            Text("关系")
                .font(AtlasFont.display)
                .tracking(-0.7)
                .foregroundStyle(AtlasColor.label)
            Text("\(store.identities.count) 联系方式 · \(store.accounts.count) 账户 · \(store.platforms.count) 平台 · \(store.assets.count) 资产")
                .font(.system(size: 13))
                .foregroundStyle(AtlasColor.secondary)
        }
        Spacer()
        AddRecordButton { showAdd = true }
        }
        .padding(.horizontal, AtlasSpace.gutter)
        .padding(.top, 10)
    }

    private var modeBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(["配对", "邻居", "概览"].enumerated()), id: \.offset) { index, title in
                Button {
                    withAnimation(AtlasMotion.bounce) { mode = index }
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: mode == index ? .semibold : .regular))
                        .foregroundStyle(mode == index ? Color.white : AtlasColor.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background {
                            if mode == index {
                                RoundedRectangle(cornerRadius: AtlasRadius.chip, style: .continuous)
                                    .fill(Color(hex: 0x636366))
                                    .matchedGeometryEffect(id: "modeThumb", in: modeNS)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(AtlasColor.fill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .padding(.horizontal, AtlasSpace.gutter)
    }

    @Namespace private var modeNS

    private var pairBar: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { index in
                Button {
                    withAnimation(AtlasMotion.quick) { pairing = index }
                } label: {
                    Text(["联系方式·账户", "账户·平台", "平台·资产"][index])
                        .font(.system(size: 12, weight: pairing == index ? .semibold : .regular))
                        .foregroundStyle(pairing == index ? Color.black : AtlasColor.secondary)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 44)
                        .background(
                            pairing == index ? Color.white : AtlasColor.surface2,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, AtlasSpace.gutter)
    }

    private var hint: String {
        switch mode {
        case 0: return "点一条记录查看关联，再点一次打开详情。"
        case 1: return "选择一条记录查看直接关联；再次点中间的记录打开详情。"
        default: return "关联较多的邮箱和手机号值得定期检查，确认仍然可以正常使用。"
        }
    }

    private func pairExists(_ id: String) -> Bool {
        let raw = rawPair()
        return (raw.left + raw.right).contains { $0.id == id }
    }

    private func replay() {
        if reduceMotion { phase = 1; return }
        phase = 0
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.55)) { phase = 1 }
        }
    }

    // MARK: - 配对画布

    private struct PairEdge: Identifiable {
        let id: String
        let from: String
        let to: String
        let color: Color
    }

    private struct Placement: Identifiable {
        let id: String
        let node: GraphNode
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
    }

    /// 全量配对（未聚焦）
    private func rawPair() -> (left: [GraphNode], right: [GraphNode], edges: [PairEdge]) {
        var left: [GraphNode] = []
        var right: [GraphNode] = []
        var edges: [PairEdge] = []

        switch pairing {
        case 0:
            left = store.identities.map { .identity($0) }
            right = store.accounts.map { .account($0) }
            for account in store.accounts {
                for identityID in account.identityIDs {
                    guard let identity = store.identity(identityID) else { continue }
                    edges.append(PairEdge(
                        id: "id-\(identity.id)-ac-\(account.id)",
                        from: "id-" + identity.id.uuidString,
                        to: "ac-" + account.id.uuidString,
                        color: identity.skin.color
                    ))
                }
            }
        case 1:
            left = store.accounts.map { .account($0) }
            right = store.platforms.map { .platform($0) }
            for account in store.accounts {
                guard let platform = store.platform(account.platformID) else { continue }
                edges.append(PairEdge(
                    id: "ac-\(account.id)-pf-\(platform.id)",
                    from: "ac-" + account.id.uuidString,
                    to: "pf-" + platform.id.uuidString,
                    color: platform.color
                ))
            }
        default:
            left = store.platforms.map { .platform($0) }
            right = store.assets.map { .asset($0) }
            for asset in store.assets {
                guard let platform = store.platform(asset.platformID) else { continue }
                edges.append(PairEdge(
                    id: "pf-\(platform.id)-as-\(asset.id)",
                    from: "pf-" + platform.id.uuidString,
                    to: "as-" + asset.id.uuidString,
                    color: platform.color
                ))
            }
        }
        return (left, right, edges)
    }

    /// 聚焦时：选中的节点移到左列第一位，右列只留它的邻居
    private var pairData: (left: [GraphNode], right: [GraphNode], edges: [PairEdge]) {
        let raw = rawPair()
        guard let selected,
              let node = (raw.left + raw.right).first(where: { $0.id == selected }) else {
            return raw
        }

        let isLeft = raw.left.contains { $0.id == selected }
        var partners: [GraphNode] = []
        var edges: [PairEdge] = []

        if isLeft {
            partners = raw.right.filter { partner in
                raw.edges.contains { $0.from == selected && $0.to == partner.id }
            }
            edges = partners.compactMap { partner in
                raw.edges.first { $0.from == selected && $0.to == partner.id }
            }
        } else {
            partners = raw.left.filter { partner in
                raw.edges.contains { $0.to == selected && $0.from == partner.id }
            }
            edges = partners.compactMap { partner in
                guard let original = raw.edges.first(where: { $0.to == selected && $0.from == partner.id }) else { return nil }
                return PairEdge(
                    id: "focus-\(selected)-\(partner.id)",
                    from: selected,
                    to: partner.id,
                    color: original.color
                )
            }
        }

        return ([node], partners, edges)
    }

    private struct CanvasLayout {
        var placements: [Placement]
        var leftYs: [CGFloat]
        var rightYs: [CGFloat]
        var leftIndex: [String: Int]
        var rightIndex: [String: Int]
        var leftCX: CGFloat
        var rightCX: CGFloat
        var leftW: CGFloat
        var rightW: CGFloat
    }

    private func layout(
        left: [GraphNode],
        right: [GraphNode],
        width: CGFloat,
        height: CGFloat
    ) -> CanvasLayout {
        let leftW = width * 0.42
        let rightW = width * 0.46
        let leftCX = width * 0.21
        let rightCX = width - rightW / 2
        let leftYs = distribute(count: left.count, height: height, inset: 32)
        let rightYs = distribute(count: right.count, height: height, inset: 30)

        var placements: [Placement] = []
        for (index, node) in left.enumerated() {
            placements.append(Placement(id: node.id, node: node, x: leftCX, y: y(leftYs, index), width: leftW))
        }
        for (index, node) in right.enumerated() {
            placements.append(Placement(id: node.id, node: node, x: rightCX, y: y(rightYs, index), width: rightW))
        }

        return CanvasLayout(
            placements: placements,
            leftYs: leftYs,
            rightYs: rightYs,
            leftIndex: Dictionary(uniqueKeysWithValues: left.enumerated().map { ($0.element.id, $0.offset) }),
            rightIndex: Dictionary(uniqueKeysWithValues: right.enumerated().map { ($0.element.id, $0.offset) }),
            leftCX: leftCX,
            rightCX: rightCX,
            leftW: leftW,
            rightW: rightW
        )
    }

    private var pairCanvas: some View {
        let data = pairData
        let rowCount = max(data.left.count, data.right.count)
        let height = max(CGFloat(rowCount) * 58 + 44, 240)

        return GeometryReader { geo in
            let L = layout(left: data.left, right: data.right, width: geo.size.width, height: height)

            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(AtlasMotion.cover) { selected = nil }
                    }

                ForEach(data.edges) { edge in
                    if let li = L.leftIndex[edge.from], let ri = L.rightIndex[edge.to] {
                        let y1 = y(L.leftYs, li)
                        let y2 = y(L.rightYs, ri)
                        let x1 = L.leftCX + L.leftW / 2 + 3
                        let x2 = L.rightCX - L.rightW / 2 - 3
                        let mid = (x1 + x2) / 2

                        Path { path in
                            path.move(to: CGPoint(x: x1, y: y1))
                            path.addCurve(
                                to: CGPoint(x: x2, y: y2),
                                control1: CGPoint(x: mid, y: y1),
                                control2: CGPoint(x: mid, y: y2)
                            )
                        }
                        .trim(from: 0, to: phase)
                        .stroke(edge.color.opacity(selected == nil ? 0.55 : 0.92),
                                style: StrokeStyle(lineWidth: selected == nil ? 1.3 : 1.8, lineCap: .round))
                    }
                }

                ForEach(L.placements) { placement in
                    nodeView(placement.node, width: placement.width)
                        .position(x: placement.x, y: placement.y)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : AtlasMotion.cover, value: selected)
            .animation(reduceMotion ? nil : AtlasMotion.cover, value: pairing)
        }
        .frame(height: height)
        .padding(.horizontal, 10)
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

    private func edgeOpacity(_ edge: PairEdge) -> Double {
        guard let selected else { return 0.55 }
        return (edge.from == selected || edge.to == selected) ? 0.95 : 0.05
    }

    private func lineWidth(_ edge: PairEdge) -> CGFloat {
        guard let selected else { return 1.3 }
        return (edge.from == selected || edge.to == selected) ? 1.9 : 1.0
    }

    private func nodeOpacity(_ id: String, side: Int) -> Double {
        guard let selected else { return 1 }
        if id == selected { return 1 }
        let data = pairData
        return data.edges.contains(where: { $0.from == selected && $0.to == id || $0.to == selected && $0.from == id }) ? 1 : 0.22
    }

    @ViewBuilder
    private func nodeView(_ node: GraphNode, width: CGFloat) -> some View {
        Button {
            tap(node)
        } label: {
            switch node {
            case .identity(let identity):
                HStack(spacing: 7) {
                    Circle().fill(identity.skin.color).frame(width: 7, height: 7)
                    Text(identity.label.isEmpty ? Mask.of(identity.value) : identity.label)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .frame(width: width, height: 42)
                .background(
                    identity.skin.color.opacity(selected == node.id ? 0.26 : 0.14),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(identity.skin.color.opacity(selected == node.id ? 0.95 : 0.32), lineWidth: selected == node.id ? 1.4 : 0.5)
                }

            case .account(let account):
                HStack(spacing: 7) {
                    if let platform = store.platform(account.platformID) {
                        PlatformTile(platform: platform, size: 24)
                    }
                    Text(Mask.of(account.username.isEmpty ? account.loginMethod.short : account.username))
                        .font(.system(size: 12))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7)
                .frame(width: width, height: 40)
                .background(AtlasColor.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color(hex: 0x30D158).opacity(selected == node.id ? 0.9 : 0), lineWidth: 1.2)
                }

            case .platform(let platform):
                HStack(spacing: 7) {
                    PlatformTile(platform: platform, size: 24)
                    Text(platform.name)
                        .font(.system(size: 12))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7)
                .frame(width: width, height: 40)
                .background(AtlasColor.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color(hex: 0xFF9F0A).opacity(selected == node.id ? 0.9 : 0), lineWidth: 1.2)
                }

            case .asset(let asset):
                HStack(spacing: 7) {
                    AssetIcon(asset: asset, size: 24)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(asset.name)
                            .font(.system(size: 12))
                            .foregroundStyle(AtlasColor.label)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    StatusBadge(state: asset.expiryState)
                }
                .padding(.horizontal, 7)
                .frame(width: width, height: 42)
                .background(AtlasColor.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color(hex: 0xBF5AF2).opacity(selected == node.id ? 0.9 : 0), lineWidth: 1.2)
                }
            }
        }
        .buttonStyle(.plain)
        .modifier(BowMove(phase: phase, vector: bow(for: node.id)))
    }

    private func bow(for key: String) -> CGSize {
        var hasher = Hasher()
        hasher.combine(key)
        let value = hasher.finalize().magnitude
        let dx = CGFloat(Int(value % 31) - 15)
        let dy = CGFloat(Int((value / 31) % 31) - 15)
        return CGSize(width: dx, height: dy)
    }

    private func tap(_ node: GraphNode) {
        if selected == node.id {
            switch node {
            case .identity(let value): detailIdentity = value
            case .account(let value): detailAccount = AccountRef(id: value.id)
            case .platform(let value): detailPlatform = PlatformRef(id: value.id)
            case .asset(let value): detailAsset = AssetRef(id: value.id)
            }
        } else {
            withAnimation(AtlasMotion.quick) { selected = node.id }
            neighborRoot = node.id
        }
    }

    // MARK: - 邻居

    private var neighborRootNode: GraphNode? {
        guard let neighborRoot else { return store.identities.first.map { .identity($0) } }
        if let identity = store.identities.first(where: { "id-" + $0.id.uuidString == neighborRoot }) {
            return .identity(identity)
        }
        if let account = store.accounts.first(where: { "ac-" + $0.id.uuidString == neighborRoot }) {
            return .account(account)
        }
        if let platform = store.platforms.first(where: { "pf-" + $0.id.uuidString == neighborRoot }) {
            return .platform(platform)
        }
        if let asset = store.assets.first(where: { "as-" + $0.id.uuidString == neighborRoot }) {
            return .asset(asset)
        }
        return store.identities.first.map { .identity($0) }
    }

    private struct NeighborItem: Identifiable {
        let id: String
        let node: GraphNode
        let relation: String
    }

    private var neighborItems: [NeighborItem] {
        guard let root = neighborRootNode else { return [] }
        return neighbors(of: root).enumerated().map { index, pair in
            NeighborItem(id: "\(index)-" + pair.0.id, node: pair.0, relation: pair.1)
        }
    }

    private func placeNodes(center: CGPoint, radius: CGFloat, count: Int) -> [CGPoint] {
        guard count > 0 else { return [] }
        if count == 1 {
            return [CGPoint(x: center.x, y: center.y - radius)]
        }
        let step = 2 * Double.pi / Double(count)
        return (0..<count).map { index in
            let angle = -Double.pi / 2 + step * Double(index)
            let r = count > 6 && index % 2 == 1 ? radius - 42 : radius
            return CGPoint(
                x: center.x + CGFloat(cos(angle)) * r,
                y: center.y + CGFloat(sin(angle)) * r
            )
        }
    }

    /// 两端各缩进一段，让线从卡片边缘出发、停在胶囊边缘
    private func shorten(from: CGPoint, to: CGPoint, byStart: CGFloat, byEnd: CGFloat) -> (CGPoint, CGPoint) {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let len = max(sqrt(dx * dx + dy * dy), 1)
        let ux = dx / len
        let uy = dy / len
        return (
            CGPoint(x: from.x + ux * byStart, y: from.y + uy * byStart),
            CGPoint(x: to.x - ux * byEnd, y: to.y - uy * byEnd)
        )
    }

    private func edgePath(from: CGPoint, to: CGPoint) -> Path {
        Path { path in
            path.move(to: from)
            let mid = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            let dx = -(to.y - from.y)
            let dy = to.x - from.x
            let norm = max(sqrt(dx * dx + dy * dy), 1)
            path.addQuadCurve(
                to: to,
                control: CGPoint(x: mid.x + dx / norm * 16, y: mid.y + dy / norm * 16)
            )
        }
    }

    /// 星图式邻居：中心是选中节点，四周是它牵出的一切，按层着色
    private var neighborGraph: some View {
        let items = neighborItems
        let size: CGFloat = 380

        return GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let center = CGPoint(x: w / 2, y: h / 2)
            let radius = min(w, h) * 0.42
            let points = placeNodes(center: center, radius: radius, count: items.count)

            ZStack {
                ForEach(items.indices, id: \.self) { index in
                    let seg = shorten(from: center, to: points[index], byStart: 74, byEnd: 46)
                    edgePath(from: seg.0, to: seg.1)
                        .trim(from: 0, to: phase)
                        .stroke(
                            items[index].node.layerColor.opacity(0.55),
                            style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                        )
                        .animation(.easeOut(duration: 0.5).delay(Double(index) * 0.04), value: phase)
                }

                ForEach(items.indices, id: \.self) { index in
                    neighborPill(items[index])
                        .position(points[index])
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }

                if let root = neighborRootNode {
                    centerNode(root)
                        .position(center)
                }
            }
            .animation(AtlasMotion.cover, value: neighborRoot)
            .animation(AtlasMotion.cover, value: items.count)
        }
        .frame(height: size)
        .padding(.horizontal, 6)
        .onChange(of: neighborRoot) { _, _ in replay() }
    }

    private func neighborPill(_ item: NeighborItem) -> some View {
        Button {
            withAnimation(AtlasMotion.cover) {
                neighborRoot = item.node.id
            }
        } label: {
            VStack(spacing: 3) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(item.node.layerColor)
                        .frame(width: 6, height: 6)
                    Text(name(of: item.node))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AtlasColor.label)
                        .lineLimit(1)
                }
                Text(item.relation)
                    .font(.system(size: 9))
                    .foregroundStyle(AtlasColor.tertiary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .frame(minHeight: 44)
            .background(
                AtlasColor.surface2,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(item.node.layerColor.opacity(0.35), lineWidth: 0.6)
            }
        }
        .buttonStyle(.plain)
    }

    private func centerNode(_ node: GraphNode) -> some View {
        Button {
            openDetail(node)
        } label: {
            VStack(spacing: 5) {
                LayerTag(node: node)
                Text(name(of: node))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AtlasColor.label)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text("点开详情")
                    .font(.system(size: 9))
                    .foregroundStyle(AtlasColor.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(width: 132)
            .background(
                node.layerColor.opacity(0.16),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(node.layerColor.opacity(0.55), lineWidth: 1)
            }
            .shadow(color: node.layerColor.opacity(0.3), radius: 14, y: 6)
        }
        .buttonStyle(.plain)
    }

    private func neighbors(of node: GraphNode) -> [(GraphNode, String)] {
        var result: [(GraphNode, String)] = []
        switch node {
        case .identity(let identity):
            for account in store.accounts(ofIdentity: identity.id) {
                result.append((.account(account), "账户"))
                if let platform = store.platform(account.platformID) {
                    result.append((.platform(platform), "在 \(platform.name)"))
                }
            }
        case .account(let account):
            for identity in store.identities(ofAccount: account) {
                result.append((.identity(identity), "关联"))
            }
            if let platform = store.platform(account.platformID) {
                result.append((.platform(platform), "平台"))
            }
            for asset in store.assets(ofAccount: account.id) {
                result.append((.asset(asset), "资产"))
            }
        case .platform(let platform):
            for account in store.accounts(ofPlatform: platform.id) {
                result.append((.account(account), "账户"))
            }
            for asset in store.assets(ofPlatform: platform.id) {
                result.append((.asset(asset), "资产"))
            }
        case .asset(let asset):
            if let platform = store.platform(asset.platformID) {
                result.append((.platform(platform), "平台"))
            }
            if let account = store.account(asset.accountID) {
                result.append((.account(account), "账户"))
            }
            if let card = store.asset(asset.cardAssetID) {
                result.append((.asset(card), "扣款卡"))
            }
        }
        return result
    }

    private func name(of node: GraphNode) -> String {
        switch node {
        case .identity(let value): return value.label.isEmpty ? Mask.of(value.value) : value.label
        case .account(let value): return Mask.of(value.username.isEmpty ? "未命名账户" : value.username)
        case .platform(let value): return value.name
        case .asset(let value): return value.name
        }
    }
    private func openDetail(_ node: GraphNode) {
        switch node {
        case .identity(let value): detailIdentity = value
        case .account(let value): detailAccount = AccountRef(id: value.id)
        case .platform(let value): detailPlatform = PlatformRef(id: value.id)
        case .asset(let value): detailAsset = AssetRef(id: value.id)
        }
    }
    // MARK: - 体检

    private var healthPanel: some View {
        let health = store.health
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                statCard("平台", "\(health.platformCount)", AtlasColor.orange)
                statCard("账户", "\(health.accountCount)", AtlasColor.green)
            }
            .padding(.horizontal, AtlasSpace.gutter)
            HStack(spacing: 10) {
                statCard("资产", "\(health.assetCount)", Color(hex: 0xBF5AF2))
                statCard("联系方式", "\(health.identityCount)", AtlasColor.tint)
            }
            .padding(.horizontal, AtlasSpace.gutter)

            if !store.monthlyCosts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("预计每月固定支出").font(.system(size: 13)).foregroundStyle(AtlasColor.secondary)
                    ForEach(store.monthlyCosts.keys.sorted(), id: \.self) { currency in
                        HStack {
                            Text(currency).foregroundStyle(AtlasColor.secondary)
                            Spacer()
                            Text((store.monthlyCosts[currency] ?? 0).formatted(.number.precision(.fractionLength(0...2))))
                                .font(.system(size: 15, weight: .semibold)).foregroundStyle(AtlasColor.label)
                        }
                    }
                    Text("按原币种分别统计，不含一次性支出及非在用资产。").font(.caption2).foregroundStyle(AtlasColor.tertiary)
                }
                .padding(16)
                .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, AtlasSpace.gutter)
            }

            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(title: "连得最多的平台")
                SheetGroup {
                    ForEach(Array(health.topPlatforms.enumerated()), id: \.offset) { index, item in
                        if index > 0 { SheetDivider(inset: 56) }
                        HStack(spacing: 10) {
                            PlatformTile(platform: item.0, size: 28)
                            Text(item.0.name)
                                .font(.system(size: 14))
                                .foregroundStyle(AtlasColor.label)
                            Spacer()
                            Text("\(item.1)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AtlasColor.secondary)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 46)
                    }
                }
                .padding(.horizontal, AtlasSpace.gutter)
            }

            VStack(alignment: .leading, spacing: 8) {
                SheetHeader(title: "关联较多的联系方式")
                SheetGroup {
                    ForEach(Array(health.singlePointIdentities.enumerated()), id: \.offset) { index, item in
                        if index > 0 { SheetDivider(inset: 56) }
                        HStack(spacing: 10) {
                            IdentityBadge(identity: item.0, size: 28)
                            Text(item.0.label.isEmpty ? Mask.of(item.0.value) : item.0.label)
                                .font(.system(size: 14))
                                .foregroundStyle(AtlasColor.label)
                            Spacer()
                            Text("\(item.1) 个账户")
                                .font(.system(size: 12.5))
                                .foregroundStyle(AtlasColor.secondary)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 46)
                    }
                }
                .padding(.horizontal, AtlasSpace.gutter)
            }

            HStack(spacing: 10) {
                miniStat("未补充联系方式", "\(health.looseAccounts)")
                miniStat("非密码登录", "\(health.oauthAccounts)")
            }
            .padding(.horizontal, AtlasSpace.gutter)
        }
    }

    private func statCard(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 26, weight: .bold))
                .tracking(-0.8)
                .foregroundStyle(color)
                .contentTransition(.numericText())
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func miniStat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(AtlasColor.label)
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(AtlasColor.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(AtlasColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 弓形位移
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








