// AUTO-GENERATED from atlas-web-code/app.js PRESETS. Do not edit by hand.
import Foundation

struct AppPreset: Identifiable, Hashable {
    var id: String { domain.isEmpty ? name : domain }
    let name: String
    let domain: String
    let category: String
    let hex: UInt32
}

extension AppPreset {
    static let all: [AppPreset] = [
        AppPreset(name: "微信", domain: "weixin.qq.com", category: "社交", hex: 0x07C160),
        AppPreset(name: "QQ", domain: "qq.com", category: "社交", hex: 0x12B7F5),
        AppPreset(name: "微博", domain: "weibo.com", category: "社交", hex: 0xE6162D),
        AppPreset(name: "小红书", domain: "xiaohongshu.com", category: "社交", hex: 0xFF2442),
        AppPreset(name: "知乎", domain: "zhihu.com", category: "社交", hex: 0x0066FF),
        AppPreset(name: "抖音", domain: "douyin.com", category: "娱乐", hex: 0xFE2C55),
        AppPreset(name: "哔哩哔哩", domain: "bilibili.com", category: "娱乐", hex: 0xFB7299),
        AppPreset(name: "网易云音乐", domain: "music.163.com", category: "娱乐", hex: 0xE60026),
        AppPreset(name: "淘宝", domain: "taobao.com", category: "购物", hex: 0xFF5000),
        AppPreset(name: "京东", domain: "jd.com", category: "购物", hex: 0xE1251B),
        AppPreset(name: "拼多多", domain: "pinduoduo.com", category: "购物", hex: 0xE02E24),
        AppPreset(name: "闲鱼", domain: "goofish.com", category: "购物", hex: 0xFFDA44),
        AppPreset(name: "美团", domain: "meituan.com", category: "出行", hex: 0xFFC300),
        AppPreset(name: "携程", domain: "ctrip.com", category: "出行", hex: 0x2577E3),
        AppPreset(name: "12306", domain: "12306.cn", category: "出行", hex: 0x3B6FD8),
        AppPreset(name: "高德地图", domain: "amap.com", category: "出行", hex: 0x0091FF),
        AppPreset(name: "支付宝", domain: "alipay.com", category: "支付金融", hex: 0x1677FF),
        AppPreset(name: "百度", domain: "baidu.com", category: "工具", hex: 0x2932E1),
        AppPreset(name: "GitHub", domain: "github.com", category: "开发", hex: 0x6E40C9),
        AppPreset(name: "Gitee", domain: "gitee.com", category: "开发", hex: 0xC71D23),
        AppPreset(name: "Cloudflare", domain: "cloudflare.com", category: "开发", hex: 0xF38020),
        AppPreset(name: "Vercel", domain: "vercel.com", category: "开发", hex: 0x555555),
        AppPreset(name: "Google", domain: "google.com", category: "工具", hex: 0x4285F4),
        AppPreset(name: "Apple ID", domain: "apple.com", category: "工具", hex: 0x8E8E93),
        AppPreset(name: "Microsoft", domain: "microsoft.com", category: "工具", hex: 0x00A4EF),
        AppPreset(name: "Notion", domain: "notion.so", category: "工具", hex: 0x6B6B6B),
        AppPreset(name: "Figma", domain: "figma.com", category: "工具", hex: 0xA259FF),
        AppPreset(name: "ChatGPT", domain: "chatgpt.com", category: "AI", hex: 0x10A37F),
        AppPreset(name: "Claude", domain: "claude.ai", category: "AI", hex: 0xD97757),
        AppPreset(name: "Gemini", domain: "gemini.google.com", category: "AI", hex: 0x4796E3),
        AppPreset(name: "DeepSeek", domain: "deepseek.com", category: "AI", hex: 0x4D6BFE),
        AppPreset(name: "Kimi", domain: "kimi.com", category: "AI", hex: 0x1F1F1F),
        AppPreset(name: "Steam", domain: "steampowered.com", category: "游戏", hex: 0x1B2838),
        AppPreset(name: "Epic Games", domain: "epicgames.com", category: "游戏", hex: 0x313131),
        AppPreset(name: "米哈游", domain: "mihoyo.com", category: "游戏", hex: 0x2AA4F4),
        AppPreset(name: "Discord", domain: "discord.com", category: "社交", hex: 0x5865F2),
        AppPreset(name: "Telegram", domain: "telegram.org", category: "社交", hex: 0x26A5E4),
        AppPreset(name: "X", domain: "x.com", category: "社交", hex: 0x3A3A3A),
        AppPreset(name: "Instagram", domain: "instagram.com", category: "社交", hex: 0xE1306C),
        AppPreset(name: "Netflix", domain: "netflix.com", category: "娱乐", hex: 0xE50914),
        AppPreset(name: "Spotify", domain: "spotify.com", category: "娱乐", hex: 0x1DB954),
        AppPreset(name: "YouTube", domain: "youtube.com", category: "娱乐", hex: 0xFF0000),
        AppPreset(name: "Binance", domain: "binance.com", category: "加密", hex: 0xF0B90B),
        AppPreset(name: "OKX", domain: "okx.com", category: "加密", hex: 0x3A3A3A),
        AppPreset(name: "MetaMask", domain: "metamask.io", category: "加密", hex: 0xF6851B),
        AppPreset(name: "PayPal", domain: "paypal.com", category: "支付金融", hex: 0x003087),
        AppPreset(name: "Amazon", domain: "amazon.com", category: "购物", hex: 0xFF9900),
        AppPreset(name: "QQ 邮箱", domain: "mail.qq.com", category: "工具", hex: 0x12B7F5),
        AppPreset(name: "网易邮箱", domain: "mail.163.com", category: "工具", hex: 0xD7000F),
        AppPreset(name: "Outlook", domain: "outlook.com", category: "工具", hex: 0x0078D4),
        AppPreset(name: "iCloud", domain: "icloud.com", category: "工具", hex: 0x3693F3),
        AppPreset(name: "快手", domain: "kuaishou.com", category: "娱乐", hex: 0xFF4906),
        AppPreset(name: "豆瓣", domain: "douban.com", category: "社交", hex: 0x2E963D),
        AppPreset(name: "腾讯视频", domain: "v.qq.com", category: "娱乐", hex: 0xFF7F00),
        AppPreset(name: "爱奇艺", domain: "iqiyi.com", category: "娱乐", hex: 0x00BE06),
        AppPreset(name: "优酷", domain: "youku.com", category: "娱乐", hex: 0x1EBEFF),
        AppPreset(name: "QQ 音乐", domain: "y.qq.com", category: "娱乐", hex: 0x31C27C),
        AppPreset(name: "喜马拉雅", domain: "ximalaya.com", category: "娱乐", hex: 0xF86442),
        AppPreset(name: "百度网盘", domain: "pan.baidu.com", category: "工具", hex: 0x06A7FF),
        AppPreset(name: "阿里云盘", domain: "alipan.com", category: "工具", hex: 0x637DFF),
        AppPreset(name: "夸克", domain: "quark.cn", category: "工具", hex: 0x4A5CFF),
        AppPreset(name: "钉钉", domain: "dingtalk.com", category: "工具", hex: 0x3296FA),
        AppPreset(name: "飞书", domain: "feishu.cn", category: "工具", hex: 0x3370FF),
        AppPreset(name: "企业微信", domain: "work.weixin.qq.com", category: "工具", hex: 0x2B85E4),
        AppPreset(name: "腾讯会议", domain: "meeting.tencent.com", category: "工具", hex: 0x006EFF),
        AppPreset(name: "WPS", domain: "wps.cn", category: "工具", hex: 0xE8463A),
        AppPreset(name: "饿了么", domain: "ele.me", category: "出行", hex: 0x0097FF),
        AppPreset(name: "大众点评", domain: "dianping.com", category: "出行", hex: 0xFF6633),
        AppPreset(name: "滴滴出行", domain: "didiglobal.com", category: "出行", hex: 0xFF7E33),
        AppPreset(name: "飞猪", domain: "fliggy.com", category: "出行", hex: 0xFFC900),
        AppPreset(name: "去哪儿", domain: "qunar.com", category: "出行", hex: 0x00BCD4),
        AppPreset(name: "得物", domain: "dewu.com", category: "购物", hex: 0x1A1A1A),
        AppPreset(name: "唯品会", domain: "vip.com", category: "购物", hex: 0xF10180),
        AppPreset(name: "云闪付", domain: "unionpay.com", category: "支付金融", hex: 0xE60012),
        AppPreset(name: "招商银行", domain: "cmbchina.com", category: "支付金融", hex: 0xC8152D),
        AppPreset(name: "腾讯云", domain: "cloud.tencent.com", category: "开发", hex: 0x006EFF),
        AppPreset(name: "阿里云", domain: "aliyun.com", category: "开发", hex: 0xFF6A00),
        AppPreset(name: "Hugging Face", domain: "huggingface.co", category: "开发", hex: 0xFFB000),
        AppPreset(name: "Docker", domain: "docker.com", category: "开发", hex: 0x1D63ED),
        AppPreset(name: "npm", domain: "npmjs.com", category: "开发", hex: 0xCB3837),
        AppPreset(name: "Cursor", domain: "cursor.com", category: "AI", hex: 0x2F2F2F),
        AppPreset(name: "豆包", domain: "doubao.com", category: "AI", hex: 0x3C6CFF),
        AppPreset(name: "通义", domain: "tongyi.aliyun.com", category: "AI", hex: 0x615CED),
        AppPreset(name: "智谱清言", domain: "chatglm.cn", category: "AI", hex: 0x3859FF),
        AppPreset(name: "文心一言", domain: "yiyan.baidu.com", category: "AI", hex: 0x2932E1),
        AppPreset(name: "Perplexity", domain: "perplexity.ai", category: "AI", hex: 0x20808D),
        AppPreset(name: "Midjourney", domain: "midjourney.com", category: "AI", hex: 0x3A3A3A),
        AppPreset(name: "OpenRouter", domain: "openrouter.ai", category: "AI", hex: 0x6467F2),
        AppPreset(name: "Poe", domain: "poe.com", category: "AI", hex: 0x5D5CDE),
        AppPreset(name: "腾讯游戏", domain: "game.qq.com", category: "游戏", hex: 0x1E7CFF),
        AppPreset(name: "网易游戏", domain: "game.163.com", category: "游戏", hex: 0xD7000F),
        AppPreset(name: "PlayStation", domain: "playstation.com", category: "游戏", hex: 0x0070D1),
        AppPreset(name: "Xbox", domain: "xbox.com", category: "游戏", hex: 0x107C10),
        AppPreset(name: "Nintendo", domain: "nintendo.com", category: "游戏", hex: 0xE60012),
        AppPreset(name: "TikTok", domain: "tiktok.com", category: "娱乐", hex: 0xFE2C55),
        AppPreset(name: "Facebook", domain: "facebook.com", category: "社交", hex: 0x1877F2),
        AppPreset(name: "WhatsApp", domain: "whatsapp.com", category: "社交", hex: 0x25D366),
        AppPreset(name: "Reddit", domain: "reddit.com", category: "社交", hex: 0xFF4500),
        AppPreset(name: "LinkedIn", domain: "linkedin.com", category: "社交", hex: 0x0A66C2),
        AppPreset(name: "Twitch", domain: "twitch.tv", category: "娱乐", hex: 0x9146FF),
        AppPreset(name: "Slack", domain: "slack.com", category: "工具", hex: 0x4A154B),
        AppPreset(name: "Zoom", domain: "zoom.us", category: "工具", hex: 0x0B5CFF),
        AppPreset(name: "Dropbox", domain: "dropbox.com", category: "工具", hex: 0x0061FF),
        AppPreset(name: "Canva", domain: "canva.com", category: "工具", hex: 0x00C4CC),
        AppPreset(name: "Coinbase", domain: "coinbase.com", category: "加密", hex: 0x0052FF),
        AppPreset(name: "Bybit", domain: "bybit.com", category: "加密", hex: 0xF7A600),
        AppPreset(name: "Bitget", domain: "bitget.com", category: "加密", hex: 0x00F0FF),
        AppPreset(name: "Uber", domain: "uber.com", category: "出行", hex: 0x2B2B2B),
        AppPreset(name: "Airbnb", domain: "airbnb.com", category: "出行", hex: 0xFF385C),
        AppPreset(name: "Booking", domain: "booking.com", category: "出行", hex: 0x003580),
        AppPreset(name: "Visa", domain: "visa.com", category: "支付金融", hex: 0x1A1F71),
    ]

    static func match(domain: String) -> AppPreset? {
        let d = domain.lowercased()
        guard !d.isEmpty else { return nil }
        return all.first { $0.domain == d || d.hasSuffix("." + $0.domain) }
    }

    static func match(name: String) -> AppPreset? {
        let n = name.lowercased()
        return all.first { $0.name.lowercased() == n }
    }
}

