import SwiftUI
import UIKit

/// 图标目录：内置 112 个 Asset（提取自 Web 版 icons/）。
/// 关键：源图本身就是"满幅方块 + 自带圆角/背景"，所以**不能再套白底、不能内缩**，
/// 否则会出现双圆角 + 白边，看起来生硬割裂。这里只做裁切 + 一条极细描边。
enum IconCatalog {
    static func image(domain: String) -> Image? {
        let key = domain.lowercased()
        guard !key.isEmpty else { return nil }
        if UIImage(named: key) != nil { return Image(key) }
        if let preset = AppPreset.match(domain: key), UIImage(named: preset.domain) != nil {
            return Image(preset.domain)
        }
        return nil
    }

    static func image(name: String, domain: String) -> Image? {
        if let byDomain = image(domain: domain) { return byDomain }
        if let preset = AppPreset.match(name: name), UIImage(named: preset.domain) != nil {
            return Image(preset.domain)
        }
        return nil
    }
}

/// App 图标瓦片：满幅裁切 + 连续圆角（squircle 感），无白底、无内缩。
struct AppTile: View {
    let name: String
    let domain: String
    let hex: UInt32
    var size: CGFloat

    init(app: LinkedApp, size: CGFloat) {
        self.name = app.name
        self.domain = app.domain
        self.hex = app.hex
        self.size = size
    }

    init(name: String, domain: String, hex: UInt32, size: CGFloat) {
        self.name = name
        self.domain = domain
        self.hex = hex
        self.size = size
    }

    private var radius: CGFloat { size * 0.225 }

    var body: some View {
        Group {
            if let icon = IconCatalog.image(name: name, domain: domain) {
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
                                colors: [Color(hex: hex).blended(with: .white, ratio: 0.22), Color(hex: hex)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Text(String(name.prefix(1)).uppercased())
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
            }
        }
        .compositingGroup()
    }
}

/// 已合并的 App 节点：同名 App 只出现一次，挂多个身份。
struct AppNode: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let domain: String
    let hex: UInt32
    let category: String
    var identities: [Identity]

    var color: Color { Color(hex: hex) }

    static func == (lhs: AppNode, rhs: AppNode) -> Bool {
        lhs.name == rhs.name && lhs.identities.map(\.id) == rhs.identities.map(\.id)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}

extension Color {
    /// 近似 color-mix(in srgb, c 78%, #fff)
    func blended(with other: Color, ratio: CGFloat) -> Color {
        Color(uiColor: UIColor(self).blended(with: UIColor(other), ratio: ratio))
    }
}

extension UIColor {
    func blended(with other: UIColor, ratio: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(
            red: r1 + (r2 - r1) * ratio,
            green: g1 + (g2 - g1) * ratio,
            blue: b1 + (b2 - b1) * ratio,
            alpha: a1 + (a2 - a1) * ratio
        )
    }
}
