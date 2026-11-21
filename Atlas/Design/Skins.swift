import SwiftUI

/// 卡面配色：色值同时驱动卡面渐变、外投影、描边环与关系线。
struct SkinStop: Hashable, Codable {
    let at: Double
    let hex: UInt32
}

struct AtlasSkin: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let hex: UInt32
    let stops: [SkinStop]

    var color: Color { Color(hex: hex) }

    /// 145° 线性渐变（0.10,0 → 0.90,1）
    var gradient: LinearGradient {
        LinearGradient(
            stops: stops.map { Gradient.Stop(color: Color(hex: $0.hex), location: $0.at) },
            startPoint: UnitPoint(x: 0.10, y: 0.0),
            endPoint: UnitPoint(x: 0.90, y: 1.0)
        )
    }
}

extension AtlasSkin {
    static let deepSea = AtlasSkin(id: "deepSea", name: "深海", hex: 0x0A84FF, stops: [
        SkinStop(at: 0.00, hex: 0x56C6FF), SkinStop(at: 0.42, hex: 0x0A84FF), SkinStop(at: 1.00, hex: 0x3B2FD0)
    ])
    static let lime = AtlasSkin(id: "lime", name: "青柠", hex: 0x30D158, stops: [
        SkinStop(at: 0.00, hex: 0xD2F56A), SkinStop(at: 0.48, hex: 0x30D158), SkinStop(at: 1.00, hex: 0x0B7F6A)
    ])
    static let sunset = AtlasSkin(id: "sunset", name: "落日", hex: 0xFF9F0A, stops: [
        SkinStop(at: 0.00, hex: 0xFFDF5C), SkinStop(at: 0.42, hex: 0xFF9F0A), SkinStop(at: 1.00, hex: 0xFF3D5A)
    ])
    static let berry = AtlasSkin(id: "berry", name: "莓果", hex: 0xFF375F, stops: [
        SkinStop(at: 0.00, hex: 0xFF9BB8), SkinStop(at: 0.46, hex: 0xFF375F), SkinStop(at: 1.00, hex: 0x9E1470)
    ])
    static let aurora = AtlasSkin(id: "aurora", name: "极光", hex: 0xBF5AF2, stops: [
        SkinStop(at: 0.00, hex: 0xFF86DC), SkinStop(at: 0.44, hex: 0xBF5AF2), SkinStop(at: 1.00, hex: 0x4636EE)
    ])
    static let glacier = AtlasSkin(id: "glacier", name: "冰川", hex: 0x64D2FF, stops: [
        SkinStop(at: 0.00, hex: 0x9DF0FF), SkinStop(at: 0.40, hex: 0x4CC3FB), SkinStop(at: 1.00, hex: 0x2A6CF0)
    ])
    static let coral = AtlasSkin(id: "coral", name: "珊瑚", hex: 0xFF453A, stops: [
        SkinStop(at: 0.00, hex: 0xFFA36B), SkinStop(at: 0.46, hex: 0xFF453A), SkinStop(at: 1.00, hex: 0xC1185F)
    ])
    static let indigo = AtlasSkin(id: "indigo", name: "靛蓝", hex: 0x5E5CE6, stops: [
        SkinStop(at: 0.00, hex: 0x9A98FF), SkinStop(at: 0.46, hex: 0x5E5CE6), SkinStop(at: 1.00, hex: 0x1F1B78)
    ])
    static let bay = AtlasSkin(id: "bay", name: "海湾", hex: 0x00C7BE, stops: [
        SkinStop(at: 0.00, hex: 0x8AF5D6), SkinStop(at: 0.44, hex: 0x00C7BE), SkinStop(at: 1.00, hex: 0x0A62B0)
    ])
    static let obsidian = AtlasSkin(id: "obsidian", name: "曜石", hex: 0x3A3A3C, stops: [
        SkinStop(at: 0.00, hex: 0x76767C), SkinStop(at: 0.46, hex: 0x3A3A3C), SkinStop(at: 1.00, hex: 0x0D0D10)
    ])

    static let all: [AtlasSkin] = [
        .deepSea, .lime, .sunset, .berry, .aurora,
        .glacier, .coral, .indigo, .bay, .obsidian
    ]
}

