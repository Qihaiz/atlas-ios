import SwiftUI

/// 关系图：左列身份、右列 App，连线从身份右边缘出发、落在 App 左边缘。
/// 交互对齐 Web 版：点一下聚焦（只留它连着的），再点一下打开详情。
struct ThreadsView: View {
    @EnvironmentObject private var store: Store

    @State private var progress: CGFloat = 0
    @State private var selIdentity: UUID?
    @State private var selApp: UUID?

    @State private var detailIdentity: Identity?
    @State private var detailApp: LinkedApp?

    /// 按「所属身份顺序 + 名称」排列，和 Web 版 Graph.layout() 一致
    private var apps: [(app: LinkedApp, owner: Identity)] {
        var rows: [(LinkedApp, Identity)] = []
        for identity in store.identities {
            for app in identity.linked.sorted(by: { $0.name < $1.name }) {
                rows.append((app, identity))
            }
        }
        return rows.map { (app: $0.0, owner: $0.1) }
    }

    private var identities: [Identity] { store.identities }

    private var multiBound: Int {
        let owners = Dictionary(grouping: apps, by: { $0.app.name }).filter { $0.value.count > 1 }
        return owners.count
    }

    var body: some View {
        ZStack(alignment: .top) {
            AtlasColor.bg.ignoresSafeArea()
            GlowBackground(color: focusedColor ?? AtlasColor.tint)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("关系")
                            .font(AtlasFont.display)
                            .tracking(-0.85)
                            .foregroundStyle(AtlasColor.label)
                        Text("\(identities.count) 个身份，\(apps.count) 个网站与 App" + (multiBound > 0 ? "，\(multiBound) 个绑了不止一个" : ""))
                            .font(.system(size: 15))
                            .foregroundStyle(AtlasColor.secondary)
                    }
                    .padding(.horizontal, AtlasSpace.gutter)
                    .padding(.top, 10)

                    graph
                        .padding(.horizontal, 12)

                    Text(selIdentity == nil && selApp == nil
                         ? "点一张卡片，只看它连着的；再点一下打开详情。"
                         : "已聚焦：再点一次打开详情，点空白处取消。")
                        .font(.footnote)
                        .foregroundStyle(AtlasColor.tertiary)
                        .padding(.horizontal, AtlasSpace.gutter)
                }
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear { replay() }
        .sheet(item: $detailIdentity) { identity in
            IdentitySheet(identity: identity)
        }
        .sheet(item: $detailApp) { app in
            AppDetailSheet(app: app, owner: store.identity(for: app.id)?.label ?? "")
        }
    }

    private var focusedColor: Color? {
        if let selIdentity, let identity = identities.first(where: { $0.id == selIdentity }) {
            return identity.skin.color
        }
        if let selApp, let row = apps.first(where: { $0.app.id == selApp }) {
            return row.owner.skin.color
        }
        return nil
    }

    private func replay() {
        progress = 0
        withAnimation(.easeOut(duration: 1.0)) { progress = 1 }
    }

    // MARK: - 画布

    private var graph: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let leftW = width * 0.38
            let rightW = width * 0.42
            let leftX = CGFloat(0)
            let rightX = width - rightW
            let leftYs = distribute(count: identities.count, height: geo.size.height, inset: 34)
            let appYs = distribute(count: apps.count, height: geo.size.height, inset: 26)

            ZStack(alignment: .topLeading) {
                // 连线
                ForEach(apps.indices, id: \.self) { appIndex in
                    let row = apps[appIndex]
                    if let identityIndex = identities.firstIndex(where: { $0.id == row.owner.id }) {
                        let y1 = leftYs.indices.contains(identityIndex) ? leftYs[identityIndex] : 0
                        let y2 = appYs.indices.contains(appIndex) ? appYs[appIndex] : 0
                        let x1 = leftX + leftW + 5
                        let x2 = rightX - 5
                        let mid = (x1 + x2) / 2

                        Path { path in
                            path.move(to: CGPoint(x: x1, y: y1))
                            path.addCurve(
                                to: CGPoint(x: x2, y: y2),
                                control1: CGPoint(x: mid, y: y1),
                                control2: CGPoint(x: mid, y: y2)
                            )
                        }
                        .trim(from: 0, to: progress)
                        .stroke(
                            row.owner.skin.color.opacity(threadOpacity(identityID: row.owner.id, appID: row.app.id)),
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
                        )
                        .animation(.easeOut(duration: 0.85).delay(Double(appIndex) * 0.03), value: progress)
                        .animation(AtlasMotion.quick, value: selIdentity)
                        .animation(AtlasMotion.quick, value: selApp)
                    }
                }

                // 左列：身份
                ForEach(identities.indices, id: \.self) { index in
                    let identity = identities[index]
                    Button {
                        tap(identity: identity)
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
                        .frame(width: leftW, height: 42)
                        .background(
                            identity.skin.color.opacity(identityTileOpacity(identity.id)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    identity.skin.color.opacity(selIdentity == identity.id ? 0.95 : 0.32),
                                    lineWidth: selIdentity == identity.id ? 1.4 : 0.5
                                )
                        }
                    }
                    .buttonStyle(.plain)
                    .position(x: leftX + leftW / 2, y: safeY(leftYs, index))
                }

                // 右列：App
                ForEach(apps.indices, id: \.self) { index in
                    let row = apps[index]
                    Button {
                        tap(app: row.app)
                    } label: {
                        HStack(spacing: 8) {
                            AppTile(app: row.app, size: 24)
                            Text(row.app.name)
                                .font(.system(size: 13))
                                .foregroundStyle(AtlasColor.label)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .frame(width: rightW, height: 38)
                        .background(
                            AtlasColor.surface.opacity(appTileOpacity(row.app.id)),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    row.owner.skin.color.opacity(selApp == row.app.id ? 0.95 : 0),
                                    lineWidth: 1.2
                                )
                        }
                    }
                    .buttonStyle(.plain)
                    .position(x: rightX + rightW / 2, y: safeY(appYs, index))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(AtlasMotion.quick) {
                    selIdentity = nil
                    selApp = nil
                }
            }
        }
        .frame(height: canvasHeight)
    }

    private var canvasHeight: CGFloat {
        max(CGFloat(identities.count) * 92, CGFloat(apps.count) * 52) + 56
    }

    private func distribute(count: Int, height: CGFloat, inset: CGFloat) -> [CGFloat] {
        guard count > 0 else { return [] }
        let usable = max(height - inset * 2, 1)
        if count == 1 { return [height / 2] }
        let step = usable / CGFloat(count - 1)
        return (0..<count).map { inset + CGFloat($0) * step }
    }

    private func safeY(_ values: [CGFloat], _ index: Int) -> CGFloat {
        values.indices.contains(index) ? values[index] : 0
    }

    // MARK: - 选中逻辑

    private func tap(identity: Identity) {
        if selIdentity == identity.id {
            detailIdentity = identity
        } else {
            withAnimation(AtlasMotion.quick) {
                selIdentity = identity.id
                selApp = nil
            }
        }
    }

    private func tap(app: LinkedApp) {
        if selApp == app.id {
            detailApp = app
        } else {
            withAnimation(AtlasMotion.quick) {
                selApp = app.id
                selIdentity = nil
            }
        }
    }

    private func threadOpacity(identityID: UUID, appID: UUID) -> Double {
        if let selIdentity { return selIdentity == identityID ? 0.95 : 0.06 }
        if let selApp { return selApp == appID ? 0.95 : 0.06 }
        return 0.5
    }

    private func identityTileOpacity(_ id: UUID) -> Double {
        if let selIdentity { return selIdentity == id ? 0.22 : 0.06 }
        if let selApp {
            return apps.contains { $0.app.id == selApp && $0.owner.id == id } ? 0.22 : 0.06
        }
        return 0.14
    }

    private func appTileOpacity(_ id: UUID) -> Double {
        if let selApp { return selApp == id ? 1.0 : 0.25 }
        if let selIdentity {
            return apps.contains { $0.app.id == id && $0.owner.id == selIdentity } ? 1.0 : 0.2
        }
        return 1.0
    }
}

