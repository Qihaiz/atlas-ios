import SwiftUI

/// 平台图标（域名有内置资源就用，否则首字母）
struct PlatformTile: View {
    let platform: Platform
    var size: CGFloat

    private var radius: CGFloat { size * 0.225 }

    var body: some View {
        Group {
            if let icon = IconCatalog.image(domain: platform.domain) {
                icon
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.5)
                    }
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    platform.color.blended(with: .white, ratio: 0.22),
                                    platform.color
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Text(String(platform.name.prefix(1)).uppercased())
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
            }
        }
        .compositingGroup()
    }
}

/// 一层标签色标
struct LayerTag: View {
    let node: GraphNode

    var body: some View {
        Text(node.layerName)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(node.layerColor)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(node.layerColor.opacity(0.16), in: Capsule())
    }
}
