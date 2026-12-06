import SwiftUI

/// 邻居视图：分层局部图。
/// 进入时只有一个节点，然后按 身份 → 账户 → 平台 → 资产 逐层展开；
/// 点任一节点以它为中心，重新收拢再展开；顶部面包屑可回退。
struct NeighborBoard: View {
    @EnvironmentObject private var store: Store

    @Binding var centerID: String?
    var onOpen: (GraphNode) -> Void

    @State private var expanded = false
    @State private var phase: Double = 1
    @State private var history: [String] = []

    private struct Chip: Identifiable {
        let id: String
        let node: GraphNode
        let layer: Int
        let isCenter: Bool
        let width: CGFloat
    }

    private struct Placed: Identifiable {
        let id: String
        let chip: Chip
        let rect: CGRect
    }

    private struct Edge: Identifiable {
        let id: String
        let from: CGRect
        let to: CGRect
        let color: Color
    }

    // MARK: 数据

    private var centerNode: GraphNode? {
        guard let centerID else { return store.identities.first.map { .identity($0) } }
        if let value = store.identities.first(where: { "id-" + $0.id.uuidString == centerID }) { return .identity(value) }
        if let value = store.accounts.first(where: { "ac-" + $0.id.uuidString == centerID }) { return .account(value) }
        if let value = store.platforms.first(where: { "pf-" + $0.id.uuidString == centerID }) { return .platform(value) }
        if let value = store.assets.first(where: { "as-" + $0.id.uuidString == centerID }) { return .asset(value) }
        return store.identities.first.map { .identity($0) }
    }

    private var allChips: [Chip] {
        guard let center = centerNode else { return [] }
        var chips: [Chip] = [
            Chip(
                id: center.id,
                node: center,
                layer: center.layer,
                isCenter: true,
                width: width(for: name(of: center))
            )
        ]
        for (node, _) in neighbors(of: center) {
            if chips.contains(where: { $0.id == node.id }) { continue }
            chips.append(
                Chip(
                    id: node.id,
                    node: node,
                    layer: node.layer,
                    isCenter: false,
                    width: width(for: name(of: node))
                )
            )
        }
        return chips
    }

    private func width(for text: String) -> CGFloat {
        let raw = CGFloat(text.count) * 14 + 40
        return min(168, max(78, raw))
    }

    // MARK: 布局

    private struct BoardLayout {
        var placed: [Placed]
        var edges: [Edge]
        var height: CGFloat
        var centerRect: CGRect
    }

    private func makeLayout(width availableWidth: CGFloat) -> BoardLayout {
        let chips = allChips
        guard !chips.isEmpty else {
            return BoardLayout(placed: [], edges: [], height: 260, centerRect: .zero)
        }

        let gap: CGFloat = 8
        let rowHeight: CGFloat = 40
        let bandGap: CGFloat = 34
        let inset: CGFloat = 12
        let usable = max(availableWidth - inset * 2, 120)

        var placed: [Placed] = []
        var centers: [String: CGRect] = [:]
        var y: CGFloat = 8

        for layer in 0...3 {
            let bandChips = chips.filter { $0.layer == layer }
            guard !bandChips.isEmpty else { continue }

            // 按行排布
            var rows: [[Chip]] = []
            var current: [Chip] = []
            var currentWidth: CGFloat = 0
            for chip in bandChips {
                let needed = current.isEmpty ? chip.width : currentWidth + gap + chip.width
                if needed > usable, !current.isEmpty {
                    rows.append(current)
                    current = [chip]
                    currentWidth = chip.width
                } else {
                    current.append(chip)
                    currentWidth = needed
                }
            }
            if !current.isEmpty { rows.append(current) }

            for row in rows {
                let total = row.reduce(CGFloat(0)) { $0 + $1.width } + gap * CGFloat(max(row.count - 1, 0))
                var x = inset + max((usable - total) / 2, 0)
                for chip in row {
                    let rect = CGRect(x: x, y: y, width: chip.width, height: rowHeight)
                    placed.append(Placed(id: chip.id, chip: chip, rect: rect))
                    centers[chip.id] = rect
                    x += chip.width + gap
                }
                y += rowHeight + gap
            }
            y += bandGap
        }

        let height = max(y + 4, 260)
        let centerRect = centers[chips.first(where: { $0.isCenter })?.id ?? ""] ?? CGRect(
            x: availableWidth / 2 - 60,
            y: height / 2 - 20,
            width: 120,
            height: 40
        )

        // 只连相邻层（同层里订阅→卡也算一条）
        var edges: [Edge] = []
        for a in placed {
            for b in placed where b.chip.layer == a.chip.layer + 1 {
                if related(a.chip.node, b.chip.node), let from = centers[a.id], let to = centers[b.id] {
                    edges.append(Edge(
                        id: "\(a.id)->\(b.id)",
                        from: from,
                        to: to,
                        color: b.chip.node.layerColor
                    ))
                }
            }
            for b in placed where b.chip.layer == a.chip.layer && a.id != b.id {
                if let card = cardLink(a.chip.node, b.chip.node), let from = centers[a.id], let to = centers[b.id] {
                    edges.append(Edge(id: "same-\(a.id)-\(b.id)", from: from, to: to, color: card))
                }
            }
        }

        return BoardLayout(placed: placed, edges: edges, height: height, centerRect: centerRect)
    }

    private func related(_ upper: GraphNode, _ lower: GraphNode) -> Bool {
        switch (upper, lower) {
        case (.identity(let identity), .account(let account)):
            return account.identityIDs.contains(identity.id)
        case (.account(let account), .platform(let platform)):
            return account.platformID == platform.id
        case (.platform(let platform), .asset(let asset)):
            return asset.platformID == platform.id
        case (.account(let account), .asset(let asset)):
            return asset.accountID == account.id
        case (.asset(let asset), .account(let account)):
            return asset.accountID == account.id
        case (.asset(let asset), .platform(let platform)):
            return asset.platformID == platform.id
        case (.platform(let platform), .account(let account)):
            return account.platformID == platform.id
        case (.account(let account), .identity(let identity)):
            return account.identityIDs.contains(identity.id)
        default:
            return false
        }
    }

    private func cardLink(_ a: GraphNode, _ b: GraphNode) -> Color? {
        guard case .asset(let first) = a, case .asset(let second) = b else { return nil }
        if first.cardAssetID == second.id || second.cardAssetID == first.id {
            return first.kind.color
        }
        return nil
    }

    private func name(of node: GraphNode) -> String {
        switch node {
        case .identity(let value): return value.label.isEmpty ? Mask.of(value.value) : value.label
        case .account(let value): return Mask.of(value.username.isEmpty ? "未命名账户" : value.username)
        case .platform(let value): return value.name
        case .asset(let value): return value.name
        }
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
                for asset in store.assets(ofAccount: account.id) {
                    result.append((.asset(asset), "资产"))
                }
            }
        case .account(let account):
            for identity in store.identities(ofAccount: account) {
                result.append((.identity(identity), "绑定"))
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
                for identity in store.identities(ofAccount: account) {
                    result.append((.identity(identity), "绑定"))
                }
            }
            for asset in store.assets(ofPlatform: platform.id) {
                result.append((.asset(asset), "资产"))
                if let account = store.account(asset.accountID) {
                    result.append((.account(account), "账户"))
                }
            }
        case .asset(let asset):
            if let platform = store.platform(asset.platformID) {
                result.append((.platform(platform), "平台"))
                for account in store.accounts(ofPlatform: platform.id) {
                    result.append((.account(account), "账户"))
                }
            }
            if let account = store.account(asset.accountID) {
                result.append((.account(account), "账户"))
                for identity in store.identities(ofAccount: account) {
                    result.append((.identity(identity), "绑定"))
                }
            }
            if let card = store.asset(asset.cardAssetID) {
                result.append((.asset(card), "扣款卡"))
            }
        }
        return result
    }

    // MARK: 视图

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            breadcrumb

            GeometryReader { geo in
                let layout = makeLayout(width: geo.size.width)
                let collapsed = CGRect(
                    x: geo.size.width / 2 - 60,
                    y: max(layout.height / 2 - 20, 40),
                    width: 120,
                    height: 40
                )

                ZStack(alignment: .topLeading) {
                    ForEach(layout.edges) { edge in
                        if expanded {
                            linkPath(edge)
                                .trim(from: 0, to: phase)
                                .stroke(edge.color.opacity(0.5), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                                .animation(.easeOut(duration: 0.5).delay(0.05), value: phase)
                                .transition(.opacity)
                        }
                    }

                    ForEach(layout.placed) { item in
                        chipView(item.chip)
                            .frame(width: expanded ? item.rect.width : 120)
                            .position(
                                x: expanded ? item.rect.midX : collapsed.midX,
                                y: expanded ? item.rect.midY : collapsed.midY
                            )
                            .opacity(expanded || item.chip.isCenter ? (expanded ? 1 : (item.chip.isCenter ? 1 : 0)) : 0)
                            .scaleEffect(expanded ? 1 : (item.chip.isCenter ? 1 : 0.6))
                            .animation(
                                AtlasMotion.cover.delay(expanded ? Double(item.chip.layer) * 0.05 : 0),
                                value: expanded
                            )
                    }
                }
            }
            .frame(height: expanded ? makeLayout(width: UIScreen.main.bounds.width - 36).height : 300)
            .animation(AtlasMotion.cover, value: expanded)
        }
        .onAppear { unfold() }
        .onChange(of: centerID) { _, _ in
            collapseThenUnfold()
        }
    }

    private var breadcrumb: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Array(history.enumerated()), id: \.offset) { index, id in
                    Button {
                        withAnimation(AtlasMotion.cover) {
                            centerID = id
                            history = Array(history.prefix(index))
                        }
                    } label: {
                        Text(breadcrumbName(id))
                            .font(.system(size: 12))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    .buttonStyle(.plain)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(AtlasColor.tertiary)
                }

                Text(centerNode.map { name(of: $0) } ?? "—")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AtlasColor.label)
            }
            .padding(.horizontal, 2)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, AtlasSpace.gutter)
        .opacity(history.isEmpty ? 0 : 1)
        .frame(height: history.isEmpty ? 0 : 22)
    }

    private func breadcrumbName(_ id: String) -> String {
        if let value = store.identities.first(where: { "id-" + $0.id.uuidString == id }) {
            return value.label.isEmpty ? Mask.of(value.value) : value.label
        }
        if let value = store.accounts.first(where: { "ac-" + $0.id.uuidString == id }) {
            return Mask.of(value.username.isEmpty ? "账户" : value.username)
        }
        if let value = store.platforms.first(where: { "pf-" + $0.id.uuidString == id }) {
            return value.name
        }
        if let value = store.assets.first(where: { "as-" + $0.id.uuidString == id }) {
            return value.name
        }
        return "—"
    }

    private func chipView(_ chip: Chip) -> some View {
        Button {
            if chip.isCenter {
                onOpen(chip.node)
            } else {
                withAnimation(AtlasMotion.cover) {
                    if let centerID { history.append(centerID) }
                    centerID = chip.id
                }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(chip.node.layerColor)
                    .frame(width: 6, height: 6)
                Text(name(of: chip.node))
                    .font(.system(size: 12.5, weight: chip.isCenter ? .semibold : .regular))
                    .foregroundStyle(AtlasColor.label)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .frame(maxWidth: .infinity)
            .background(
                chip.isCenter
                    ? chip.node.layerColor.opacity(0.20)
                    : AtlasColor.surface2,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        chip.node.layerColor.opacity(chip.isCenter ? 0.75 : 0.28),
                        lineWidth: chip.isCenter ? 1.2 : 0.5
                    )
            }
        }
        .buttonStyle(.plain)
    }

    private func linkPath(_ edge: Edge) -> Path {
        Path { path in
            let start = CGPoint(x: edge.from.midX, y: edge.from.maxY)
            let end = CGPoint(x: edge.to.midX, y: edge.to.minY)
            let dy = max(end.y - start.y, 12)
            path.move(to: start)
            path.addCurve(
                to: end,
                control1: CGPoint(x: start.x, y: start.y + dy * 0.55),
                control2: CGPoint(x: end.x, y: end.y - dy * 0.55)
            )
        }
    }

    private func unfold() {
        expanded = false
        phase = 0
        DispatchQueue.main.async {
            withAnimation(AtlasMotion.cover) { expanded = true }
            withAnimation(.easeOut(duration: 0.5)) { phase = 1 }
        }
    }

    @State private var unfoldTask: Task<Void, Never>?

    private func collapseThenUnfold() {
        unfoldTask?.cancel()
        withAnimation(AtlasMotion.cover) { expanded = false }
        phase = 0
        unfoldTask = Task {
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(AtlasMotion.cover) { expanded = true }
            withAnimation(.easeOut(duration: 0.5)) { phase = 1 }
        }
    }
}
