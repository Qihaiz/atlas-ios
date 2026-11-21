import SwiftUI

/// 资产图标：优先用「该资产自己的东西」——
/// 卡片 → 卡组织；服务器 / 订阅 / 域名 → 关联平台；再不行用域名图标；最后退默认图标。
/// 所有图标都走同一个 IconTile，观感与平台图标完全一致。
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
            if asset.kind == .card,
               let brandDomain,
               let icon = IconCatalog.image(domain: brandDomain) {
                IconTile(image: icon, size: size)
            } else if let platform = store.platform(asset.platformID) {
                PlatformTile(platform: platform, size: size)
            } else if asset.kind == .domain, let icon = IconCatalog.image(domain: asset.name) {
                IconTile(image: icon, size: size)
            } else {
                EntityBadge(kind: asset.kind, size: size)
            }
        }
    }
}
