# Atlas 统一审计台账

基线：`41676d4e4697b58180106887d1355cdc79e8a53c`。审计日2026-12-07。源码行号均指基线；实现后的修复位置与证据追加到关闭记录，不篡改基线事实。

## 规则

P0=严重可即时数据丢失/安全，P1=高风险或核心验收阻断，P2=中等，P3=低。需求/测试缺口不是已证实运行故障；UX-015是待运行风险，不宣称已复现崩溃。状态：开放→实现待验证→已验证关闭；未补全的测试范围保留“部分覆盖待验证”，真机项保持待真机。实现状态表示代码或测试已落库，不表示最新提交已经通过。关闭必须附当前提交和真实用例/日志/截图证据。

## 统一索引

|ID|严重度|性质|问题/影响|源码位置（Atlas/前缀省略）|计划|验收|状态|
|---|---|---|---|---|---|---|---|
|SEC-001|P1|确认|整库导出/自动备份配置绕过设备认证|Supports/Backup.swift:61–68,282–312|P2|SEC-01/02|实现待验证|
|SEC-002|P2|确认|邮箱手机号复制为永久跨设备剪贴板|Features/Wallet/IdentitySheet.swift:46|P2/P3|SEC-03|实现待验证|
|DATA-001|P1|确认|v1迁移丢失备注/时间/ID|Models/Samples.swift:140–160|P1|DATA-03|实现待验证|
|DATA-002|P2|确认|本机导入前恢复副本没有读取/UI入口|Models/Store.swift:671; Supports/VaultStorage.swift:41,89|P1/P2|DATA-07|实现待验证|
|DATA-003|P1|确认|可写入超过25MB但重启/备份拒绝|Models/Store.swift:105–106,210–217|P1|DATA-05|实现待验证|
|DATA-004|P2|确认/未调用|ensurePlatform忽略保存失败返回未落库平台|Models/Store.swift:459–475|P1|DATA-02|实现待验证|
|NOTIF-001|P2|确认|前台刷新重复安排过时事件且吞掉失败|Supports/Notifications.swift:20–46|P4|NOTIF-01…05|实现待验证|
|BACKUP-001|P2|确认|配置接受加密层拒绝的过长UTF8密码|Supports/CloudBackup.swift:52–57; PortableBackup.swift:19–20|P2|BACKUP-03|实现待验证|
|BACKUP-002|P2|确认策略缺口|频繁全量版本写入无合并频率/版本管理说明|Supports/CloudBackup.swift:89–150|P2|BACKUP-05|实现待验证|
|UX-001|P1|确认需求缺口|平台先行/不能内联补邮箱手机号|Features/Detail/EntityEditor.swift:65–76;AccountSheets.swift:456–481|P1/P3|CAP-02/05|实现待验证|
|UX-002|P2|确认|引导空按钮与无返回入口|Features/Onboarding/OnboardingView.swift:299–307,409,523,610,700,799|P3|CAP-01|实现待验证|
|UX-003|P2|确认|联系方式编辑完成回调未接|Features/Wallet/IdentitySheet.swift:129–131|P3|UI-02|实现待验证|
|UX-004|P2|确认|备注保存后详情无法完整阅读|Features/Detail/AccountSheets.swift:74–225;PlatformSheets.swift:67–181|P3|UI-03|实现待验证|
|UX-005|P1|确认需求缺口|未知分类无安全暂存|Models/Entity.swift:5–9,55–63|P1/P3|CAP-04|实现待验证|
|UX-006|P2|确认|搜索关系页缺统一新增|Features/Search/SearchView.swift:22–54;Graph/ThreadsView.swift:27–76|P3|UI-01|实现待验证|
|UX-007|P2|确认需求缺口|无重复建议/安全选择|Features/Detail/AccountSheets.swift:487–509;IdentityEditSheet.swift:158–175|P1/P3|CAP-07|实现待验证|
|UX-008|P2|确认|未保存草稿退出无提示|Features/Detail/AccountSheets.swift:450–452;EntityEditor.swift:228–237|P3|CAP-08/UI-03|实现待验证|
|UX-009|P2|确认需求缺口|记录无就地搜索/排序/筛选|Features/Entities/EntitiesView.swift:6,140–275|P3|UI-04|实现待验证|
|UX-010|P2|确认基础缺口/视觉待测|固定字体/无障碍语义/小触控/动画|Design/Tokens.swift:57–68;Features/Detail/SheetKit.swift:54–65|P3|UI-06/07|实现待验证|
|UX-011|P1|确认|打码漏出图统计身份与关联用户名|Features/Graph/ThreadsView.swift:804;Detail/EntityEditor.swift:333–337|P3|SEC-05|实现待验证|
|UX-012|P2|确认|无联系方式时邻居图空白|Features/Graph/NeighborBoard.swift:39–49|P3|UI-05|实现待验证|
|UX-013|P2|确认|漏画账户资产/扣款卡反向关系|Features/Graph/NeighborBoard.swift:147–188,246–261|P1/P3|UI-05/DATA-06|实现待验证|
|UX-014|P2|确认|平台库保存失败没有错误反馈|Features/Library/PlatformLibraryView.swift:132–139|P3|UI-09|实现待验证|
|UX-015|P1|推测崩溃风险|节点编辑器捕获可失效数组索引|Features/Detail/EntityEditor.swift:465–499|P3|UI-08|实现待验证|
|UX-016|P2|确认|卡包指示点无限横向增长|Features/Wallet/WalletView.swift:82–90|P3|UI-10|实现待验证|
|UX-017|P1|确认|登录方式猜测与保存静默清密码|Models/AutoDetect.swift:134–141;Features/Detail/AccountSheets.swift:487–498|P1/P3|CAP-07/SEC-05|实现待验证|
|BUILD-001|P1交付|确认|新分支不构建/不测试| .github/workflows/build.yml:5,66|P5|CI-01|实现待验证|
|BUILD-002|P2|确认|成功执行不保存完整证据| .github/workflows/build.yml:61,77,126–135|P5|CI-03|实现待验证|
|BUILD-003|P2|可重复性风险|工具链/设备选择漂移且无小屏验证| .github/workflows/build.yml:17–39,69–70|P5|CI-03/UI-06|实现待验证|
|BUILD-004|P2|确认覆盖缺口|IPA无SHA清单/签名检查工具| .github/workflows/build.yml:88–102;project.yml:14–29|P5|CI-04/05|实现待验证|
|TEST-001|P1验收|确认覆盖缺口|单一UI测试未覆盖主要操作闭环|Tests/UI/AtlasInteractionTests.swift:4–44|P5|CAP/UI全部|实现待验证|
|TEST-002|P1验收|确认覆盖缺口|UI每次启动新目录新密钥无法验证重启|Features/RootView.swift:10–15|P1/P5|CAP-06/08|实现待验证|
|TEST-003|P1验收|确认覆盖缺口|旧迁移测试实际编码当前v2|Tests/Unit/AtlasRegressionTests.swift:78–89;Models/Store.swift:79|P1/P5|DATA-03|实现待验证|
|TEST-004|P1验收|确认覆盖缺口|存储/恢复/密钥组合失败缺事务断言|Tests/Unit/AtlasRegressionTests.swift:47–60,91–100,126–137|P1/P2/P5|DATA-01/07/08/BACKUP-02|实现待验证|
|TEST-005|P2|确认覆盖缺口|费用/通知/大量数据/无障碍边界缺证据|Tests/Unit/AtlasRegressionTests.swift:102–112,139–148|P4/P5|DATA-09/NOTIF/UI-04…10|部分覆盖待验证|
|MIG-001|P1需求|确认|历史Web/旧native导出使用短字符串ID/type/identityIds，当前UUID解码无法导入|Qihaiz/Atlas@914e776 app.js:970–984; native/Sources/Models.swift:130–194|P1|DATA-03|实现待验证|
|PERF-001|P2|确认策略缺口|拼音缓存无界并保留已删除字段|Models/Store.swift:511–538|P1|UI-10|实现待验证|
|SYS-001|P2|需求评估|无便捷系统添加入口；组件/共享容器需价值与签名评估|Atlas/AtlasApp.swift;project.yml|P4|SYS-01|实现待验证|

## 详细证据、方案和覆盖

### 实施阶段补充（沿用固定验收）

|ID|严重度|性质|依据/源码|修复与影响|验收|状态|
|---|---|---|---|---|---|---|
|DATA-005|P2|独立复审确认|Store.load 对旧版加密文件把 canonical 标为已保存但未写磁盘；重启反复迁移|保留升级检查点后原子写入验证后的规范数据；失败阻止继续写入|无需后续编辑即重启，检查实际解密版本与字段|实现待验证|
|DATA-006|P1|边界风险确认|Store.decodeArchive/Notifications.identifier 未限制解码日期，极端浮点日期可使 Int64 转换崩溃|读写统一日期边界，提醒规划再次安全拒绝；无效备份不改变账本|极端日期导入/保存失败，原数据不变|实现待验证|
|DATA-007|P1|独立复审确认|Store 写入可接受重复 ProxyNode ID，但重启解码拒绝同一账本|所有写入与读入共用标识唯一性验证|重复节点写入失败且重启仍可读|实现待验证|
|DATA-008|P1|独立复审确认|原生 Codable 忽略未知字段，重新编码后字段永久遗漏|原生schema递归白名单拒绝未知字段；旧版时间类型严格验证|未知字段/畸形删除时间拒绝，原字节保留|实现待验证|
|NOTIF-002|P2|独立复审确认|实现中异步读取权限后取消检查不足，后续普通同步可吞掉授权请求|保留合并授权意图，等待后检查取消，可注入客户端测试|取消旧任务不弹权限、普通同步保留显式授权请求|实现待验证|
|SYS-002|P2|推测呈现风险|QuickCaptureIntent 与已有sheet/欢迎页可能同时呈现|单个待处理打开意图，已有页面关闭后再展示；显式设备认证策略|现有草稿不丢、首次启动/锁屏/忙态真机验证|实现待验证|
|UX-018|P1交互|源码确认入口遮挡风险|Root撤销浮层在嵌套sheet下被遮挡且5秒超时|共享详情页撤销入口，保留到下一次修改/手动关闭|嵌套删除可发现并执行撤销，重启数据一致|实现待验证|
|BUILD-005|P1构建|Actions确认|77e04f7 run47687623530：ToastBanner引用未声明reduceMotion；Wallet sendable closure捕获环境属性警告|补全环境属性并捕获Bool值；不删除减少动态效果支持|新SHA完整Xcode编译及回归|实现待验证|
|DATA-009|P2|集成复审确认|Store.Snapshot 不含 lastBackup；导入后撤销只恢复记录而留下导入备份的时间|撤销快照保留对应账本备份时间，失败仍整体回滚|导入撤销后时间与内容一致，重启重读一致|实现待验证|
|BUILD-006|P1验收|工具反例复现|verify_screenshots.py 仅检查 manifest 全文包含名称和 PNG 签名；名称指向缺失文件、另有仅8字节PNG头时仍通过|依据真实 xcresult 导出结构，将每个必需名称绑定到存在且完整可解码的图像；保留反例回归|缺失/错配/截断/损坏图像必须失败，真实导出全部通过并人工审图|实现待验证|
|UX-019|P2|独立复审源码确认|PlatformSheets.PlatformEditor.save 每次命中预置即覆盖 hex；平台无颜色编辑入口，与产品规范可后补颜色不符|编辑保留既有颜色，仅新建提供可修改建议；复用现有色板提供颜色选择|导入或自定义颜色的平台仅改备注仍保留颜色；改色后详情与重启一致|实现待验证|
|TEST-006|P1验收|Actions与完整层级确认|run47687856713 的fill/search仅按旧长度退格，光标居中时残留后缀；实际保存“Old Server Service”，实际搜索“Large Text New RecordAsset 060”|测试输入采用系统整段选择，清空后与输入后均断言字段真实值；保持原精确名称/重启断言|同一固定用例在新SHA通过，不能将错误输入误报为业务保存失败|实现待验证|
|TEST-007|P1验收|Actions层级确认/部分待定位|run47687856713 的discard同一确认sheet暴露父/子两个同标识Button，唯一元素查询失败；嵌套删除firstMatch命中不可交互底层节点|按实际顶层可操作元素定位，保留取消不保存、嵌套删除及撤销的实际结果断言|新SHA完整UI通过并检查对应截图，不绕过不可达错误|实现待验证|
|UX-020|P2|源码及实际截图确认|AccountSheets/IdentitySheet/ThreadsView/SearchView/TimelineSheet仍把邮箱手机号称为“身份”，删除平台提示“移走子项”；与无需理解技术模型的规范不一致|用户界面使用“联系方式”或“邮箱和手机号”，关系操作用记录/关联；保留“身份验证”、服务器节点与内部模型名，CSV既有表头兼容不改|既有UI完整回归保持记录/计数语义，截图核对简明文案，不改变存档及关系结构|实现待验证|
|TEST-008|P1验收|Actions层级与视频确认|run47690157006：Compact保存后TabBar“记录”为“已折叠”；Duplicate有PopoverDismissRegion而无cancel角色按钮；Masked实际Switch标签为“关联 Example 邮箱”；Nodes数字键盘覆盖添加行，第二次点击未新增节点|测试采用系统展开Tab、真实弹窗取消区域、实际Toggle语义与收起键盘操作；原功能、名称、计数、重启及隐私断言保持|原18个UI方法全部完整执行；不得删除原生交互、改用直接Store操作或跳过剩余断言|实现待验证|
|UX-021|P2|Actions实际界面确认|run47690157006的第60卡可见区域约x44…358pt，Button AX范围却为x−118.9/宽1310.6pt，超出402pt屏幕；标准button.tap后仍为首页、无详情导航栏。IdentityCardView含超宽移动poster/sheen装饰层|装饰层不参与无障碍；卡片Button用既有明确标签、值和提示统一语义，并限定真实卡面交互形状；不改变卡面视觉或用测试坐标绕过|当前卡AX范围在屏内；普通button.tap打开正确联系方式详情；位置/60条选择/重启原断言保留|实现待验证|
|BUILD-007|P1构建|Actions编译诊断确认|04a7310 / run47694688364 的 WalletView.swift:31 表达式无法在合理时间内完成类型检查；Release构建失败，UI未执行|拆分卡片Button与滚动位姿表达式，保留普通点击、AX语义、内容形状及动画数值|新SHA Release编译及全部既定回归通过，不删除无障碍修复或放宽门禁|实现待验证|
|UX-022|P2|原始截图及源码确认|0c9e8a1 / run47690157006 最大辅助字号记录页，EntitiesView.controls固定HStack使最近添加/全部状态逐字竖排；04a未改此布局|仅在辅助功能字号下将排序/筛选/重置改为全宽分行；保持字体缩放、颜色、普通字号布局和筛选行为|标准与小屏最大字号用例及对应截图通过，控件可读可操作、结果仍可滚动访问|实现待验证|
|TEST-009|P1验收|Actions时限与日志确认|cda4bfe / run47695141944 的节点用例超过180秒后runner重启，末尾passed不能代替xcresult；AtlasInteractionTests.tap(scroll:true)的for…where在控件可点后仍执行全部10轮远端查询，11段无交互查询合计约29秒|有界滚动在目标存在且可点时立即退出；保留最大滚动次数、180秒时限、真实节点增删改及重启全部断言|新SHA原方法在时限内完整通过；不能增加时限、删步骤或接受runner重启的假通过|实现待验证|
|UX-023|P2|确认需求/覆盖缺口|基线EntityEditor只有域名建议，其他资产类型未接入；原分类UI方法走手动菜单，建议按钮缺直接验证|有界纯本地规则，复用随手记建议按钮，明确接受才改草稿，正常保存才提交|原51项保持并增补SUP-01；四类规则边界、建议接受/改回/忽略保存/取消无记录/重启|9756164实现；a69cecf规则及直接UI通过，整体待完整闭环|
|OBS-001|P3观察|已撤回的审图误判；未确认为产品缺陷|run3/run5/run7旧PNG均与各自ZIP核对，争议Tab区域与完整对照相同；旧视频60.4/63.2秒派生图其实同一文件，不能证明缺失后恢复|保留原生Tab，不为误读修改产品；保存原件hash、解码边界与纠错经过|[历史原始像素报告](docs/evidence/obs001-source-pixels.md)及[run7像素摘要](docs/evidence/tab-pixels-47857939406.json)；不替代其他UI或真机验收|指定历史缺项判断全部撤回；不是代码修复通过|

TEST-007复核追加：run47690157006的NestedUndo停在等待已缓存的第3个按钮索引，尚未执行六秒保持或撤销。完整失败层级只有两个atlas.undo，视频确认资产详情底部撤销可见。等待账户详情关闭后重新定位当前可点入口，六秒后再活查询；不得把本次失败称为数据恢复失败，也不得据入口可见关闭恢复验收。

TEST-008第五轮复核：run47695141944的Masked关联开关事件8E00805E实际触点(201.0,401.8333)pt，录屏58.5/59.95秒显示右侧可见开关约x307…370/y388…415pt、没有键盘遮挡，触点落在整行文字区域，值保持0。测试按已观察到的原生滑块区域点击，仍检查0→1并保留保存、重启及隐私断言；没有快照层级证据证明存在子Switch，不臆造选择器或修改关系绑定。

OBS-001纠错：此前第五轮复核曾把36C37124-7504-4C4D-839B-71987C1EF625.png解释为中间Tab缺项。后续直接核对该旧原件、其ZIP条目、区域RGB和无损裁片，确认该区域与同状态完整对照逐字节一致；2C3AEB3E-593D-483A-810E-51FA16EB6D13.png的对照同样核对原件。run3旧PNG和录屏也完成独立像素核对；三个曾被标成不同时间的派生PNG字节完全相同。因此撤回这批特定证据的缺项和恢复判断，不解释成产品修复，不修改任何真实测试失败结果。原件与重现步骤见[纠错报告](docs/evidence/obs001-source-pixels.md)。

SEC-001/002复审细化：SecretRow的复制任务必须在离页/后台后失效；备注采用明确安全复制入口，避免原生选区复制绕过本机60秒剪贴板策略。用权限generation检查与统一SecureClipboard，仍须真机LA回调时序验收。

SEC-05/DATA-05验收补强：固定覆盖矩阵指出密码不被搜索/CSV读取、超限保存失败后原库仍可导出，原先主要由分层源码推断。对既有数据回归补直接结果断言；这不是新增已确认产品缺陷，也不将源码检查冒充实际执行。

DATA-001/MIG-001复审细化：同域名多账户可能携带不同原平台名称/分类/颜色，迁移不能静默舍弃后出现的描述字段；保留在相应账户迁移备注中。测试增加重复域名不同元数据场景，不以账户数量正确代替字段正确。

- [数据与安全独立审计](docs/audit-baseline/persistence-audit.md)：SEC/DATA/NOTIF/BACKUP的调用路径、影响、已有控制与验收。
- [产品与界面独立审计](docs/audit-baseline/product-ui-audit.md)：UX-001…017、页面动作清单、三方案比较，含全部源码定位和每项测试。
- [构建与测试独立审计](docs/audit-baseline/build-audit.md)：BUILD/TEST的真实日志、覆盖缺口和固定门槛。

MIG-001修复：基于已核实历史schema单独识别导入，稳定映射历史ID，保留字段/关系，禁止误合并；真实合成fixture两次导入ID一致，错误字段先拒绝。
PERF-001修复：删除/恢复清缓存、设置容量上限；合成大量数据反复搜索不得无界增长，密码不索引。
复审补充：256字符拼音转换上限放在共享latinForm/initials内部，同时约束记录页调用；原文子串搜索仍可匹配完整文本。长备注转换回归不能只检查全局搜索调用点。
SYS-001决定：仅打开添加页的App Intent，保留App锁，不读取/输出凭据；桌面组件暂不增加独立target或商家共享组；签名环境验证保持独立。

## 原补充需求核对

### UX-023：本地资产类型建议的范围与直接验收未完整落实

- 严重度P2；性质为已确认需求/覆盖缺口，不称为已复现数据损坏。fda3dd7的EntityEditor.swift中likelyDomain及“看起来是域名，改为域名”按钮确实存在；AddSheet仍使用静态类型入口。平台候选、已有记录检测已经接入，不能据此宣称所有资产类型建议均已交付。服务器/订阅/银行卡没有对应建议规则，PRODUCT_SPEC与原CAP标准没有明确这部分范围。
- 影响：用户只记得名称且不确定类型时，原补充任务要求的本地建议能力仅部分覆盖。现有testNoteClassificationPreservesRecordAndLongNotesAfterRelaunch使用手动菜单，没有验证域名建议按钮出现、可点、可改回及重启结果。
- 方案：复用随手记表单的同一个建议按钮；增加有界、纯本地的资产类型建议函数，以明确类型词及地址格式给建议；模糊/冲突/联系方式/纯数字不猜。建议只改草稿，普通保存仍是唯一提交点，不改schema、统计或关联规则。
- 验收：增补SUP-01，原51项固定标准和所有原方法保留；规则测试覆盖四类、地址和拒绝边界，直接UI验证接受/改回/忽略与取消无记录、保存及重启类型和备注保持。新增测试未真实运行前保持未验证。
- 状态：先登记方案并完成独立数据安全/产品UI交叉审查，澄清忽略仍可保存随手记与地址优先等边界后，已在9756164实现并复审；9756164本身未取得结果；后续a69cecf已实际通过六规则单元与两条建议UI，整体验收仍未完成。影响文件限定于本地建议模型、EntityEditor建议区域、相应用例和证据清单。

## 第七次集成发现：测试控件定位（TEST-010、TEST-011）

|ID|严重度|性质与源码位置|实证与影响|修复方案与验收|状态|
|---|---|---|---|---|---|
|TEST-010|P1验收|确认测试驱动缺陷；Tests/UI/AtlasCredentialEditingTests.swift的reach、beginAccount；新增Suggestion测试有同类静态风险但尚未运行|fda3dd7 / run47857939406的两个凭据方法在首次typeText失败。密码框AX为y855…876，实际tap事件为(201,865.5)，窗口高874；录屏显示该行未滚入可见内容区。isHittable不能单独证明字段处于安全视口，密码保留/清除业务断言尚未执行|在真实滚动容器中有界滚动，检查字段完整处于导航栏、固定底栏和键盘之外的可见视口；正常点击并确认键盘出现后输入。复用驱动于新建议方法，保留全部密码掩码、取消、明确清除、保存和重启断言及180秒限制；新SHA完整运行通过才关闭|实现待新SHA验证|
|TEST-011|P1验收|确认定位/验收缺口；Tests/UI/AtlasPrivacyCoverageTests.swift的paymentCard查询；Atlas/Features/Detail/EntityDetailSheet.swift资料行|同run订阅详情的扣款卡检查失败。68秒及84秒录屏清楚显示Privacy Card；测试使用整个app的同名firstMatch，背景搜索也有同名资产。所取snapshot仅根节点，不能确定匹配了哪一个对象；不能据此宣称扣款卡丢失。后续订阅账户菜单断言尚未执行|给当前详情真实资料值稳定标识并限定查询范围，验收实际名称及完整可见区域；静态文本不假设具有按钮语义。保留服务器、订阅全部账户菜单、遮罩、取消、关联UUID断言；新SHA完整通过并复核截图才关闭|实现待新SHA验证|

两项修正不改业务模型、持久化、身份认证或界面布局。新增无障碍标识不得覆盖已有真实控件语义；不得用直接Store注入、认证旁路、删断言或放宽时限替代真实操作。

独立交付审查已确认方案可执行，随后实现并完成数据安全与UI两方的双向代码复审；状态更新为“实现待验证”。TEST-011额外保留一张扣款卡实际可见截图，和新建议的3张共同追加到原38张，标准共42张；compact5张不变。

## 第九次集成发现：系统提示与有界等待（TEST-012、TEST-013）

|ID|严重度|性质与源码位置|实证与影响|修复方案与验收|状态|
|---|---|---|---|---|---|
|TEST-012|P1验收|确认测试交互缺口；AtlasCredentialEditingTests的reach/focus/tap及密码后操作；InteractionSupport.atlasReach|a69cecf/run47875229270的保留方法完整AX及顺序解码录屏确认系统Save Password?在回顶拖动期间出现，阻断平台字段操作；清除方法保存前包含相同Not Now/Save及frame，属于同类遮挡的强支持推断，其录像是错误文本、准确标题/时刻未直接记录。无证据证明业务数据丢失|仅Credential识别精确Sheet标题、正文及两按钮，正常点击Not Now、有界等待消失；每次reach观察和相关真实操作前后检查，处理后刷新视口，不重置8次拖动或180秒。保留全部掩码、取消/确认、切换、保存、重启及两张截图，须新SHA实际完整通过|实现及独立代码复审完成，待新SHA实际验证|
|TEST-013|P1验收|确认测试驱动缺陷；InteractionSupport.atlasReach/atlasFocus与Credential等待/诊断|清除12次reach的36次scroll/window/navigation无条件等待首次轮询合计37.25秒；实际总时限阻断最后保存/重启。保留方法最终缺失元素的identifier查询另触发snapshot异常，掩盖八次拖动失败信息。不能假定37.25秒全部可消除，也不能用提速替代TEST-012|条件已存在/可点/已消失时直接验证，未满足仍使用原上限；可选提示检查不在predicate内执行点击；失败信息使用调用位置和已有几何，不访问缺失对象属性。原断言和门禁不变，真实完整用例必须在180秒内完成|实现及独立代码复审完成，待新SHA实际验证|

TEST-010本轮初次密码输入及非空遮罩已实际成功；保留流程确认被系统提示阻断，清除流程同类遮挡为强支持推断且180秒失败，尚未完成保存与重启，故不关闭。TEST-011的Privacy方法本轮131.704秒通过，扣款卡原图已直接查看；UX-023六规则单元及两UI实际通过，整体闭环仍须下一SHA统一回归。源证据见[本轮记录](docs/evidence/ci-47875229270.json)。

## 交付环境记录

|ID|严重度|性质与证据|影响|后续动作与验收|状态|
|---|---|---|---|---|---|
|ENV-001|P1交付|98680d0的Actions 47850186379两次尝试未取得可核验结果；fda3dd7随后实际执行；9756164的run47871377565再次run failure、job cancelled、steps为空、日志BlobNotFound、工件为空。停止阶段和原因未知，空runner字段不能证明未分配|a69cecf曾恢复真实执行并有2UI失败；TEST-012/013的7a0821c后续两次run failure（job分别cancelled/failure）、steps为空、日志BlobNotFound、工件为空。最新测试修正无Xcode证明，没有IPA|保留[原两次取消](docs/evidence/ci-47850186379.json)、[中间实际执行](docs/evidence/ci-47857939406.json)、[9756164取消记录](docs/evidence/ci-47871377565.json)及[7a0821c两次记录](docs/evidence/ci-47889743644.json)；文档检查点发布后按自身SHA完整验证，不推断账单/平台原因，不绕过门禁|a69cecf取得过真实结果；7a0821c两次又无可核验执行结果，原因未知，最新实现待验证|

## 必须通过真实环境验证的风险

|ID|项目|当前证据/缺口|验收|
|---|---|---|---|
|DEVICE-001|第三方证书/profile/Team/最终entitlements|材料未取得；不能以profile权限推断App实际能力。只读工具检查 App ID prefix 与 Team ID 的独立匹配，并将额外共享 Keychain 组标为需复核；合成策略测试不能代替最终签名检查|只读工具+真机安装调用|
|DEVICE-002|Keychain同Team/跨Team/重装/换机|本地密钥设备绑定；备用密码文件为迁移路径|四情景分别恢复|
|DEVICE-003|Face ID/密码回退/后台所有sheet遮罩|源码存在，未签名真机未执行|SEC-01/02|
|DEVICE-004|iCloud目录授权/上传/跨设备恢复|文件提供程序写入与远端上传严格区分|BACKUP-04/06|
|DEVICE-005|通知送达/快捷指令锁屏/LiveContainer差异|模拟器不能代替第三方签名设备|NOTIF-05/SYS-01|
|DEVICE-006|真实UI触感/VoiceOver/大字号/透明度|a69cecf有24项标准UI通过、40张原PNG完整性证据及新增4张直接审图；两个Credential失败，小屏及真机完整无障碍仍未验证|UI-06/07|

## 实施位置与验收证据索引

下表说明实际修复路径，**不自动表示问题已经关闭**。全部固定验收及具体命名断言见 [TEST_MATRIX](docs/TEST_MATRIX.md)。业务改造主要在 `76b1e24`，集成修正在 `db94bf7`、`0c9e8a1` 及本文件所在后续提交；完整执行结果按相同 SHA 记录在 [PROGRESS](PROGRESS.md)。源码定位以文件内类型/方法为准，避免新增代码使基线行号失效。

|问题|实际实施位置与行为|固定验收与直接验证路径|
|---|---|---|
|SEC-001|SensitiveActionAuthorizer + Backup.SettingsSheet + SecretRow：每次敏感出口取得许可，后台/离页使旧许可失效|SEC-01/02；许可拒绝、取消、在途失效单元；真实每个敏感入口待真机|
|SEC-002|SecureClipboard；IdentitySheet及共享RecordNotes显式复制：localOnly、最长60秒、不延时清空|SEC-03；PrivateClipboard策略断言，实际系统到期与跨App待真机|
|DATA-001|Samples.Store.migrate：保存旧LinkedApp UUID、时间、备注；冲突拒绝，差异平台元数据保留|DATA-03；RealNativeV1LinkedFixture、ConflictingNativeV1AccountID|
|DATA-002|VaultStorage恢复journal及Store恢复接口；Settings提供摘要与恢复按钮|DATA-07/BACKUP-06；Store跨重开双向恢复与故障保持，真实恢复UI待真机|
|DATA-003|ArchivePolicy与Store.encoded、VaultStorage、BackupFileReader统一体积边界|DATA-05；超限回滚、原字节不变、仍可导出/解码/重开|
|DATA-004|移除未使用的不可靠ensurePlatform，采用saveAccount/saveAsset一次提交关联记录|DATA-02；复合保存成功及故障重开断言|
|NOTIF-001|ReminderPlanner稳定事件ID；NotificationScheduler成功后记账、保留去重历史、可见失败|NOTIF-01…05；22项通知单元与待真机递送|
|BACKUP-001|PortableBackup密码长度/UTF8共同校验；配置与输入复用同一规则|BACKUP-03；边界长度、UTF-8多字节emoji、配置拒绝一致|
|BACKUP-002|CloudBackup合并、至少5分钟常规间隔、指纹去重、空快照、用户管理版本|BACKUP-04/05；调度、关闭代际失效、writer失败状态；文件服务待真机|
|UX-001|PlatformNameInput、AccountEditor、InlineIdentityEditor、InlineAssetRelationshipEditor|CAP-02/05；仅平台名账户、内联邮箱/手机号、复合原子保存|
|UX-002|OnboardingView可跳过的一屏介绍；空账本可进入全部主页面|CAP-01；FirstLaunchCanSkipWithoutRecords|
|UX-003|IdentitySheet把编辑完成回调接回展示状态|UI-02；IdentityEditReturnsToUpdatedDetailAndCancelPreservesSavedValue|
|UX-004|共享RecordNotes展示完整备注，账户/平台/资产/联系方式详情采用该组件|UI-03；原资产分类长备注及新增三类详情完整AX/视口/末行截图；真实执行与审图后关闭，读屏仍人工|
|UX-005|EntityKind.note与EntityEditor后续分类；Store及ReminderPlanner排除不完整费用/提醒|CAP-04/DATA-09；分类保持ID/时间/备注单元与真实UI重启|
|UX-006|四Tab调用同一AddSheet；CaptureRouter系统入口复用|UI-01；四页添加存在，实际卡包/记录/搜索录入；系统入口待真机|
|UX-007|账户/联系方式/资产/平台相似提示；账户另存保留独立ID|CAP-07；DuplicateAccountCancelAndExplicitKeepNeverMerge及空用户名连续保存|
|UX-008|CaptureEditorActions：dirty时确认取消、隐藏默认返回、阻止下滑误丢|CAP-08/UI-03；已保存首条、第二草稿下拉/左缘退出受阻、明确放弃及重启；其他表单/层级仍人工|
|UX-009|EntitiesView就地查询、状态/待补充筛选、最近与名称排序|UI-04；60条记录查询/筛选/重置/排序/新增/重启|
|UX-010|Tokens语义字体、共享44pt操作、减少动态/透明度处理、无障碍标签|UI-06/07；最大字号标准/小屏实际操作与截图；VoiceOver及全量开关待人工|
|UX-011|Graph/关联选择/详情使用Mask；密码不进入搜索或CSV|SEC-05；搜索/关系、冷启动无标签卡包、统计及资产账户选择的实际UI；密码搜索/CSV单元；未覆盖页面人工|
|UX-012|NeighborBoard可从任意已有记录选中心，无联系方式时仍显示账户/平台/资产|UI-05；NestedAccountDeletionUndoRemainsAvailable的无联系方式图操作|
|UX-013|AtlasRelationships统一方向边，包含账户—资产与扣款卡反向关系|UI-05/DATA-06；4项关系投影单元、无联系方式图实际点击；付款卡图形人工|
|UX-014|PlatformLibrary调用Store结果失败时显示storageFailureAlert，草稿不假成功|UI-09；共享提交故障单元、编辑器保存失败及新增平台库首次故障/重试/重启UI；新增执行前不关闭|
|UX-015|EntityEditor服务器节点以UUID解析Binding，不保留可失效数组索引|UI-08；三节点删除中/首/末、改剩余端口、重启空节点|
|UX-016|WalletView.Dots多记录显示当前位置；HomeView可搜索选择联系方式|UI-10；SixtyContactsRemainSelectableWithoutOverflow|
|UX-017|AutoDetect不猜第三方登录；AccountEditor改变登录方式/存放位置不静默删除secret|CAP-07/SEC-05；新建会话切换选项非空保留/取消清除/确认清除及重启入口；已存密码编辑和明文仍待真机|
|BUILD-001|workflow精确触发本分支，标准和compact测试均为强制门禁|CI-01；真实run失败即停止IPA打包|
|BUILD-002|完整tee日志、always导出xcresult/附件、环境与工件；截图逐名称绑定|CI-03；真实失败工件及新提交成功工件；强制平台取消边界另记|
|BUILD-003|固定Xcode26.6/XcodeGen2.49.0，隔离标准及最小可用设备，记录运行环境|CI-03/UI-06；environment/simulators/xcresult与实际截图|
|BUILD-004|ipa_manifest检查完整SHA/Bundle/arm64/未签名与摘要；check_signing只读材料|CI-04/05；工具反例与实际IPA；最终签名兼容仍未验证|
|TEST-001|26项UI覆盖主要新增/编辑/取消/重复/删除/撤销/重启/打码/节点/大量数据/建议|CAP/UI/SUP；原51项及SUP-01覆盖矩阵逐一保留未覆盖子条件，不能把测试数量视为全验收|
|TEST-002|Root.UITestVault稳定UUID测试会话、独立目录与密钥，relaunch移除reset|CAP-06/08；连续录入及多种重启真实UI；Release无测试入口|
|TEST-003|新增真实原生v1/v2及历史Web/旧原生格式合成fixture|DATA-03；不以当前Archive明文加密用例代替历史schema|
|TEST-004|DEBUG可注入存储/Keychain错误；Store与journal集成，页面首次写失败再重试|DATA-01/07/08/BACKUP-02/UI-09；内存、密文、恢复副本、UI和重启断言|
|TEST-005|费用、通知、缓存、60资产/60联系方式、标准及compact大字覆盖|DATA-09/NOTIF/UI-04…10；固定用例+截图；真实资源占用与完整无障碍待人工|
|MIG-001|LegacyArchiveImporter识别历史短ID，固定命名空间映射，严格验证元数据/墓碑|DATA-03/04；同名不合并、稳定ID、未知字段及畸形时间拒绝|
|PERF-001|Store拼音缓存各512项、共享转换最多256字符、删除/导入清缓存|UI-10；容量1300轮输入、长文本限制及新旧查询断言|
|SYS-001|QuickCaptureIntent仅打开常规添加；本轮不增加Widget/共享组|SYS-01；源码与Release编译；系统Shortcuts/锁屏/容器待真机|
|DATA-005|Store.load旧密文规范化后实际写回，升级前保存原件|DATA-03/08；EncryptedV2UpgradePersistsV3ImmediatelyWithoutAnyEdit|
|DATA-006|ArchivePolicy统一年1…9999有限日期边界，提醒规划再次拒绝异常日期|DATA-04/NOTIF-01；保存/导入不改原库，极端日期无提醒|
|DATA-007|Store.validateStructure统一写读节点UUID唯一性|DATA-04/UI-08；DuplicateNodeIDsNeverCommitAFileThatCannotReopen|
|DATA-008|NativeArchiveValidator递归白名单、LegacyImporter严格时间类型|DATA-04；九层未知字段/非法删除时间拒绝，原密文保留|
|NOTIF-002|独立合并显式授权意图，await后检查取消，串行旧任务清理|NOTIF-02/03；授权取消、刷新合并、删除期间add竞态|
|SYS-002|CaptureRouter合并请求并等待现有页面关闭；QuickCaptureIntent要求设备认证|SYS-01；既有草稿/首次启动/锁屏的实际系统入口待真机|
|UX-018|共享详情UndoFeedback位于当前sheet；撤销不再5秒自动消失|DATA-06/UI-05；嵌套删除后等待6秒撤销、关联及重启一致|
|BUILD-005|ToastBanner声明reduceMotion，Wallet闭包捕获实际Bool|CI-01；db94及后续Release真实编译，完整新SHA回归|
|DATA-009|Store.Snapshot捕获并恢复lastBackup，失败整体回滚|DATA-01；导入撤销后时间及内容重启一致|
|BUILD-006|verify_screenshots按真实manifest绑定文件、完整PNG解码校验、SHA256|CI-03；缺失/错配/截断/损坏反例，真实失败包正确拒绝，实际成功图逐一人工检查|
|UX-019|PlatformEditor编辑保留hex，新建建议可修改，复用AtlasSkin颜色选择|UI-02；PlatformManualColorSurvivesNoteEditAndRelaunch|
|TEST-006|InteractionSupport使用真实选择替换，清空及最终value均断言|CAP/UI原精确期待保留；修正后同SHA完整UI运行|
|TEST-007|实际popover/嵌套详情按可点击顶层节点定位，不查询底层同名按钮|CAP-08/UI-05；取消不保存、删除/撤销/重启原断言保留|
|UX-020|用户可见的身份记录改为联系方式，删除/关系说明用具体记录语言|原UI计数与数据期待保持；完整新SHA回归及截图核对|
|TEST-008|InteractionSupport及两组UI用例按实际折叠Tab、PopoverDismissRegion、Toggle标签和键盘呈现操作|同18方法、全部原断言；标准与compact完整重跑|
|UX-021|IdentityCardView装饰层排除AX，WalletView卡面统一语义与实际交互形状|UI-10/07；当前卡范围、普通点击、详情导航栏、60条选择及重启|
|BUILD-007|WalletView.cardButton与positionedCard隔离编译推断，位姿Double显式类型|CI-01/02；同SHA Release与全部固定回归，未运行前不关闭|
|UX-022|EntitiesView.filterControls按辅助字号采用分行全宽；普通字号保留横排|UI-06/07；标准及小屏真实最大字号操作与原始截图|
|TEST-009|AtlasInteractionTests两处有界滚动达到存在/可点条件即break，保留真实操作与全部断言|节点原方法在180秒内完整通过；xcresult与日志交叉核对，无超时或runner重启，末尾passed片段不能代替|
|TEST-010|InteractionSupport.atlasReach/atlasFocus、Credential与Suggestion方法；真实编辑器/详情ScrollView仅加标识，完整安全视口后普通点击及键盘等待|原密码非空保留、清除取消/确认、保存重启及新建议可逆断言；实际运行/时长仍待新SHA|
|TEST-011|EntityDetailSheet/ValueRow的实际扣款卡值标识；Privacy限定当前详情并检查完整可见frame、准确名称和全树遮罩|服务器/订阅菜单、取消和UUID原断言全部保留，追加扣款卡原图；实际新SHA通过后才关闭|

P6覆盖交叉审查：UX-004、UX-011、UX-014、UX-017仍有可执行UI证据缺口，按IMPLEMENTATION_PLAN补足对应具体页面；未执行前保持待验证。对SecureField仅检查合成密码非空/遮罩长度与显式清除结果，不把它说成实际设备认证或精确明文读取。

## 问题关闭记录

当前实现与测试修正已记录在上述位置，尚未宣布整体验收。最近实际验证a69cecf为76单元通过、26UI中24通过2失败，102总/100通过/2失败/0跳过；Release通过，compact与IPA未执行。TEST-011与UX-023有该SHA直接通过与新图证据，TEST-010后续两Credential仍失败，新发现TEST-012/013已先登记。TEST-012/013已在7a0821c实现并独立复审，但该SHA的两次Actions没有可核验Xcode结果；本文件所在后续提交必须按自身SHA完整回归，不能用a69cecf或更早提交的部分通过替代。

完成当前SHA的命名方法、两个设备的截图和构建后，按TEST_MATRIX逐项填写关闭证据。SEC-001/002、DATA-002、UX-007/008/010/013/017、TEST-005、SYS-001/002还需保留各自未覆盖的真实系统或界面子项；UX-011只在已点名的泄漏路径获得直接UI证据后按该范围关闭。六项DEVICE独立保留。OBS-001已按特定原始证据撤回误判，不计为代码修复或自动化关闭。不得因整套自动化绿色而自动关闭所有人工/真机项目。
