$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$proj = Split-Path -Parent $PSScriptRoot
$assetRoot = Join-Path $proj 'Atlas\Assets.xcassets'
$cache = Join-Path $env:TEMP 'atlas-icons'
New-Item -ItemType Directory -Force -Path $cache | Out-Null

$lines = Get-Content (Join-Path $PSScriptRoot 'catalog.txt') -Encoding UTF8 |
    Where-Object { $_.Trim().Length -gt 0 }

$entries = @()
$seen = @{}
foreach ($line in $lines) {
    $parts = $line.Trim() -split '\|'
    if ($parts.Count -lt 3) { continue }
    $domain = $parts[1].Trim()
    if ($seen.ContainsKey($domain)) { continue }
    $seen[$domain] = $true
    $entries += [pscustomobject]@{ Name = $parts[0].Trim(); Domain = $domain; Category = $parts[2].Trim() }
}
Write-Output "catalog entries: $($entries.Count)"

function Get-Icon($domain, $path) {
    foreach ($size in 256, 128) {
        $url = "https://www.google.com/s2/favicons?domain=$domain&sz=$size"
        try {
            Invoke-WebRequest -Uri $url -OutFile $path -TimeoutSec 15 -ErrorAction Stop
            if ((Get-Item $path).Length -gt 300) { return $true }
        } catch { }
    }
    return $false
}

$ok = 0; $skip = 0; $fail = @()
foreach ($e in $entries) {
    $imageset = Join-Path $assetRoot "$($e.Domain).imageset"
    if (Test-Path $imageset) { $skip++; continue }

    $tmp = Join-Path $cache "$($e.Domain).png"
    if (-not (Test-Path $tmp) -or (Get-Item $tmp).Length -lt 300) {
        if (-not (Get-Icon $e.Domain $tmp)) { $fail += $e.Domain; continue }
    }

    New-Item -ItemType Directory -Force -Path $imageset | Out-Null
    Copy-Item $tmp (Join-Path $imageset "$($e.Domain).png") -Force
    $json = '{ "images" : [ { "filename" : "' + $e.Domain + '.png", "idiom" : "universal", "scale" : "1x" }, { "idiom" : "universal", "scale" : "2x" }, { "idiom" : "universal", "scale" : "3x" } ], "info" : { "author" : "xcode", "version" : 1 } }'
    Set-Content (Join-Path $imageset 'Contents.json') $json -Encoding UTF8
    $ok++
}

Write-Output "downloaded: $ok   existing: $skip   failed: $($fail.Count)"
if ($fail.Count -gt 0) { Write-Output ("failed: " + ($fail -join ', ')) }

$defaults = @{
    '社交'='12B7F5'; '购物'='FF5000'; '支付金融'='1677FF'; '开发'='6E40C9'; '云服务'='FF9900';
    'AI'='10A37F'; '娱乐'='FF2D55'; '游戏'='1B2838'; '出行'='0091FF'; '工具'='8E8E93';
    '加密'='F0B90B'; '邮箱'='0A84FF'; '域名'='30D158'
}
$brand = @{
    '微信'='07C160'; 'QQ'='12B7F5'; '微博'='E6162D'; '小红书'='FF2442'; '知乎'='0066FF'; '抖音'='FE2C55';
    '哔哩哔哩'='FB7299'; '淘宝'='FF5000'; '京东'='E1251B'; '拼多多'='E02E24'; '支付宝'='1677FF';
    'GitHub'='24292F'; 'GitLab'='FC6D26'; 'Cloudflare'='F38020'; 'Vercel'='1A1A1A'; 'npm'='CB3837';
    'OpenAI'='10A37F'; 'Anthropic'='D97757'; 'Claude'='D97757'; 'Gemini'='4796E3'; 'Perplexity'='20808D';
    'Netflix'='E50914'; 'Spotify'='1DB954'; 'YouTube'='FF0000'; 'Steam'='1B2838'; 'Discord'='5865F2';
    'Telegram'='26A5E4'; 'X'='1A1A1A'; 'Instagram'='E1306C'; 'Facebook'='1877F2'; 'TikTok'='FE2C55';
    'Binance'='F0B90B'; 'OKX'='1A1A1A'; 'Bybit'='F7A600'; 'Coinbase'='0052FF'; 'MetaMask'='F6851B';
    'PayPal'='003087'; 'Stripe'='635BFF'; 'Wise'='9FE870'; 'Revolut'='0075EB'; 'Visa'='1A1F71';
    'Mastercard'='EB001B'; 'Amazon'='FF9900'; 'AWS'='FF9900'; 'Apple'='8E8E93'; 'Microsoft'='00A4EF';
    'Google'='4285F4'; 'Adobe'='FF0000'; 'Figma'='A259FF'; 'Notion'='1A1A1A'; '1Password'='0572EC';
    'Bitwarden'='175DDC'; 'Dropbox'='0061FF'; 'iCloud'='3693F3'; '百度'='2932E1';
    '阿里云'='FF6A00'; '腾讯云'='006EFF'; '华为云'='CF0A2C'; 'OneKey'='2B2B2B'; 'Ledger'='1A1A1A';
    'Gmail'='EA4335'; 'Outlook'='0078D4'; 'ProtonMail'='6D4AFF'; 'Namecheap'='DE3723'; 'GoDaddy'='1BDBDB'
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('// AUTO-GENERATED platform catalog: 名称 / 域名 / 分类 / 主色')
[void]$sb.AppendLine('import Foundation')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('struct PlatformPreset: Identifiable, Hashable {')
[void]$sb.AppendLine('    var id: String { domain }')
[void]$sb.AppendLine('    let name: String')
[void]$sb.AppendLine('    let domain: String')
[void]$sb.AppendLine('    let category: String')
[void]$sb.AppendLine('    let hex: UInt32')
[void]$sb.AppendLine('}')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('extension PlatformPreset {')
[void]$sb.AppendLine('    static let all: [PlatformPreset] = [')
foreach ($e in $entries) {
    if ($brand.ContainsKey($e.Name)) { $hex = $brand[$e.Name] }
    elseif ($defaults.ContainsKey($e.Category)) { $hex = $defaults[$e.Category] }
    else { $hex = '8E8E93' }
    $n = $e.Name -replace '"', '\"'
    [void]$sb.AppendLine("        PlatformPreset(name: `"$n`", domain: `"$($e.Domain)`", category: `"$($e.Category)`", hex: 0x$hex),")
}
[void]$sb.AppendLine('    ]')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('    static let categories: [String] = ["社交", "购物", "支付金融", "开发", "云服务", "AI", "娱乐", "游戏", "出行", "工具", "加密", "邮箱", "域名", "其他"]')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('    static func match(domain: String) -> PlatformPreset? {')
[void]$sb.AppendLine('        let d = domain.lowercased()')
[void]$sb.AppendLine('        guard !d.isEmpty else { return nil }')
[void]$sb.AppendLine('        return all.first { $0.domain == d || d.hasSuffix("." + $0.domain) }')
[void]$sb.AppendLine('    }')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('    static func match(name: String) -> PlatformPreset? {')
[void]$sb.AppendLine('        let n = name.lowercased()')
[void]$sb.AppendLine('        return all.first { $0.name.lowercased() == n }')
[void]$sb.AppendLine('    }')
[void]$sb.AppendLine('}')
Set-Content (Join-Path $proj 'Atlas\Models\PlatformCatalog.swift') $sb.ToString() -Encoding UTF8
Write-Output "wrote PlatformCatalog.swift ($($entries.Count) entries)"
Write-Output "asset dirs: $((Get-ChildItem $assetRoot -Directory).Count)"
