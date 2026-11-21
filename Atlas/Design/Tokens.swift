import SwiftUI

// MARK: - 颜色（提取自 styles.css :root）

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
    static let surface = Color.white.opacity(0.07)
    static let surfaceSolid = Color(hex: 0x1C1C1E)
    static let surface2 = Color(hex: 0x2C2C2E)
    static let fill = Color(hex: 0x767680, opacity: 0.24)
    static let fill2 = Color(hex: 0x767680, opacity: 0.36)
    static let label = Color(hex: 0xF5F5F7)
    static let secondary = Color(hex: 0xEBEBF5, opacity: 0.6)
    static let tertiary = Color(hex: 0xEBEBF5, opacity: 0.3)
    static let separator = Color.white.opacity(0.1)
    static let tint = Color(hex: 0x0A84FF)
    static let danger = Color(hex: 0xFF453A)
}

// MARK: - 圆角标尺

enum AtlasRadius {
    static let card: CGFloat = 22
    static let iconLG: CGFloat = 20
    static let sheet: CGFloat = 28
    static let group: CGFloat = 14
    static let icon: CGFloat = 10
    static let chip: CGFloat = 8
    static let stack: CGFloat = 7
}

// MARK: - 间距标尺

enum AtlasSpace {
    static let gutter: CGFloat = 20
    static let section: CGFloat = 30
    static let headGap: CGFloat = 12
    static let row: CGFloat = 56
}

// MARK: - 字体（负字距随字号递增）

enum AtlasFont {
    static let display = Font.system(size: 34, weight: .bold)
    static let hero = Font.system(size: 30, weight: .bold)
    static let h2 = Font.system(size: 22, weight: .bold)
    static let count = Font.system(size: 30, weight: .bold)
    static let value = Font.system(size: 21, weight: .semibold)
    static let cell = Font.system(size: 17)
    static let sub = Font.system(size: 13.5)
    static let hint = Font.system(size: 13)
    static let mini = Font.system(size: 11.5)
    static let tab = Font.system(size: 10.5, weight: .medium)
}

// MARK: - 页面光晕（跟随当前卡色）

struct GlowBackground: View {
    var color: Color

    var body: some View {
        GeometryReader { geo in
            RadialGradient(
                colors: [color.opacity(0.42), color.opacity(0.0)],
                center: UnitPoint(x: 0.5, y: 0.12),
                startRadius: 0,
                endRadius: max(geo.size.width, geo.size.height) * 0.75
            )
            .opacity(0.75)
            .blur(radius: 8)
            .animation(AtlasMotion.smooth, value: color)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - 玻璃

extension View {
    /// 原生 Liquid Glass（iOS 26+），旧系统退回材质。
    @ViewBuilder
    func atlasGlass(cornerRadius: CGFloat = AtlasRadius.group, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint).interactive(), in: .rect(cornerRadius: cornerRadius))
            } else {
                self.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            self.background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
    }
}
