import SwiftUI

/// 邻居视图：分层局部图。
/// 进入时只有一个节点，然后按 身份 → 账户 → 平台 → 资产 逐层展开；
/// 点任一节点以它为中心，重新收拢再展开；顶部面包屑可回退。
struct NeighborBoard: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var boardWidth: CGFloat = 320
    @State private var showPicker = false
    @State private var query = ""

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

    private var nodes: [GraphNode] {
        var result = store.identities.map { GraphNode.identity($0) }
        result += store.accounts.map { GraphNode.account($0) }
        result += store.platforms.map { GraphNode.platform($0) }
        result += store.assets.map { GraphNode.asset($0) }
        return result
    }
    private var relationships: [AtlasRelationship] {
        AtlasRelationships.edges(identities: store.identities, platforms: store.platforms, accounts: store.accounts, assets: store.assets)
    }
    private var centerNode: GraphNode? { nodes.first { $0.id == centerID } ?? nodes.first }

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
        let rowHeight: CGFloat = 44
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

        var edges: [Edge] = []
        for relationship in relationships {
            guard let from = centers[relationship.from], let to = centers[relationship.to] else { continue }
            edges.append(Edge(id: relationship.id, from: from, to: to, color: AtlasColor.tint))
        }

        return BoardLayout(placed: placed, edges: edges, height: height, centerRect: centerRect)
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
        let ids = AtlasRelationships.neighborIDs(of: node.id, edges: relationships)
        return nodes.filter { ids.contains($0.id) }.map { ($0, $0.layerName) }
    }

    // MARK: 视图

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { showPicker = true } label: {
                HStack {
                    Label(centerNode.map { name(of: $0) } ?? "选择一条记录", systemImage: "magnifyingglass")
                        .font(.body).lineLimit(2)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                }.frame(minHeight: 44).padding(.horizontal, AtlasSpace.gutter)
            }.accessibilityIdentifier("atlas.graph.choose")
            breadcrumb
            if nodes.isEmpty {
                ContentUnavailableView("还没有记录", systemImage: "point.3.connected.trianglepath.dotted", description: Text("添加一条记录，就可以从这里查看关联。"))
            } else if dynamicType.isAccessibilitySize {
                accessibleNeighbors
            } else {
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
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.05), value: phase)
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
                                reduceMotion ? nil : AtlasMotion.cover.delay(expanded ? Double(item.chip.layer) * 0.05 : 0),
                                value: expanded
                            )
                    }
                }
            }
            .frame(height: expanded ? makeLayout(width: boardWidth).height : 300)
            .background(GeometryReader { geo in Color.clear.preference(key: GraphWidthKey.self, value: geo.size.width) })
            .onPreferenceChange(GraphWidthKey.self) { boardWidth = $0 }
            .animation(reduceMotion ? nil : AtlasMotion.cover, value: expanded)
            }
        }
        .onAppear { unfold() }
        .onDisappear { unfoldTask?.cancel() }
        .sheet(isPresented: $showPicker) { nodePicker }
        .onChange(of: centerID) { _, _ in
            collapseThenUnfold()
        }
    }

    private var nodePicker: some View {
        NavigationStack {
            List(nodes.filter { query.isEmpty || searchableName($0).localizedCaseInsensitiveContains(query) }) { node in
                Button {
                    centerID = node.id; history = []; showPicker = false
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(name(of: node)).font(.body)
                        Text(node.layerName).font(.caption).foregroundStyle(AtlasColor.secondary)
                    }.frame(minHeight: 44)
                }
            }.searchable(text: $query, prompt: "查找记录").navigationTitle("查看关联")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { showPicker = false } } }
        }
    }
    private func searchableName(_ node: GraphNode) -> String {
        switch node {
        case .identity(let value): return value.label + " " + value.value
        case .account(let value): return (store.platform(value.platformID)?.name ?? "") + " " + value.username
        case .platform(let value): return value.name + " " + value.domain
        case .asset(let value): return value.name
        }
    }
    private var accessibleNeighbors: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let center = centerNode {
                Button { onOpen(center) } label: {
                    Label("查看 \(name(of: center))", systemImage: "info.circle").font(.body).frame(minHeight: 44)
                }
                let near = neighbors(of: center)
                if near.isEmpty { Text("这条记录还没有关联，可以在编辑时补充。").font(.body).foregroundStyle(AtlasColor.secondary) }
                ForEach(near.map { $0.0 }) { node in
                    Button { centerID = node.id } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(name(of: node)).font(.body)
                            Text(node.layerName).font(.caption)
                        }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).padding(12)
                            .background(AtlasColor.surface2, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }.padding(.horizontal, AtlasSpace.gutter)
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
        .frame(height: history.isEmpty ? 0 : 44)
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
            .frame(height: 44)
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
        .accessibilityLabel("\(chip.node.layerName)，\(name(of: chip.node))")
        .accessibilityHint(chip.isCenter ? "打开详情" : "查看这条记录的关联")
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
        if reduceMotion { expanded = true; phase = 1; return }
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
        if reduceMotion { expanded = true; phase = 1; return }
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

private struct GraphWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 320
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
