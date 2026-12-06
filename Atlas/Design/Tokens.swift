import SwiftUI

// MARK: - 颜色

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

enum AtlasColor {
    static let bg = Color.black
    static let surface = Color.white.opacity(0.06)
    static let surfaceSolid = Color(hex: 0x1C1C1E)
    static let surface2 = Color(hex: 0x2C2C2E)
    static let fill = Color(hex: 0x767680, opacity: 0.24)
    static let fill2 = Color(hex: 0x767680, opacity: 0.36)
    static let label = Color(hex: 0xF5F5F7)
    static let secondary = Color(hex: 0xEBEBF5, opacity: 0.58)
    static let tertiary = Color(hex: 0xEBEBF5, opacity: 0.28)
    static let separator = Color.white.opacity(0.08)
    static let tint = Color(hex: 0x0A84FF)
    static let danger = Color(hex: 0xFF453A)

    static let green = Color(hex: 0x30D158)
    static let amber = Color(hex: 0xFFD60A)
    static let orange = Color(hex: 0xFF9F0A)
}

// MARK: - 圆角（连续圆角，视觉更圆滑）

enum AtlasRadius {
    static let card: CGFloat = 24
    static let iconLG: CGFloat = 20
    static let sheet: CGFloat = 30
    static let group: CGFloat = 20
    static let icon: CGFloat = 10
    static let chip: CGFloat = 9
    static let stack: CGFloat = 7
}

// MARK: - 间距

enum AtlasSpace {
    static let gutter: CGFloat = 18
    static let section: CGFloat = 26
    static let headGap: CGFloat = 10
    static let row: CGFloat = 50
}

// MARK: - 字体（整体收一档）

enum AtlasFont {
    static let display = Font.title.weight(.bold)
    static let hero = Font.title2.weight(.bold)
    static let h2 = Font.headline
    static let count = Font.title.weight(.bold)
    static let value = Font.title3.weight(.semibold)
    static let cell = Font.body
    static let sub = Font.subheadline
    static let hint = Font.caption
    static let mini = Font.caption2
    static let tab = Font.caption2.weight(.medium)
}

// MARK: - 页面光晕

struct GlowBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var color: Color

    var body: some View {
        GeometryReader { geo in
            RadialGradient(
                colors: [color.opacity(0.40), color.opacity(0.0)],
                center: UnitPoint(x: 0.5, y: 0.10),
                startRadius: 0,
                endRadius: max(geo.size.width, geo.size.height) * 0.72
            )
            .opacity(0.62)
            .animation(reduceMotion ? nil : AtlasMotion.smooth, value: color)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - 玻璃

private struct AtlasGlass: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(AtlasColor.surfaceSolid, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else if #available(iOS 26.0, *) {
            if let tint { content.glassEffect(.regular.tint(tint).interactive(), in: .rect(cornerRadius: cornerRadius)) }
            else { content.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius)) }
        } else {
            content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
        }
    }
}

extension View {
    func atlasGlass(cornerRadius: CGFloat = AtlasRadius.group, tint: Color? = nil) -> some View {
        modifier(AtlasGlass(cornerRadius: cornerRadius, tint: tint))
    }
}

// MARK: - 「一片玻璃」的分组表面（替代纯灰板）

struct AtlasSurface: ViewModifier {
    var radius: CGFloat = AtlasRadius.group
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(reduceTransparency ? AtlasColor.surfaceSolid : AtlasColor.surface2, in: shape)
            .overlay {
                // 顶部高光，模拟玻璃受光
                shape
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.14), Color.clear, Color.white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.8
                    )
                    .allowsHitTesting(false)
            }
            .overlay {
                shape
                    .strokeBorder(Color.white.opacity(0.04), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    func atlasSurface(radius: CGFloat = AtlasRadius.group) -> some View {
        modifier(AtlasSurface(radius: radius))
    }
}

