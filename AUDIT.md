# Atlas 统一审计台账

基线：`41676d4e4697b58180106887d1355cdc79e8a53c`。审计日2026-12-07。源码行号均指基线；实现后的修复位置与证据追加到关闭记录，不篡改基线事实。

## 规则

P0=严重可即时数据丢失/安全，P1=高风险或核心验收阻断，P2=中等，P3=低。需求/测试缺口不是已证实运行故障；UX-015是待运行风险，不宣称已复现崩溃。状态：开放→实现待验证→已验证关闭；真机项保持待真机。关闭必须附当前提交和真实用例/日志/截图证据。

## 统一索引

|ID|严重度|性质|问题/影响|源码位置（Atlas/前缀省略）|计划|验收|状态|
|---|---|---|---|---|---|---|---|
|SEC-001|P1|确认|整库导出/自动备份配置绕过设备认证|Supports/Backup.swift:61–68,282–312|P2|SEC-01/02|开放|
|SEC-002|P2|确认|邮箱手机号复制为永久跨设备剪贴板|Features/Wallet/IdentitySheet.swift:46|P2/P3|SEC-03|开放|
|DATA-001|P1|确认|v1迁移丢失备注/时间/ID|Models/Samples.swift:140–160|P1|DATA-03|开放|
|DATA-002|P2|确认|本机导入前恢复副本没有读取/UI入口|Models/Store.swift:671; Supports/VaultStorage.swift:41,89|P1/P2|DATA-07|开放|
|DATA-003|P1|确认|可写入超过25MB但重启/备份拒绝|Models/Store.swift:105–106,210–217|P1|DATA-05|开放|
|DATA-004|P2|确认/未调用|ensurePlatform忽略保存失败返回未落库平台|Models/Store.swift:459–475|P1|DATA-02|开放|
|NOTIF-001|P2|确认|前台刷新重复安排过时事件且吞掉失败|Supports/Notifications.swift:20–46|P4|NOTIF-01…05|开放|
|BACKUP-001|P2|确认|配置接受加密层拒绝的过长UTF8密码|Supports/CloudBackup.swift:52–57; PortableBackup.swift:19–20|P2|BACKUP-03|开放|
|BACKUP-002|P2|确认策略缺口|频繁全量版本写入无合并频率/版本管理说明|Supports/CloudBackup.swift:89–150|P2|BACKUP-05|开放|
|UX-001|P1|确认需求缺口|平台先行/不能内联补邮箱手机号|Features/Detail/EntityEditor.swift:65–76;AccountSheets.swift:456–481|P1/P3|CAP-02/05|开放|
|UX-002|P2|确认|引导空按钮与无返回入口|Features/Onboarding/OnboardingView.swift:299–307,409,523,610,700,799|P3|CAP-01|开放|
|UX-003|P2|确认|联系方式编辑完成回调未接|Features/Wallet/IdentitySheet.swift:129–131|P3|UI-02|开放|
|UX-004|P2|确认|备注保存后详情无法完整阅读|Features/Detail/AccountSheets.swift:74–225;PlatformSheets.swift:67–181|P3|UI-03|开放|
|UX-005|P1|确认需求缺口|未知分类无安全暂存|Models/Entity.swift:5–9,55–63|P1/P3|CAP-04|开放|
|UX-006|P2|确认|搜索关系页缺统一新增|Features/Search/SearchView.swift:22–54;Graph/ThreadsView.swift:27–76|P3|UI-01|开放|
|UX-007|P2|确认需求缺口|无重复建议/安全选择|Features/Detail/AccountSheets.swift:487–509;IdentityEditSheet.swift:158–175|P1/P3|CAP-07|开放|
|UX-008|P2|确认|未保存草稿退出无提示|Features/Detail/AccountSheets.swift:450–452;EntityEditor.swift:228–237|P3|CAP-08/UI-03|开放|
|UX-009|P2|确认需求缺口|记录无就地搜索/排序/筛选|Features/Entities/EntitiesView.swift:6,140–275|P3|UI-04|开放|
|UX-010|P2|确认基础缺口/视觉待测|固定字体/无障碍语义/小触控/动画|Design/Tokens.swift:57–68;Features/Detail/SheetKit.swift:54–65|P3|UI-06/07|开放|
|UX-011|P1|确认|打码漏出图统计身份与关联用户名|Features/Graph/ThreadsView.swift:804;Detail/EntityEditor.swift:333–337|P3|SEC-05|开放|
|UX-012|P2|确认|无联系方式时邻居图空白|Features/Graph/NeighborBoard.swift:39–49|P3|UI-05|开放|
|UX-013|P2|确认|漏画账户资产/扣款卡反向关系|Features/Graph/NeighborBoard.swift:147–188,246–261|P1/P3|UI-05/DATA-06|开放|
|UX-014|P2|确认|平台库保存失败没有错误反馈|Features/Library/PlatformLibraryView.swift:132–139|P3|UI-09|开放|
|UX-015|P1|推测崩溃风险|节点编辑器捕获可失效数组索引|Features/Detail/EntityEditor.swift:465–499|P3|UI-08|开放|
|UX-016|P2|确认|卡包指示点无限横向增长|Features/Wallet/WalletView.swift:82–90|P3|UI-10|开放|
|UX-017|P1|确认|登录方式猜测与保存静默清密码|Models/AutoDetect.swift:134–141;Features/Detail/AccountSheets.swift:487–498|P1/P3|CAP-07/SEC-05|开放|
|BUILD-001|P1交付|确认|新分支不构建/不测试| .github/workflows/build.yml:5,66|P5|CI-01|开放|
|BUILD-002|P2|确认|成功执行不保存完整证据| .github/workflows/build.yml:61,77,126–135|P5|CI-03|开放|
|BUILD-003|P2|可重复性风险|工具链/设备选择漂移且无小屏验证| .github/workflows/build.yml:17–39,69–70|P5|CI-03/UI-06|开放|
|BUILD-004|P2|确认覆盖缺口|IPA无SHA清单/签名检查工具| .github/workflows/build.yml:88–102;project.yml:14–29|P5|CI-04/05|开放|
|TEST-001|P1验收|确认覆盖缺口|单一UI测试未覆盖主要操作闭环|Tests/UI/AtlasInteractionTests.swift:4–44|P5|CAP/UI全部|开放|
|TEST-002|P1验收|确认覆盖缺口|UI每次启动新目录新密钥无法验证重启|Features/RootView.swift:10–15|P1/P5|CAP-06/08|开放|
|TEST-003|P1验收|确认覆盖缺口|旧迁移测试实际编码当前v2|Tests/Unit/AtlasRegressionTests.swift:78–89;Models/Store.swift:79|P1/P5|DATA-03|开放|
|TEST-004|P1验收|确认覆盖缺口|存储/恢复/密钥组合失败缺事务断言|Tests/Unit/AtlasRegressionTests.swift:47–60,91–100,126–137|P1/P2/P5|DATA-01/07/08/BACKUP-02|开放|
|TEST-005|P2|确认覆盖缺口|费用/通知/大量数据/无障碍边界缺证据|Tests/Unit/AtlasRegressionTests.swift:102–112,139–148|P4/P5|DATA-09/NOTIF/UI-04…10|开放|
|MIG-001|P1需求|确认|历史Web/旧native导出使用短字符串ID/type/identityIds，当前UUID解码无法导入|Qihaiz/Atlas@914e776 app.js:970–984; native/Sources/Models.swift:130–194|P1|DATA-03|开放|
|PERF-001|P2|确认策略缺口|拼音缓存无界并保留已删除字段|Models/Store.swift:511–538|P1|UI-10|开放|
|SYS-001|P2|需求评估|无便捷系统添加入口；组件/共享容器需价值与签名评估|Atlas/AtlasApp.swift;project.yml|P4|SYS-01|开放|

## 详细证据、方案和覆盖

### 实施阶段补充（沿用固定验收）

|ID|严重度|性质|依据/源码|修复与影响|验收|状态|
|---|---|---|---|---|---|---|
|DATA-005|P2|独立复审确认|Store.load 对旧版加密文件把 canonical 标为已保存但未写磁盘；重启反复迁移|保留升级检查点后原子写入验证后的规范数据；失败阻止继续写入|无需后续编辑即重启，检查实际解密版本与字段|开放|
|DATA-006|P1|边界风险确认|Store.decodeArchive/Notifications.identifier 未限制解码日期，极端浮点日期可使 Int64 转换崩溃|读写统一日期边界，提醒规划再次安全拒绝；无效备份不改变账本|极端日期导入/保存失败，原数据不变|开放|
|DATA-007|P1|独立复审确认|Store 写入可接受重复 ProxyNode ID，但重启解码拒绝同一账本|所有写入与读入共用标识唯一性验证|重复节点写入失败且重启仍可读|开放|
|DATA-008|P1|独立复审确认|原生 Codable 忽略未知字段，重新编码后字段永久遗漏|原生schema递归白名单拒绝未知字段；旧版时间类型严格验证|未知字段/畸形删除时间拒绝，原字节保留|开放|
|NOTIF-002|P2|独立复审确认|实现中异步读取权限后取消检查不足，后续普通同步可吞掉授权请求|保留合并授权意图，等待后检查取消，可注入客户端测试|取消旧任务不弹权限、普通同步保留显式授权请求|开放|
|SYS-002|P2|推测呈现风险|QuickCaptureIntent 与已有sheet/欢迎页可能同时呈现|单个待处理打开意图，已有页面关闭后再展示；显式设备认证策略|现有草稿不丢、首次启动/锁屏/忙态真机验证|开放|
|UX-018|P1交互|源码确认入口遮挡风险|Root撤销浮层在嵌套sheet下被遮挡且5秒超时|共享详情页撤销入口，保留到下一次修改/手动关闭|嵌套删除可发现并执行撤销，重启数据一致|开放|
|BUILD-005|P1构建|Actions确认|77e04f7 run47687623530：ToastBanner引用未声明reduceMotion；Wallet sendable closure捕获环境属性警告|补全环境属性并捕获Bool值；不删除减少动态效果支持|新SHA完整Xcode编译及回归|开放|
|DATA-009|P2|集成复审确认|Store.Snapshot 不含 lastBackup；导入后撤销只恢复记录而留下导入备份的时间|撤销快照保留对应账本备份时间，失败仍整体回滚|导入撤销后时间与内容一致，重启重读一致|开放|
|BUILD-006|P1验收|工具反例复现|verify_screenshots.py 仅检查 manifest 全文包含名称和 PNG 签名；名称指向缺失文件、另有仅8字节PNG头时仍通过|依据真实 xcresult 导出结构，将每个必需名称绑定到存在且完整可解码的图像；保留反例回归|缺失/错配/截断/损坏图像必须失败，真实导出全部通过并人工审图|开放|
|UX-019|P2|独立复审源码确认|PlatformSheets.PlatformEditor.save 每次命中预置即覆盖 hex；平台无颜色编辑入口，与产品规范可后补颜色不符|编辑保留既有颜色，仅新建提供可修改建议；复用现有色板提供颜色选择|导入或自定义颜色的平台仅改备注仍保留颜色；改色后详情与重启一致|开放|
|TEST-006|P1验收|Actions与完整层级确认|run47687856713 的fill/search仅按旧长度退格，光标居中时残留后缀；实际保存“Old Server Service”，实际搜索“Large Text New RecordAsset 060”|测试输入采用系统整段选择，清空后与输入后均断言字段真实值；保持原精确名称/重启断言|同一固定用例在新SHA通过，不能将错误输入误报为业务保存失败|开放|
|TEST-007|P1验收|Actions层级确认/部分待定位|run47687856713 的discard同一确认sheet暴露父/子两个同标识Button，唯一元素查询失败；嵌套删除firstMatch命中不可交互底层节点|按实际顶层可操作元素定位，保留取消不保存、嵌套删除及撤销的实际结果断言|新SHA完整UI通过并检查对应截图，不绕过不可达错误|开放|

SEC-001/002复审细化：SecretRow的复制任务必须在离页/后台后失效；备注采用明确安全复制入口，避免原生选区复制绕过本机60秒剪贴板策略。用权限generation检查与统一SecureClipboard，仍须真机LA回调时序验收。

DATA-001/MIG-001复审细化：同域名多账户可能携带不同原平台名称/分类/颜色，迁移不能静默舍弃后出现的描述字段；保留在相应账户迁移备注中。测试增加重复域名不同元数据场景，不以账户数量正确代替字段正确。

- [数据与安全独立审计](docs/audit-baseline/persistence-audit.md)：SEC/DATA/NOTIF/BACKUP的调用路径、影响、已有控制与验收。
- [产品与界面独立审计](docs/audit-baseline/product-ui-audit.md)：UX-001…017、页面动作清单、三方案比较，含全部源码定位和每项测试。
- [构建与测试独立审计](docs/audit-baseline/build-audit.md)：BUILD/TEST的真实日志、覆盖缺口和固定门槛。

MIG-001修复：基于已核实历史schema单独识别导入，稳定映射历史ID，保留字段/关系，禁止误合并；真实合成fixture两次导入ID一致，错误字段先拒绝。
PERF-001修复：删除/恢复清缓存、设置容量上限；合成大量数据反复搜索不得无界增长，密码不索引。
复审补充：256字符拼音转换上限放在共享latinForm/initials内部，同时约束记录页调用；原文子串搜索仍可匹配完整文本。长备注转换回归不能只检查全局搜索调用点。
SYS-001决定：仅打开添加页的App Intent，保留App锁，不读取/输出凭据；桌面组件暂不增加独立target或商家共享组；签名环境验证保持独立。

## 必须通过真实环境验证的风险

|ID|项目|当前证据/缺口|验收|
|---|---|---|---|
|DEVICE-001|第三方证书/profile/Team/最终entitlements|材料未取得；不能以profile权限推断App实际能力。只读工具检查 App ID prefix 与 Team ID 的独立匹配，并将额外共享 Keychain 组标为需复核；合成策略测试不能代替最终签名检查|只读工具+真机安装调用|
|DEVICE-002|Keychain同Team/跨Team/重装/换机|本地密钥设备绑定；备用密码文件为迁移路径|四情景分别恢复|
|DEVICE-003|Face ID/密码回退/后台所有sheet遮罩|源码存在，未签名真机未执行|SEC-01/02|
|DEVICE-004|iCloud目录授权/上传/跨设备恢复|文件提供程序写入与远端上传严格区分|BACKUP-04/06|
|DEVICE-005|通知送达/快捷指令锁屏/LiveContainer差异|模拟器不能代替第三方签名设备|NOTIF-05/SYS-01|
|DEVICE-006|真实UI触感/VoiceOver/大字号/透明度|待Actions截图与真机主观复核|UI-06/07|

## 问题关闭记录

尚无问题被关闭。计划文档不作为修复证据。后续逐项追加修复提交、执行结果、复审与残余边界。
