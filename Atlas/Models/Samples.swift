import Foundation

extension Store {
    // MARK: - 示例数据（四层齐全）

    static func samples() -> (identities: [Identity], platforms: [Platform], accounts: [Account], assets: [Entity]) {
        let me = Identity(kind: .email, value: "me@gmail.com", label: "主力邮箱", skin: .deepSea, note: "已开两步验证")
        let dev = Identity(kind: .email, value: "dev@outlook.com", label: "开发专用", skin: .aurora, note: "只收验证码")
        let phone = Identity(kind: .phone, value: "+86 138 0000 1234", label: "主力手机号", skin: .lime, note: "中国移动 · 已实名")

        let pGitHub = Platform(from: PlatformPreset.match(name: "GitHub") ?? PlatformPreset(name: "GitHub", domain: "github.com", category: "开发", hex: 0x24292F))
        let pAWS = Platform(from: PlatformPreset.match(name: "AWS") ?? PlatformPreset(name: "AWS", domain: "aws.amazon.com", category: "云服务", hex: 0xFF9900))
        let pCloudflare = Platform(from: PlatformPreset.match(name: "Cloudflare") ?? PlatformPreset(name: "Cloudflare", domain: "cloudflare.com", category: "开发", hex: 0xF38020))
        let pOneKey = Platform(from: PlatformPreset.match(name: "OneKey") ?? PlatformPreset(name: "OneKey", domain: "onekey.so", category: "加密", hex: 0x2B2B2B))
        let pClaude = Platform(from: PlatformPreset.match(name: "Claude") ?? PlatformPreset(name: "Claude", domain: "claude.ai", category: "AI", hex: 0xD97757))
        let pChatGPT = Platform(from: PlatformPreset.match(name: "ChatGPT") ?? PlatformPreset(name: "ChatGPT", domain: "chatgpt.com", category: "AI", hex: 0x10A37F))
        let pWeChat = Platform(from: PlatformPreset.match(name: "微信") ?? PlatformPreset(name: "微信", domain: "weixin.qq.com", category: "社交", hex: 0x07C160))
        let pAlipay = Platform(from: PlatformPreset.match(name: "支付宝") ?? PlatformPreset(name: "支付宝", domain: "alipay.com", category: "支付金融", hex: 0x1677FF))
        let pBinance = Platform(from: PlatformPreset.match(name: "Binance") ?? PlatformPreset(name: "Binance", domain: "binance.com", category: "加密", hex: 0xF0B90B))
        let pNamecheap = Platform(from: PlatformPreset.match(name: "Namecheap") ?? PlatformPreset(name: "Namecheap", domain: "namecheap.com", category: "域名", hex: 0xDE3723))

        let aGitHub = Account(platformID: pGitHub.id, username: "octocat", identityIDs: [me.id, phone.id], loginMethod: .password, totpIn: "1Password", recoveryIn: "Bitwarden")
        let aAWS = Account(platformID: pAWS.id, username: "me@gmail.com", identityIDs: [me.id], loginMethod: .password, totpIn: "1Password")
        let aCloudflare = Account(platformID: pCloudflare.id, username: "dev", identityIDs: [dev.id], loginMethod: .password)
        let aClaude = Account(platformID: pClaude.id, username: "me", identityIDs: [me.id], loginMethod: .google)
        let aChatGPT = Account(platformID: pChatGPT.id, username: "me", identityIDs: [me.id], loginMethod: .google)
        let aOneKey = Account(platformID: pOneKey.id, username: "me", identityIDs: [me.id], loginMethod: .password, recoveryIn: "纸质 #3")
        let aWeChat = Account(platformID: pWeChat.id, username: "13800001234", identityIDs: [phone.id], loginMethod: .sms)
        let aAlipay = Account(platformID: pAlipay.id, username: "13800001234", identityIDs: [phone.id], loginMethod: .password)
        let aBinance = Account(platformID: pBinance.id, username: "me", identityIDs: [me.id, phone.id], loginMethod: .password, totpIn: "1Password")
        let aNamecheap = Account(platformID: pNamecheap.id, username: "me", identityIDs: [dev.id], loginMethod: .password)

        var card = Entity(kind: .card)
        card.name = "OneKey · 4321"
        card.platformID = pOneKey.id
        card.accountID = aOneKey.id
        card.brand = "Visa"
        card.last4 = "4321"
        card.expiry = Calendar.current.date(byAdding: .year, value: 2, to: Date())
        card.note = "扣 Claude / ChatGPT 订阅"

        var server = Entity(kind: .server)
        server.name = "Lightsail 东京"
        server.platformID = pAWS.id
        server.accountID = aAWS.id
        server.brand = "Lightsail"
        server.spec = "Linux/2GB"
        server.region = "🇯🇵 东京"
        server.expiry = Calendar.current.date(byAdding: .day, value: 12, to: Date())
        server.amount = "5"
        var node = ProxyNode()
        node.protocolName = "vless"
        node.port = "443"
        node.note = "主节点"
        server.nodes = [node]

        var server2 = Entity(kind: .server)
        server2.name = "Lightsail 新加坡"
        server2.platformID = pAWS.id
        server2.accountID = aAWS.id
        server2.brand = "Lightsail"
        server2.spec = "Linux/1GB"
        server2.region = "🇸🇬 新加坡"
        server2.expiry = Calendar.current.date(byAdding: .day, value: 96, to: Date())
        server2.amount = "3.5"
        var node2 = ProxyNode()
        node2.protocolName = "trojan"
        node2.port = "8443"
        server2.nodes = [node2]

        var sub = Entity(kind: .subscription)
        sub.name = "Claude Pro"
        sub.platformID = pClaude.id
        sub.accountID = aClaude.id
        sub.amount = "20"
        sub.currency = "USD"
        sub.cycle = "每月"
        sub.expiry = Calendar.current.date(byAdding: .day, value: 4, to: Date())
        sub.cardAssetID = card.id

        var sub2 = Entity(kind: .subscription)
        sub2.name = "ChatGPT Plus"
        sub2.platformID = pChatGPT.id
        sub2.accountID = aChatGPT.id
        sub2.amount = "20"
        sub2.currency = "USD"
        sub2.cycle = "每月"
        sub2.expiry = Calendar.current.date(byAdding: .day, value: -3, to: Date())
        sub2.autoRenew = false
        sub2.cardAssetID = card.id

        var domain = Entity(kind: .domain)
        domain.name = "example.com"
        domain.platformID = pNamecheap.id
        domain.expiry = Calendar.current.date(byAdding: .day, value: 210, to: Date())

        let platforms = [pGitHub, pAWS, pCloudflare, pOneKey, pClaude, pChatGPT, pWeChat, pAlipay, pBinance, pNamecheap]
        let accounts = [aGitHub, aAWS, aCloudflare, aClaude, aChatGPT, aOneKey, aWeChat, aAlipay, aBinance, aNamecheap]
        let assets = [card, server, server2, sub, sub2, domain]

        return ([me, dev, phone], platforms, accounts, assets)
    }

    // MARK: - v1 → v2 迁移

    static func migrate(_ archive: Archive) -> Archive {
        var result = archive
        result.version = 2

        var byName: [String: Platform] = [:]
        for platform in result.platforms {
            byName[platform.name.lowercased()] = platform
        }

        var newAccounts = result.accounts

        for identity in result.identities {
            for app in identity.linked {
                let key = app.name.lowercased()
                var platform = byName[key]
                if platform == nil {
                    let created = Platform(
                        name: app.name,
                        domain: app.domain,
                        category: app.category,
                        hex: app.hex
                    )
                    result.platforms.append(created)
                    byName[key] = created
                    platform = created
                }
                guard let platform else { continue }

                if let index = newAccounts.firstIndex(where: {
                    $0.platformID == platform.id && $0.username == app.handle
                }) {
                    if !newAccounts[index].identityIDs.contains(identity.id) {
                        newAccounts[index].identityIDs.append(identity.id)
                    }
                } else {
                    newAccounts.append(
                        Account(
                            platformID: platform.id,
                            username: app.handle,
                            identityIDs: [identity.id]
                        )
                    )
                }
            }
        }

        result.accounts = newAccounts
        for index in result.identities.indices {
            result.identities[index].linked = []
        }
        return result
    }
}
