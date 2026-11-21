import SwiftUI

/// 资产图标：优先用「该资产自己的东西」——
/// 卡片 → 卡组织；服务器 / 订阅 / 域名 → 关联平台；再不行用域名图标；最后退默认图标。
struct AssetIcon: View {
    @EnvironmentObject private var store: Store

    let asset: Entity
    var size: CGFloat

    private var brandDomain: String? {
        switch asset.brand {
        case "Visa": return "visa.com"
        case "Mastercard": return "mastercard.com"
        case "银联": return "unionpay.com"
        case "Amex": return "americanexpress.com"
        default: return nil
        }
    }

    var body: some View {
        Group {
            if asset.kind == .card, let brandDomain, let icon = IconCatalog.image(domain: brandDomain) {
                tile(icon)
            } else if let platform = store.platform(asset.platformID) {
                PlatformTile(platform: platform, size: size)
            } else if asset.kind == .domain, let icon = IconCatalog.image(domain: asset.name) {
                tile(icon)
            } else {
                EntityBadge(kind: asset.kind, size: size)
            }
        }
    }

    private func tile(_ image: Image) -> some View {
        let radius = size * 0.225
        return ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.white)
            image
                .resizable()
                .scaledToFit()
                .padding(size * 0.18)
        }
        .frame(width: size, height: size)
        .overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.1), lineWidth: 0.5)
        }
    }
}
