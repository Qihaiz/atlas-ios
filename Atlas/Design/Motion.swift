import SwiftUI

/// 动效标尺。数值由 CSS 曲线换算：
/// cubic-bezier(.32,.72,0,1) → smooth（高阻尼，长尾）
/// cubic-bezier(.34,1.45,.64,1) → bounce（有过冲）
enum AtlasMotion {
    /// 主曲线：位移、入场、卡片位姿
    static let smooth = Animation.spring(response: 0.45, dampingFraction: 0.92)
    /// 按压回弹：会越过目标再回来
    static let bounce = Animation.spring(response: 0.35, dampingFraction: 0.58)
    /// 分段控件滑块
    static let thumb = Animation.spring(response: 0.50, dampingFraction: 0.70)
    /// Coverflow 跟随
    static let cover = Animation.spring(response: 0.40, dampingFraction: 0.86)
    /// 颜色、透明度
    static let quick = Animation.easeOut(duration: 0.2)

    // 延迟阶梯
    static let staggerGrid: Double = 0.022
    static let staggerList: Double = 0.025
    static let staggerThread: Double = 0.018
    static let staggerCard: Double = 0.07
    static let staggerSheetLayer: Double = 0.04
}

/// 卡片宽高比（信用卡 1.586:1）
enum AtlasCard {
    static let aspect: CGFloat = 1.586
    static func width(for screenWidth: CGFloat) -> CGFloat {
        min(screenWidth * 0.78, 340)
    }
}
