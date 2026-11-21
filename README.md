# Atlas（原生 SwiftUI）

个人数字资产台账。从 Web 版 `atlas-web-code` 重写为原生 iOS App：

- **原生 Liquid Glass**：系统 `TabView` / `.glassEffect()`，不用 CSS 仿制
- **面向 iOS 27**：iOS 26 SDK 起步（玻璃 API 基线），随 Xcode 更新跟进 27 的细节
- **视觉延续**：卡面渐变、扫光、Coverflow 位姿、负字距排版全部来自 `style-extractor` 提取物
- **单机自用**：无账号体系、无云同步；密码等凭据只记「在哪」，不存本体

## 结构

```
Atlas/
  AtlasApp.swift
  Design/       Tokens（颜色/圆角/间距/字体/玻璃）、Skins（10 套卡面）、Motion（缓动标尺）
  Models/       Identity、LinkedApp
  Features/
    RootView.swift          原生 TabView
    HomeView.swift          卡包首页 + 分段控件 + 最近添加
    Wallet/                 身份卡、Coverflow 卡包、详情 Sheet
    Entities/               实体列表（原生 List）
    Graph/                  关系图连线（Path.trim 逐条描边）
Info.plist
project.yml                 XcodeGen 工程定义（CI 里生成 .xcodeproj）
.github/workflows/build.yml 构建无签名 IPA
```

## 构建

本地（需 macOS + Xcode 26+）：

```bash
brew install xcodegen
xcodegen generate
open Atlas.xcodeproj
```

云端：推送到 `main` 即触发 GitHub Actions，产出 `Atlas-unsigned-ipa` 工件。
下载后用 Seal / Sideloadly 以你的 Apple ID 签名，再装进 LiveContainer。

## 打包约束（不可改）

- **Bundle ID 固定为 `com.qihaiz.atlas`**：改名会导致续签变成「卸载重装」，本地数据清空。
- 数据目录放在 `Library/`，不放 `Documents/`（将来导出功能会暴露 Documents 到文件 App）。
- 每次启动显示「上次备份 N 天前」，超过 14 天变红。
