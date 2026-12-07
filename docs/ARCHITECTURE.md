# Atlas 实际产品与技术架构

本文依据当前仓库中的实现绘制。源码版本以本文件所在 Git 提交为准，不在文档中预填尚未生成的提交号。构建、自动化测试、模拟器和真机的执行状态分别记录在 [PROGRESS.md](../PROGRESS.md) 与 [ACCEPTANCE.md](../ACCEPTANCE.md)；本文件不将源码路径视为运行验收结果。

当前工程使用 SwiftUI、Codable JSON 和本机加密文件，目标为 iPhone / iOS 26，Bundle ID 保持 `com.qihaiz.atlas`。Atlas 的深色界面、原有配色、渐变卡面与原生 Liquid Glass 视觉框架保留；字号、表单、导航和减少动态效果适配围绕该框架调整。工程配置见 [project.yml](../project.yml)、[AtlasApp.swift](../Atlas/AtlasApp.swift)、[Tokens.swift](../Atlas/Design/Tokens.swift) 与 [Skins.swift](../Atlas/Design/Skins.swift)。

## 1. 产品功能结构

首次启动可以直接进入空账本。用户不需要先建立平台、联系方式和完整账户档案：账户可以先填写平台名称，资产和随手记可以先填写名称，再逐步补充。

```mermaid
flowchart TD
    APP["Atlas"] --> HOME["卡包：邮箱、手机号、关联账户、到期事项"]
    APP --> RECORDS["记录：账户、资产、平台"]
    APP --> GRAPH["关系：邻居、配对、概览"]
    APP --> SEARCH["搜索：跨类型查找"]
    HOME --> ADD["统一添加入口"]
    RECORDS --> ADD
    GRAPH --> ADD
    SEARCH --> ADD
    ADD --> FORM["渐进式表单：本地建议、保存或保存并继续"]
    DETAIL["详情：补充、编辑、删除"]
    HOME --> DETAIL
    RECORDS --> DETAIL
    GRAPH --> DETAIL
    SEARCH --> DETAIL
    DETAIL --> UNDO["删除后撤销；列表随 Store 更新"]
    HOME --> SETTINGS["设置：隐私、应用锁、备份与恢复"]
    SETTINGS --> EXPORT["加密备份、自动备份、CSV 导出"]
    SETTINGS --> RESTORE["文件恢复与上次本机版本"]
```

### 功能与实际页面

| 用户任务 | 实际入口与行为 | 源码锚点 |
|---|---|---|
| 从零开始 | 可跳过欢迎；四个主要页面均可打开同一 `AddSheet` | [RootView.swift](../Atlas/Features/RootView.swift) 的 `TabView`；[OnboardingView.swift](../Atlas/Features/Onboarding/OnboardingView.swift)；[EntityEditor.swift](../Atlas/Features/Detail/EntityEditor.swift) 的 `AddSheet` |
| 随手记账户 | 输入平台名即可保存；平台建议来自本地已有记录和预置目录；用户名、联系方式、凭据均可后补 | [AccountSheets.swift](../Atlas/Features/Detail/AccountSheets.swift) 的 `AccountEditor`；[CaptureSupport.swift](../Atlas/Features/Shared/CaptureSupport.swift) 的 `PlatformNameInput` |
| 随手记资产 | 卡片、服务器、订阅、域名仅要求名称；暂时无法分类时使用随手记 | [EntityEditor.swift](../Atlas/Features/Detail/EntityEditor.swift) 的 `EntityEditor`；[Entity.swift](../Atlas/Models/Entity.swift) 的 `EntityKind.note` |
| 名称中的类型建议 | 随手记根据明确类型词、ASCII/Punycode域名、严格IPv4或HTTP(S)主机提出建议；点击才改草稿，可改回或忽略，普通保存才写盘 | [AssetKindSuggestion.swift](../Atlas/Models/AssetKindSuggestion.swift)；[EntityEditor.swift](../Atlas/Features/Detail/EntityEditor.swift) 的建议按钮 |
| 后续补充关联 | 在账户表单中加入邮箱/手机号；在资产表单中加入平台或账户；最终保存时一起提交 | [CaptureSupport.swift](../Atlas/Features/Shared/CaptureSupport.swift) 的 `InlineIdentityEditor`；[EntityEditor.swift](../Atlas/Features/Detail/EntityEditor.swift) 的 `InlineAssetRelationshipEditor` |
| 连续记录与取消 | 普通保存关闭；“保存并继续”生成新的记录草稿；取消有未保存修改时要求确认 | [CaptureSupport.swift](../Atlas/Features/Shared/CaptureSupport.swift) 的 `CaptureEditorActions`；各编辑器的保存方法 |
| 找到已有信息 | 记录页提供查找、名称/最近添加排序、状态及待补充筛选；搜索页支持跨类型检索和无结果时添加 | [EntitiesView.swift](../Atlas/Features/Entities/EntitiesView.swift)；[SearchView.swift](../Atlas/Features/Search/SearchView.swift)；[Store.swift](../Atlas/Models/Store.swift) 的 `search` |
| 查看关系 | 默认查看某条记录的直接关联；可以搜索并切换中心；没有邮箱/手机号时也可从其他记录开始 | [NeighborBoard.swift](../Atlas/Features/Graph/NeighborBoard.swift)；[ThreadsView.swift](../Atlas/Features/Graph/ThreadsView.swift)；[Relationships.swift](../Atlas/Models/Relationships.swift) |
| 查看较多联系方式 | 保留卡包；较多卡片使用当前项/总数提示，并提供可搜索的选择器 | [HomeView.swift](../Atlas/Features/HomeView.swift)；[WalletView.swift](../Atlas/Features/Wallet/WalletView.swift) |
| 低频管理 | 平台库和时间线位于记录页；备份、通知状态、隐私和应用锁位于设置 | [PlatformLibraryView.swift](../Atlas/Features/Library/PlatformLibraryView.swift)；[TimelineSheet.swift](../Atlas/Features/Entities/TimelineSheet.swift)；[Backup.swift](../Atlas/Supports/Backup.swift) 的 `SettingsSheet` |

**产品边界。** 随手记是现有资产模型的一种类型，不存在额外的任务系统或整理层。重复提示由本地规则产生，不自动合并不同账户。撤销是 `Store` 的单份内存快照；下一次正常修改会使其失效，跨重启恢复使用本机恢复文件或可移植备份。图中各入口的触控、字号与页面切换效果仍须依据真实界面测试和真机验收判断。

## 2. 系统技术架构

`RootView` 持有一个 `Store`，各页面通过环境对象查询数据。编辑器保留独立草稿，模型写入集中在 `Store`。内联新增的关联记录没有提前写盘，`saveAccount` / `saveAsset` 统一提交相关对象。

```mermaid
flowchart TD
    INTENT["QuickCaptureIntent 与 CaptureRouter"] --> UI["RootView、页面与编辑草稿"]
    AUTH["设备认证、应用锁、窗口隐私遮罩"] --> UI
    UI --> STORE["Store：查询、原子修改、撤销、费用统计"]
    STORE --> VALIDATE["schema 3 编码与 Native / Legacy 校验迁移"]
    VALIDATE --> VAULT["VaultStorage：AES-GCM、原子文件、恢复协议"]
    VAULT --> LOCAL["本机账本、预升级副本、恢复文件与日志"]
    VAULT --> KEYCHAIN["系统 Keychain：本机密钥"]
    STORE --> AUTO["CloudBackup：合并变更与备份状态"]
    AUTO --> PORTABLE["PortableBackup：密码派生与 AES-GCM"]
    PORTABLE --> FILES["用户选择的 Files 文件夹"]
    UI --> NOTIFY["NotificationScheduler：权限与事件去重"]
    NOTIFY --> OS["UNUserNotificationCenter"]
```

### 模块职责与边界

| 模块 | 代码中的职责 | 源码锚点 |
|---|---|---|
| 展示与草稿 | SwiftUI 页面、统一表单动作、详情、空状态、失败提示；设计令牌与卡面独立于持久化 | [Features](../Atlas/Features)、[SheetKit.swift](../Atlas/Features/Detail/SheetKit.swift)、[CaptureSupport.swift](../Atlas/Features/Shared/CaptureSupport.swift)、[Design](../Atlas/Design) |
| 本地建议 | 已接入的邮箱服务商、手机号号段、已有平台/目录候选及随手记类型建议；类型规则在256字节内保守判断，冲突或不支持格式不猜；没有外部识别请求 | [IdentityEditSheet.swift](../Atlas/Features/Detail/IdentityEditSheet.swift)、[CaptureSupport.swift](../Atlas/Features/Shared/CaptureSupport.swift)、[AutoDetect.swift](../Atlas/Models/AutoDetect.swift)、[PlatformCatalog.swift](../Atlas/Models/PlatformCatalog.swift)、[AssetKindSuggestion.swift](../Atlas/Models/AssetKindSuggestion.swift) |
| 账本状态 | 四组 `@Published private(set)` 记录、事务快照、索引查询、有限大小的搜索缓存；费用按原币种用 `Decimal` 分组 | [Store.swift](../Atlas/Models/Store.swift) 的 `mutate`、`saveAccount`、`saveAsset`、`monthlyCosts` |
| 关系投影 | 根据真实引用构造边和直接邻居，包含账户到资产、资产到扣款卡及反向查找；不是另一份持久化数据 | [Relationships.swift](../Atlas/Models/Relationships.swift) 的 `AtlasRelationships` |
| 格式与迁移 | 当前 schema 3；读取原生 v1/v2/v3 和已核实的历史 Web/旧原生格式；未知字段拒绝，结构、日期、大小受统一检查 | [ArchivePolicy.swift](../Atlas/Models/ArchivePolicy.swift)、[NativeArchiveValidator.swift](../Atlas/Models/NativeArchiveValidator.swift)、[LegacyArchiveImporter.swift](../Atlas/Models/LegacyArchiveImporter.swift)、[Samples.swift](../Atlas/Models/Samples.swift) 的 `migrate` |
| 私密操作 | LocalAuthentication 使用设备所有者认证；短期许可在异步结果发布前重新核对；后台使许可失效 | [Biometrics.swift](../Atlas/Supports/Biometrics.swift)、[SensitiveActionAuthorizer.swift](../Atlas/Supports/SensitiveActionAuthorizer.swift)、[AppLock.swift](../Atlas/Supports/AppLock.swift) |
| 私密复制 | 通过系统剪贴板 `localOnly` 与到期时间写入，不用延迟清空任务覆盖用户后续复制 | [SecureClipboard.swift](../Atlas/Supports/SecureClipboard.swift)；[AccountSheets.swift](../Atlas/Features/Detail/AccountSheets.swift) 的 `SecretRow` |
| 可移植备份 | 密码派生密钥及独立加密封装；文件读取经过大小限制和 `NSFileCoordinator` | [PortableBackup.swift](../Atlas/Supports/PortableBackup.swift)、[BackupFileReader.swift](../Atlas/Supports/BackupFileReader.swift)、[Backup.swift](../Atlas/Supports/Backup.swift) |
| 自动备份 | 用户选择目录，保存授权书签；本机 Keychain 保存自动备份密码；15 秒合并变更、通常至少间隔 5 分钟，可手动立即备份 | [CloudBackup.swift](../Atlas/Supports/CloudBackup.swift) 的 `BackupSchedulePolicy`、`schedule`、`flush` |
| 系统到期通知 | 按资产及到期事件标识去重；移除失效请求；系统接受请求后才记录安排历史；通知正文不含具体资产或凭据 | [Notifications.swift](../Atlas/Supports/Notifications.swift) 的 `ReminderPlanner` 与 `NotificationScheduler` |
| 快捷指令 | `QuickCaptureIntent` 要求本机设备认证并打开 App；`CaptureRouter` 等待合适的展示时机，只打开常规添加入口 | [CaptureIntent.swift](../Atlas/Supports/CaptureIntent.swift)、[AtlasApp.swift](../Atlas/AtlasApp.swift)、[RootView.swift](../Atlas/Features/RootView.swift) |

### 系统能力的实际范围

- **Keychain 与账本加密分工明确。** 本机随机 256 位密钥保存在 Keychain；`Account.secret` 等记录字段位于整份 AES-GCM 加密账本中。应用解密后的数据在当前进程中用于查询。应用锁、打码和窗口遮罩是访问及显示控制，不代表每个字段单独使用 Keychain 加密。
- **自动备份写入用户授权的文件夹。** 该位置可以是 Files 提供的 iCloud Drive 或其他文件服务。当前实现没有 CloudKit 数据库、证书商家的共享容器、App Group 数据仓库或自建服务端上传路径。项目配置没有将描述文件可能包含的云权限当作已验证能力。
- **自动备份采用不可变文件快照。** 没有持续下载、记录合并、删除传播或冲突裁决，不是实时双向同步。选择 iCloud Drive 后的上传、下载与跨设备可见性由系统文件服务管理。
- **系统接受不等于实际完成外部效果。** 备份状态证明协调文件写入成功，不证明云端已上传；通知状态证明系统接受安排，不证明通知已经递送。后台备份使用有限的系统后台时间，不能保证 App 被终止后继续运行。
- **快捷指令没有直接读写私密记录。** 它只打开受现有保护机制约束的添加页面，不返回凭据，也不自动创建条目。当前工程没有桌面组件扩展。
- **签名后的系统行为仍需核验。** 当前工程保持未签名构建配置。Keychain 可访问性、换 Team/证书后的隔离、文件提供商授权、快捷指令注册、Face ID/设备密码和真实通知递送需要与最终签名结果及真机行为分别核对。

## 3. 核心数据关系

下面是 Codable 值类型之间的逻辑 ER 图。实际持久化是一份 JSON 账本；多对多联系方式存为账户的 UUID 数组，没有隐含的数据库连接表。

```mermaid
erDiagram
    direction TB
    IDENTITY }o--o{ ACCOUNT : "identityIDs"
    PLATFORM ||--o{ ACCOUNT : "platformID 必填"
    PLATFORM o|--o{ ENTITY : "platformID 可空"
    ACCOUNT o|--o{ ENTITY : "accountID 可空"
    ENTITY o|--o{ ENTITY : "cardAssetID 指向卡片"
    ENTITY ||--o{ PROXY_NODE : "nodes 内嵌"

    IDENTITY {
        UUID id PK
        string kind "email 或 phone"
        string value
        string label
        AtlasSkin skin
        string note
        Date createdAt "可空"
    }
    PLATFORM {
        UUID id PK
        string name
        string domain
        string category
        uint32 hex
        string note
        Date createdAt
    }
    ACCOUNT {
        UUID id PK
        UUID platformID FK
        UUID_array identityIDs FK
        string username "可空字符串"
        LoginMethod loginMethod
        string secret "可空，位于加密账本"
        CredentialVault credVault "保存位置描述"
        string credItem
        string totpIn
        string recoveryIn
        EntityStatus status
        string note
        Date createdAt
    }
    ENTITY {
        UUID id PK
        EntityKind kind "card server subscription domain note"
        string name
        UUID platformID FK "可空"
        UUID accountID FK "可空"
        UUID cardAssetID FK "可空，不可自指"
        EntityStatus status
        string amount "未填为空字符串"
        string currency
        string cycle
        bool autoRenew
        Date expiry "可空"
        bool expiryEnabled
        string note
        Date createdAt
    }
    PROXY_NODE {
        UUID id PK
        string protocolName
        string port
        string note
    }
```

**源码锚点：** [Identity.swift](../Atlas/Models/Identity.swift) 的 `Identity` / 兼容用 `LinkedApp`；[Platform.swift](../Atlas/Models/Platform.swift) 的 `Platform` / `Account` / `LoginMethod` / `CredentialVault`；[Entity.swift](../Atlas/Models/Entity.swift) 的 `Entity` / `EntityKind` / `ProxyNode`；[Store.swift](../Atlas/Models/Store.swift) 的写入与修复规则；[Relationships.swift](../Atlas/Models/Relationships.swift) 的关系投影。

### 必须保留的数据规则

1. 每个账户需要一个有效平台。用户只填平台名称时，`saveAccount` 在同一事务中解析已有平台或创建缺失平台，用户无需预先录入平台。
2. 联系方式可后补；同平台的不同账户不会因为用户名为空、相同或相似而自动合并。内联新增联系方式只在账户保存成功时进入账本。
3. 资产的平台和账户均可不填。关联账户时，其所属平台必须与资产的平台一致。扣款卡目标必须是现存 `card`，不能指向自身；订阅编辑器提供该关联入口。
4. `note` 与其他资产共享 UUID、创建时间和备注。修改分类保留原记录标识；随手记不进入费用统计或到期事件。未填金额、订阅的未知周期与一次性费用、非在用资产也不计入月均持续费用；卡片和服务器按月费计算，域名年费折算为月均值。
5. 删除联系方式或账户时清理引用，保留其他实际记录；删除卡片时移除对它的扣款卡引用。有关联账户或资产的平台不能直接删除。对应删除使用内存撤销快照。
6. 解码拒绝重复记录/节点 ID、超限数据、越界日期和未知原生字段。可修复的悬空旧引用按源码规则修复并显示迁移说明，实际记录予以保留。
7. 原生 v1 `LinkedApp` 保留账户 ID、备注、日期及不同来源的元数据；历史短字符串 ID 经过固定命名空间稳定映射。迁移不按账户名称或用户名合并记录。

## 4. 本地存储与保存流程

### 4.1 启动、升级与日常修改

```mermaid
flowchart TD
    START["启动或重试读取"] --> READ["VaultStorage 读取 atlas.vault；缺失时检查旧 atlas.json"]
    READ --> EMPTY{"有账本文件？"}
    EMPTY -->|无| FRESH["空账本与可跳过欢迎"]
    EMPTY -->|有| DECODE["密钥解密或读取旧 JSON"]
    DECODE --> CHECK["格式识别、未知字段校验、迁移、结构与大小检查"]
    CHECK --> OLD{"源版本低于 schema 3？"}
    OLD -->|是| KEEP["先保留不可覆盖的加密升级副本"]
    KEEP --> DIFFERENT{"旧明文或规范化内容有变化？"}
    OLD -->|否| DIFFERENT
    DIFFERENT -->|是| WRITE["原子写入 schema 3 加密账本"]
    DIFFERENT -->|否| CLEAN["清理遗留明文（如有）"]
    WRITE --> CLEAN
    CLEAN --> APPLY["发布 Store 状态与迁移说明"]
    EDIT["用户保存草稿"] --> SNAP["Store 保留原状态；一次应用整组修改"]
    SNAP --> VALIDATE["写前校验、编码及 25 MiB 上限"]
    VALIDATE --> COMMIT["VaultStorage 加密与原子写入"]
    COMMIT --> OK["确认保存；刷新页面；安排可选自动备份"]
    COMMIT -->|失败| ROLLBACK["恢复原状态并显示错误"]
    VALIDATE -->|失败| ROLLBACK
    DECODE -->|失败| BLOCK["保留原文件；阻止普通写入；提供重试与恢复"]
    CHECK -->|失败| BLOCK
    KEEP -->|失败| BLOCK
    WRITE -->|失败| BLOCK
    CLEAN -->|失败| BLOCK
```

**源码锚点：** [Store.swift](../Atlas/Models/Store.swift) 的 `load`、`decodeArchive`、`encoded`、`validateStructure`、`mutate`、`saveNow`、`saveAccount`、`saveAsset`；[VaultStorage.swift](../Atlas/Supports/VaultStorage.swift) 的 `read`、`key`、`preserveUpgradeOriginal`、`write`；[NativeArchiveValidator.swift](../Atlas/Models/NativeArchiveValidator.swift)；[LegacyArchiveImporter.swift](../Atlas/Models/LegacyArchiveImporter.swift)；[ArchivePolicy.swift](../Atlas/Models/ArchivePolicy.swift)。

`mutate` 在主线程保存旧状态，应用整组修改后立即尝试持久化；失败则恢复旧状态并保留错误信息。业务成功反馈依赖写入结果。加密旧格式规范化后实际写回磁盘，不能仅更新内存中的“已保存”缓存。旧明文迁移先完成新加密文件写入，再移除旧文件；升级原件保留或遗留明文清理失败时，`load` 同样阻止普通写入，不发布成功加载状态。

### 本机文件与密钥

默认文件目录由 `VaultStorage` 定位为应用私有 `Application Support/Atlas`。

| 实际名称或位置 | 用途与生命周期 |
|---|---|
| `atlas.vault` | 当前完整账本；AES-GCM 加密；原子替换；文件保护为首次解锁后可用 |
| `atlas.json` | 旧版本明文迁移输入；验证与加密写入成功后清理 |
| `atlas-pre-v3.vault` | 升级前原格式的加密检查点；既有检查点不被后续升级覆盖 |
| `atlas-recovery.vault` | 上次正常导入前的本机账本恢复版本 |
| `atlas-restore-<UUID>.vault` | 恢复事务的加密候选快照；日志确认提交后发布为恢复版本 |
| `atlas-recovery-journal.json` | 候选文件名和已提交密文的 SHA-256 摘要；用于进程中断后的恢复版本选择 |
| `preserved-<UUID>-<原文件名>` | 账本不可读时恢复前保留的原件；使用完整文件保护 |
| Keychain：`com.qihaiz.atlas.vault.v1` / `device-key` | 本机账本密钥，`WhenUnlockedThisDeviceOnly`；现有账本缺少原密钥时，普通保存不会生成新密钥覆盖旧账本 |
| Keychain：`com.qihaiz.atlas.backup.v1` / `portable-backup-password` | 用户主动开启自动备份后的密码，`AfterFirstUnlockThisDeviceOnly`；与本机账本密钥分开 |

**边界。** 本机恢复文件和升级检查点需要原本机密钥，不能代替换设备用的密码加密备份。“恢复上次本机版本”使用恢复文件或日志指向的候选版本；升级检查点是单独保留的回滚材料，不是该按钮的另一份自动历史列表。普通撤销快照不持久化。原文件保留、磁盘失败和异常退出后的实际行为需要故障注入测试及真实设备验证。

## 5. 可移植备份、云端文件与恢复流程

可移植备份通过 `PBKDF2-HMAC-SHA256`、随机 16 字节盐和 600,000 轮迭代派生 256 位密钥，再使用 AES-GCM 封装。创建密码至少 10 个字符，UTF-8 最多 1,024 字节。账本明文上限为 25 MiB；带 Base64 等封装开销的文件读取上限为 36 MiB。这些数值均来自当前实现常量。

```mermaid
flowchart TD
    MANUAL["用户导出完整备份"] --> AUTH["设备认证与备份密码"]
    AUTH --> SNAP["取得完整账本快照"]
    CHANGED["本机保存成功且已开启自动备份"] --> QUEUE["CloudBackup 合并变更、指纹去重、状态反馈"]
    QUEUE --> SNAP
    SNAP --> SEAL["PortableBackup 密码派生与 AES-GCM 加密"]
    SEAL --> DEST["系统导出器或用户授权的 Files 文件夹"]
    DEST --> RESULT["记录写入结果；文件服务负责后续上传"]
    DEST -->|用户主动选文件恢复| READER["BackupFileReader 限量协调读取"]
    READER --> OPEN["加密文件验证密码；旧 JSON 进入兼容校验"]
    OPEN --> PREVIEW["完整校验并展示数量与迁移说明"]
    PREVIEW --> CONFIRM["用户确认替换并完成设备认证"]
    CONFIRM --> STATE{"当前本机账本可读？"}
    STATE -->|可读| JOURNAL["旧账本加密候选与恢复日志先落盘"]
    STATE -->|不可读| PRESERVE["保留当前损坏或未知原件"]
    JOURNAL --> REPLACE["原子提交新的 atlas.vault"]
    PRESERVE --> REPLACE
    REPLACE --> APPLY["更新 Store；正常恢复提供撤销与本机恢复"]
    READER -->|失败| RETAIN["报告失败，当前账本不变"]
    OPEN -->|密码或格式错误| RETAIN
    PREVIEW -->|校验失败| RETAIN
    JOURNAL -->|候选或日志写入失败| RETAIN
    PRESERVE -->|原件保留失败| RETAIN
    REPLACE -->|未提交成功| RETAIN
```

**源码锚点：** [Backup.swift](../Atlas/Supports/Backup.swift) 的 `SettingsSheet`、`handlePassword`、`readBackup`、`validateImport` 与导出/恢复确认回调；[PortableBackup.swift](../Atlas/Supports/PortableBackup.swift) 的 `Envelope`、`seal`、`open`；[BackupFileReader.swift](../Atlas/Supports/BackupFileReader.swift)；[CloudBackup.swift](../Atlas/Supports/CloudBackup.swift) 的 `configure`、`schedule`、`flush`、`write`；[Store.swift](../Atlas/Models/Store.swift) 的 `importData`、`restorePreviousVersion`；[VaultStorage.swift](../Atlas/Supports/VaultStorage.swift) 的 `replaceWithRecovery`、`selectedRecoveryURL`、`finishRecoveryJournal`、`restorePreservingOriginal`。

### 恢复提交点与异常退出

正常导入先把旧账本写为独立的加密候选文件，再写入包含“新账本密文摘要”的恢复日志，最后原子提交新账本。读取恢复版本时，只有当前账本密文与日志摘要匹配，日志指向的候选才被视为本次提交对应的旧版本。恢复版本的发布清理即使尚未完成，日志仍能支持下一次启动选择正确候选；后续写入先处理未完成日志。

如果新账本尚未提交成功，旧账本及原有恢复版本保留。不可读账本的恢复采用另一条路径：先复制保护原件，再写入已经验证的新内容；此时不把不可读内容当作可用的内存撤销状态。导入成功会取消待处理的自动备份，并且不会立即用恢复内容覆盖云端文件。

### 文件备份的用户边界

| 场景 | 当前实现 |
|---|---|
| 手动导出 | 完成加密后交给系统文件导出器；只有成功回调才标记本次导出成功 |
| 自动备份 | 首次配置需要用户选目录和设置密码；文件名含时间与随机后缀，每次形成独立快照 |
| 多设备各自使用 | 可以分别向同一授权目录写入独立快照；没有跨设备实时合并或删除传播 |
| 换证书、换 Team、换设备或重装 | 可移植文件及其密码是恢复路径；新安装用自己的本机密钥重新加密导入内容；原 Keychain 项能否继续读取不能假定 |
| 选择 iCloud Drive | 写入交给系统文件提供商；远端上传和另一台设备下载可用性仍需真实 iCloud/签名环境验证 |
| 关闭自动备份 | 删除本机自动备份配置和保存的密码、取消待处理任务；不删除已生成文件 |
| CSV 导出 | 提供另一个经认证的明文导出入口，不导出密码字段，但可含账号、联系方式和备注；它不是完整恢复格式 |
| 错误密码、损坏或不支持的格式 | 在替换前拒绝并反馈；对应“原账本不变”的结果必须以实际回归证据确认 |

## 6. 与验证交付的对应关系

本架构没有新增服务端、外部大模型、共享云容器或双向同步协议。当前可执行验证入口包括数据、关系、安全恢复、通知、本地类型建议及七组真实 UI 交互测试，具体方法与全部 51 项原固定验收及 SUP-01 的对应关系见 [TEST_MATRIX.md](TEST_MATRIX.md)；实际执行由 [GitHub Actions 构建流程](../.github/workflows/build.yml) 统一检查。测试源码的存在不代表已通过；最新提交的结果和保留证据由进度文档记录。未接入表单的 `AutoField` 定义不算已经交付的自动识别功能。

证书、描述文件、实际 entitlement、真机 Keychain/设备认证、Files 提供商、通知递送与后台限制的最终验证，不由这些结构图替代。未签名 IPA 的可下载入口和它对应的源码提交应与构建产物一同交付。
