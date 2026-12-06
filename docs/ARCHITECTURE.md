# Atlas 0.13 — Architecture and acceptance

> Scope: native atlas-ios test branch, baseline aa3a4c8. Production branch remains unchanged. This describes implemented code, not future ideas.

```mermaid
flowchart TB
    U["SwiftUI: 卡包 · 实体 · 关系 · 搜索"] --> E["新增/编辑 · 详情 · 设置 · 引导"]
    E --> S["Store @MainActor<br/>事务增删改查 · 撤销 · 关联校验"]
    U --> S
    S --> M["Identity · Platform · Account · Entity"]
    S --> Q["搜索 · 关系图 · 分币种费用 · 到期状态"]
    S --> V["VaultStorage<br/>AES-GCM · 原子文件写入"]
    K["系统 Keychain<br/>设备本地密钥"] --> V
    V --> D["Library/Application Support/Atlas<br/>atlas.vault · atlas-recovery.vault"]
    L["旧 atlas.json"] --> T["严格解码 · 迁移 · 保留损坏原件"] --> S
    S --> C["CloudBackup<br/>用户选定文件夹 · 串行写入"]
    S --> P["PortableBackup<br/>PBKDF2-HMAC-SHA256 + AES-GCM"]
    K --> C
    C --> P
    P --> F["文件 App / iCloud Drive<br/>独立加密备份文件"]
    F --> P --> T
    S --> N["UserNotifications<br/>本地到期提醒"]
    U --> B["AppLock · LocalAuthentication<br/>后台遮罩 · 打码 · 剪贴板"]
```

## Data model

- Identity <-> Account (many-to-many by UUID)
- Platform <- Account (one-to-many; every account must have a platform)
- Platform <- Entity (optional); Account <- Entity (optional, same platform)
- Card <- Subscription (optional; deleted cards unlink)
- All updates flow through Store; successful writes persist immediately; failed writes roll back.
- Active recurring costs grouped by original currency. No fabricated exchange rate. One-time charges excluded.

## Signing and cloud boundaries

- Bundle ID remains com.qihaiz.atlas.
- No shared App Group, merchant-owned CloudKit container, APNs keys, or external telemetry.
- File picker grants access to the user's selected folder. iCloud Drive itself handles upload and download; this is **encrypted versioned backup**, not multi-device bidirectional record sync.
- Keychain uses default application access group; actual access after third-party signing and migration must be checked on device.
- Backups are independent encrypted JSON envelopes. The password is required to restore on another device/team. Never publish unencrypted exports. Old plaintext backups should be protected by the owner.
- The signed app must not be treated as compatible with a certificate solely because the profile lists a capability.

## Verification

- Xcode Release device build + simulator XCTest configured in .github/workflows/build.yml.
- Unit tests: storage, corruption recovery, migration, rollback, input validation, relationships, portable encryption, cost grouping.
- UI tests: adding two identities, invalid empty save, searching both, switching tabs.
- Simulator coverage is not equivalent to a comprehensive physical-device UI audit.
- Device checklist: real certificate, Keychain, app lock, iCloud folder bookmark, import/export across installations, Face ID, Dynamic Type, keyboard safe area, graph interactions, notification permission, app switcher shielding.
- No real user data has been used for tests.
