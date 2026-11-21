import SwiftUI
import UIKit

/// 图标目录：优先用内置 Asset（112 个，提取自 Web 版 icons/），
/// 找不到时退回预设库匹配，再退回首字母色块。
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

/// App 图标瓦片：白底圆角 + 图标内缩 16%（对应 .fav{background:#fff} / img 68%）
struct AppTile: View {
    let app: LinkedApp
    var size: CGFloat

    var body: some View {
        Group {
            if let icon = IconCatalog.image(name: app.name, domain: app.domain) {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .fill(Color.white)
                    icon
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.16)
                }
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    app.color.opacity(0.85).blended(with: .white),
                                    app.color
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Text(String(app.name.prefix(1)).uppercased())
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

extension Color {
    /// 近似 color-mix(in srgb, c 72%, #fff)
    func blended(with other: Color) -> Color {
        Color(uiColor: UIColor(self).blended(with: UIColor(other), ratio: 0.28))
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
