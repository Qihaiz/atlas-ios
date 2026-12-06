import Foundation

extension Store {
    // MARK: - 示例数据（四层齐全，用户名各不相同）

    static func samples() -> (identities: [Identity], platforms: [Platform], accounts: [Account], assets: [Entity]) {
        let me = Identity(kind: .email, value: "me@gmail.com", label: "Gmail", skin: .deepSea, note: "主力邮箱")
        let dev = Identity(kind: .email, value: "dev@outlook.com", label: "Outlook", skin: .aurora, note: "开发专用")
        let work = Identity(kind: .email, value: "hi@example.com", label: "域名邮箱", skin: .berry, note: "自定义域")
        let phone = Identity(kind: .phone, value: "+86 138 0000 1234", label: "中国移动", skin: .lime, note: "已实名")

        func platform(_ name: String) -> Platform {
            if let preset = PlatformPreset.match(name: name) { return Platform(from: preset) }
            return Platform(name: name)
        }

        let pGitHub = platform("GitHub")
        let pAWS = platform("AWS")
        let pCloudflare = platform("Cloudflare")
        let pOneKey = platform("OneKey")
        let pClaude = platform("Claude")
        let pChatGPT = platform("ChatGPT")
        let pWeChat = platform("微信")
        let pAlipay = platform("支付宝")
        let pBinance = platform("Binance")
        let pNamecheap = platform("Namecheap")
        let pVercel = platform("Vercel")
        let pNotion = platform("Notion")

        let aGitHub = Account(platformID: pGitHub.id, username: "octocat", identityIDs: [me.id, phone.id], loginMethod: .password, totpIn: "1Password", recoveryIn: "纸质记录")
        let aAWS = Account(platformID: pAWS.id, username: "1234-5678-9012", identityIDs: [me.id], loginMethod: .password, totpIn: "1Password")
        let aCloudflare = Account(platformID: pCloudflare.id, username: "dev@outlook.com", identityIDs: [dev.id], loginMethod: .password, totpIn: "Google Authenticator")
        let aOneKey = Account(platformID: pOneKey.id, username: "hi@example.com", identityIDs: [work.id], loginMethod: .password, recoveryIn: "纸质记录")
        let aClaude = Account(platformID: pClaude.id, username: "hi@example.com", identityIDs: [work.id], loginMethod: .google)
        let aChatGPT = Account(platformID: pChatGPT.id, username: "octocat", identityIDs: [me.id], loginMethod: .google)
        let aWeChat = Account(platformID: pWeChat.id, username: "wxid_8f2k", identityIDs: [phone.id], loginMethod: .sms)
        let aAlipay = Account(platformID: pAlipay.id, username: "138****1234", identityIDs: [phone.id], loginMethod: .password)
        let aBinance = Account(platformID: pBinance.id, username: "88213901", identityIDs: [me.id, phone.id], loginMethod: .password, totpIn: "1Password", recoveryIn: "1Password")
        let aNamecheap = Account(platformID: pNamecheap.id, username: "dev-outlook", identityIDs: [dev.id], loginMethod: .password)
        let aVercel = Account(platformID: pVercel.id, username: "octocat", identityIDs: [me.id], loginMethod: .google)
        let aNotion = Account(platformID: pNotion.id, username: "hi@example.com", identityIDs: [work.id], loginMethod: .password)

        var card = Entity(kind: .card)
        card.name = "OneKey 虚拟卡"
        card.platformID = pOneKey.id
        card.accountID = aOneKey.id
        card.brand = "Visa"
        card.last4 = "4321"
        card.expiry = Calendar.current.date(byAdding: .year, value: 2, to: Date())
        card.note = "扣 Claude / ChatGPT"

        var server = Entity(kind: .server)
        server.name = "Lightsail 东京"
        server.platformID = pAWS.id
        server.accountID = aAWS.id
        server.brand = "Lightsail"
        server.spec = "Linux / 2GB"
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
        server2.spec = "Linux / 1GB"
        server2.region = "🇸🇬 新加坡"
        server2.expiry = Calendar.current.date(byAdding: .day, value: 96, to: Date())
        server2.amount = "3.5"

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

        let platforms = [pGitHub, pAWS, pCloudflare, pOneKey, pClaude, pChatGPT, pWeChat, pAlipay, pBinance, pNamecheap, pVercel, pNotion]
        let accounts = [aGitHub, aAWS, aCloudflare, aOneKey, aClaude, aChatGPT, aWeChat, aAlipay, aBinance, aNamecheap, aVercel, aNotion]
        let assets = [card, server, server2, sub, sub2, domain]

        return ([me, dev, work, phone], platforms, accounts, assets)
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
                    !app.handle.isEmpty && $0.platformID == platform.id && $0.username == app.handle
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
