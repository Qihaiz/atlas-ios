import SwiftUI
import UIKit

// MARK: - 全局「打码」开关

/// 一处开关，全 App 生效。为让纯函数/静态 helper 也能读到，
/// 这里保留一个静态镜像；RootView 在开关变化时同步并重建界面。
enum Privacy {
    static var on = false
}

enum Mask {
    /// 邮箱 → a•••@g•••；长号码 → ••• •••• 1234；其它 → 首字母 + 点
    static func of(_ text: String) -> String {
        guard Privacy.on, !text.isEmpty else { return text }
        if text.contains("@") {
            let parts = text.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false)
            let name = String(parts[0])
            let domain = parts.count > 1 ? String(parts[1]) : ""
            let keep = min(2, max(1, name.count / 3))
            let head = String(name.prefix(keep))
            let dot = String(repeating: "•", count: 3)
            let domainHead = domain.split(separator: ".").first.map(String.init) ?? domain
            return head + dot + "@" + String(domainHead.prefix(1)) + dot
        }
        let digits = text.filter(\.isNumber)
        if digits.count >= 7 {
            return "••• •••• " + String(digits.suffix(4))
        }
        if text.count <= 2 { return String(repeating: "•", count: max(1, text.count)) }
        return String(text.prefix(1)) + String(repeating: "•", count: min(6, max(2, text.count - 1)))
    }
}

// MARK: - 背景

/// 纯黑，或用户自己挑的一张照片（压暗后铺满）。
final class Appearance: ObservableObject {
    static let shared = Appearance()

    enum Backdrop: String {
        case black
        case image
    }

    @Published private(set) var backdrop: Backdrop
    @Published private(set) var image: UIImage?
    @Published private(set) var version: Int

    private let defaults = UserDefaults.standard

    private init() {
        backdrop = Backdrop(rawValue: defaults.string(forKey: "atlas.backdrop") ?? "") ?? .black
        version = defaults.integer(forKey: "atlas.backdropVersion")
        image = Self.loadImage()
        if image == nil { backdrop = .black }
    }

    private static var folder: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Atlas", isDirectory: true)
    }

    private static var fileURL: URL? {
        folder?.appendingPathComponent("backdrop.jpg")
    }

    private static func loadImage() -> UIImage? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    @discardableResult
    func setImage(data: Data) -> Bool {
        guard let picked = UIImage(data: data) else { return false }
        let scaled = Self.downscaled(picked, maxSide: 2000)
        guard let jpeg = scaled.jpegData(compressionQuality: 0.9) else { return false }
        guard let url = Self.fileURL else { return false }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        do {
            try jpeg.write(to: url, options: .atomic)
        } catch {
            return false
        }
        image = scaled
        backdrop = .image
        bump()
        return true
    }

    func clear() {
        if let url = Self.fileURL { try? FileManager.default.removeItem(at: url) }
        image = nil
        backdrop = .black
        bump()
    }

    private func bump() {
        version += 1
        defaults.set(backdrop.rawValue, forKey: "atlas.backdrop")
        defaults.set(version, forKey: "atlas.backdropVersion")
    }

    private static func downscaled(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

/// 所有页面共用的底：黑底 + 可选照片 + 压暗层
struct AtlasBackdrop: View {
    @ObservedObject private var appearance = Appearance.shared
    var dim: Double = 0.5

    init(dim: Double = 0.5) {
        self.dim = dim
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                AtlasColor.bg

                if let image = appearance.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .overlay(Color.black.opacity(dim))
                        .transition(.opacity)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(AtlasMotion.smooth, value: appearance.version)
    }
}
