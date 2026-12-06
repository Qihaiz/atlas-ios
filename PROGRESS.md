# Atlas 实际进度与证据

## 当前状态

2026-12-07：阶段0/1只读审计、阶段2完整计划及交叉审查已完成，计划先行提交 `9691c07eb1bd33971aec00ac6b0ea8da4aa7b78f`。本分支已实际执行四次 Actions；最新 `04a7310` 的34项工具测试通过，但Release在WalletView表达式类型检查失败，单元/UI未运行，未生成IPA。此前 `0c9e8a1` 的70项单元通过、18项UI中6项失败，仅证明该旧SHA。现按实际层级、视频、PNG与编译诊断修正测试驱动、卡片无障碍范围和最大字号筛选布局；修正后仍须完整重跑。本文不将代码存在或部分测试通过记为全部验收完成。

## 已核实基线

|项目|事实|
|---|---|
|原生仓库|Qihaiz/atlas-ios，private；用户连接有读写权限|
|测试基线|test/atlas-quality = 41676d4e4697b58180106887d1355cdc79e8a53c|
|正式分支|main = aa3a4c8d45ecbe1f65e3c5204bd10492697d29f6|
|历史仓库|Qihaiz/Atlas main = 914e776bfbc236132f6fa7ca2a8f17ecd2195f34|
|基线构建|[run 47684448654](https://github.com/Qihaiz/atlas-ios/actions/runs/47684448654)，success，2026-12-07北京时间|
|基线环境|日志：Xcode26.6 /17F113，iOS SDK26.5，iPhone17Pro模拟器|
|基线实际UI|testCoreTabsAndAddCancel通过；代码实际连续添加两个邮箱并搜索，名称虽含Cancel但未测试取消|
|基线单元证据|scheme配置10个单元方法；成功日志被tail截断，无法独立核验逐项执行，不能说未执行或已全验|
|本地环境|Linux，无swift/xcodebuild/iOS模拟器；只读源码检查在本地，实际Apple测试走Actions|
|签名材料|未提供；相关已保存文件检索未找到本次证书/profile，不能验证Team/entitlement兼容|

## 源码覆盖与认知

已取得全部52个非图片源文件，逐blob SHA核对，重建精确基线Git对象；494个原有xcassets内容在远端保留，开发工作区未取二进制，不是删除。完整读取Models/Supports/Features/Design/Info/project/workflow/tests及旧架构文档；内置目录表/图标匹配逻辑审查；历史Web app.js与旧native Models核实迁移格式。图片视觉以后续模拟器截图为依据，未逐张宣称审图。

基线实际模型为Identity、Platform、Account、Entity四种Codable值，Store主线程事务→加密文件；并非SwiftData。基线包含四页UI、CRUD、密码保存、加密备份、文件夹自动备份、通知、关系图；快速录入/安全入口/历史迁移/验证覆盖存在台账中的缺口。基线无实时双向同步、App Intent或组件，无已验证第三方entitlement。

## 计划执行对照

|阶段|计划目标|实际状态|证据|
|---|---|---|---|
|P0|只读认知/审计/计划/交叉审查|已提交|9691c07；上述SHA、日志、AUDIT及三份独立报告|
|P1|数据/迁移/原子录入|0c9数据17条、原回归10条均通过；两条既有方法的新断言待最终CI|schema3/NativeValidator/LegacyImporter；lastBackup撤销/超限/旧格式等实际执行|
|P2|安全/备份/恢复|0c9 Security17条通过，含两个Store跨重启恢复集成；签名系统能力待真机|恢复journal/认证permit/备份状态；直接恢复UI仍保留人工边界|
|P3|产品/UI|关系单元4条通过；UI12过6败；按实际层级/视频修正驱动与卡片AX范围|18个UI方法全部执行，无超时；已通过分类/手机号取消/颜色保持/失败保存等|
|P4|提醒/快捷入口|通知单元22条通过；快捷指令系统调用待真机|通知事件、授权取消、合并与失败；App Intent不读取凭据|
|P5|Xcode/单元/UI/IPA|0c9 Release通过；88项XCTest为82过6败0跳过；34项工具回归通过；无IPA|完整日志/xcresult及21张真实PNG已取得；compact因标准lane失败未运行|
|P6|独立复审/最终四图/交付|模块交叉复审及实际源码四类图已完成；最终验收未完成|新增TEST-008、UX-021先登记后修正；不把截图存在当作整个UI用例通过|

## 交叉审查结论

构建/平台审查认可方案，提出并纳入六项条件：v3回滚需旧备份；历史ID确定映射且不误合并；提醒去重不含动态时间；认证支持密码回退且安全失败；本机副本与便携备份区分；最终SHA绑定全部真实证据。产品与数据负责人确认文件所有权与接口边界。无业务改动先于计划。

## 后续证据记录规则

### 集成前已实际执行

### 首次集成真实结果

- 实现提交 `76b1e249ef7611f7af83b8a8ac5efa0f9abe1927`；CI提交 `77e04f77fbdea545c6a802fe1041bc2088c3b844`。
- [run 47687623530](https://github.com/Qihaiz/atlas-ios/actions/runs/47687623530) 已真实执行：工具链选择、XcodeGen、22项工具测试及工程生成成功；Release构建失败（BUILD-005），单元/UI因构建失败尚未运行，没有生成IPA。
- 实际诊断：`SheetKit.swift:323 cannot find 'reduceMotion' in scope`；另有Wallet环境属性在Sendable闭包中访问警告。已登记后补环境变量和显式值捕获，等待新SHA验证。
- 失败证据工件 `Atlas-verification-77e04f77fbdea545c6a802fe1041bc2088c3b844` / artifact `16003802283` 已保留完整日志。失败不被忽略，也不按旧提交结果关闭问题。

### 第二次集成真实结果

- 提交 `db94bf7a91998a956628c8baadc5654da74882b8`；[run 47687856713](https://github.com/Qihaiz/atlas-ios/actions/runs/47687856713)，整体 **failure**。Release构建通过；22项Python工具测试通过；75项XCTest中70通过、5失败、0跳过。其中66项单元全部通过，9项UI中4通过5失败；小屏lane因标准lane失败未执行，没有IPA。
- 实际设备为 iPhone 17 Pro / iOS 26.5 (23F77)；Xcode26.6。完整 `standard-xcresult-summary.json` 与完整日志一致。工件 [16004073484](https://github.com/Qihaiz/atlas-ios/actions/runs/47687856713/artifacts/16004073484) 324,413,560字节，SHA256 `8ce4c4dec0d6ff985f6ac5c78bd6fa7f427ae43912972669e8d65272d322b30c`。
- 通过的UI：CoreTabsAndAddCancel、FirstLaunchCanSkipWithoutRecords、ConsecutiveAccountsAndAssetsPersistAfterRelaunch、DeleteUndoAndRelaunch。其余不得标为通过。
- TEST-006：NameOnly失败时实际名称是 `Old Server Service`，Compact失败时实际查询是 `Large Text New RecordAsset 060`；完整UI层级及二进制Snapshot互证。测试退格没有保证光标位置，保留后缀；共享输入替换改为系统选段、清空断言、最终字段值断言，原精确预期保留。
- TEST-007：InlineIdentity/Discard同一个确认sheet存在父/子两个同ID按钮；NestedDelete取到被上层sheet遮住的下层按钮。实际视频末帧仍显示上层账户的删除按钮。修改查询层级，不以删除测试或降低断言处理。
- 已实际查看大字号表单、初始搜索及嵌套详情视频帧，并导出7张PNG。新截图工具完整校验及独立图像解码均通过这7张文件；**不代表要求的27张截图齐全**。用新门禁检查该失败证据包会正确失败（缺20张）。
- BUILD-006工具反例已修：每个截图名称绑定实际测试及实际PNG，检查完整数据流、CRC、尺寸、路径与SHA256；34项Python回归本地通过。下一CI必须执行并保存新结果。
- 新增70单元+18UI的完整固定名单；源码发现门禁继续保留。标准lane88项、compact lane1项，标准27张/compact5张截图。工作流为全部真实操作预留45分钟标准lane与8分钟compact，单个测试180秒保持，作业65分钟并预留证据上传窗口。
- UX-019修正平台编辑覆盖自定义颜色，复用现有色板；DATA-009修正导入撤销的备份时间。当前所有新增业务和测试差异仍需新提交的构建、测试和截图证据。

### 第三次集成真实结果

- 提交 `0c9e8a1c8253d44763fd9b2bae64419294e235fc`，实际运行 [47690157006](https://github.com/Qihaiz/atlas-ios/actions/runs/47690157006)，job `146210548772`，整体 **failure**。Release构建通过且该构建段无warning/error；34项Python工具测试通过。88项XCTest为82通过、6失败、0跳过；70项单元全部通过，18项UI为12通过6失败，无用例超时。UI总执行1774.459秒；小屏lane未运行，没有IPA。
- 环境为 Xcode26.6 / iOS26.5 (23F77) / iPhone17Pro，实际工件 [16005488386](https://github.com/Qihaiz/atlas-ios/actions/runs/47690157006/artifacts/16005488386) 共497,627,765字节，下载后SHA256核对为 `cc3bac1daf01ace793e2dabafe5c16efdff59475104c8bfeff83a0181dc38819`。21张1206×2622 PNG均通过完整PNG检查及独立图像解码；标准要求27张仍缺嵌套撤销1张、节点2张、重复账户1张、打码2张，不能算截图门禁通过。
- 原输入替换和取消定位修正已在真实运行闭合：NameOnly、InlineIdentity、SavedRecordSurvivesDiscard均通过。新增保存失败保留草稿/重试/重启、联系方式编辑取消、内联手机号取消与保存、随手记长备注后分类、平台颜色跨重启均通过。
- TEST-007：Nested失败在等待缓存的index2撤销控件，尚未执行六秒或点击。完整层级仅剩两个undo；原视频线性解码显示资产详情底部横幅可见。修正过渡等待和活查询，保留后续恢复断言。
- TEST-008：Compact保存后列表已有61条及新记录，但TabBar为系统折叠状态；Duplicate实际有PopoverDismissRegion而无cancel角色；Masked开关真实标签是“关联 Example 邮箱”；Nodes数字键盘遮住第二次添加行，节点数仍为1。以真实原生操作修正驱动，不修改产品去迎合错误定位。
- UX-021：第60张卡视觉正常但AX范围宽1310.6pt、起点−118.9pt，超出402pt屏；普通button.tap后仍为首页。已登记卡片装饰语义及命中范围修正，下一轮必须验证范围、普通点击及正确详情。
- 本次提交包含输入替换/顶层按钮定位、平台颜色、lastBackup撤销、完整PNG门禁及88项固定清单。其后工作区另补UX-020用户词汇、两条既有数据用例直接断言、51项测试覆盖映射及签名说明精度，均需最终提交再执行同一组完整回归。
- 所有51项固定标准与88个实际Swift方法已建立映射；文档内部链接、方法名及固定名单与源码一致性校验通过。这是文档/清单校验，不是Swift运行结果。
- 对未提交增量再次独立交叉复审：数据/安全负责人核对20项固定数据、安全与备份标准及两条增强断言；产品负责人核对18项实际UI方法、文案与定位；平台负责人核对未签名/重签摘要、云写入说明及工作流发布条件。发现并修正文案中的平台删除状态、云写入边界和大量数据fixture说明；没有改变测试断言或降低验收。
- 2026-12-07北京时间03:40再次读取远端refs：main仍为`aa3a4c8d45ecbe1f65e3c5204bd10492697d29f6`，原测试仍为`41676d4e4697b58180106887d1355cdc79e8a53c`。独立分支为0c9；原分支无变更。
- TEST-007/008与UX-021修正的五个源码/测试文件完成另一负责人独立复审：保留18个UI方法及27个截图名称；Compact仍在键盘存在时验保存/取消；嵌套撤销仍等待六秒并实际点击后验关联和重启；节点仍验三UUID及首中末删除；第60卡仍普通button.tap并新增范围与专属详情断言。只读复审及diff检查通过，尚需新提交真实运行。

- 本地主代理及各模块负责人执行 `git diff --check` 均无错误；本地22项工具回归全部通过，不能替代Swift编译。
- 数据模块由产品实现者独立复审，修正旧密文未规范化落盘、差异元数据丢失、未知字段静默忽略、重复节点ID与极端日期写入边界。
- UI模块由安全负责人独立复审，修正SecretRow离页异步复制、备注剪贴板、嵌套详情撤销不可达。
- 通知/Root/快捷入口由构建负责人独立复审，修正授权取消与合并请求，快捷入口显式本机认证并延后到现有页面关闭。
- 主代理复审VaultStorage恢复日志提交点、CloudBackup代际取消/真实状态、计划门禁与测试约束；真实系统交互一律待Actions或真机。

每个阶段记录准确提交、执行命令/Actions链接、命名用例/数量/失败跳过数、结果附件/截图、复审人及残余项。关闭问题在AUDIT填证据，不仅填“已修”。新增问题先记录再修。最终图以最终代码为准。未完成全部验收前不标产品“全部完成”。


### 第四次集成实证：04a7310（2026-12-07，Asia/Shanghai）

- Actions [47694688364](https://github.com/Qihaiz/atlas-ios/actions/runs/47694688364)，job146224893036，Release在WalletView.swift:31报“unable to type-check this expression in reasonable time”。工具34项通过；单元、UI及小屏未执行，未生成IPA。登记BUILD-007，不将上轮70单元结果借用于该SHA。
- 失败验证工件16006486509，15,310字节，下载后已核对SHA256 `c5e8023b4f56c5d775c86b35cfafc4d614560644a25875fb1d6b2cf743bf8608`。保留原始编译日志与失败状态。
- run3原始截图独立复核：账户、资产、内联联系方式、完整长备注、后续分类、平台颜色未见新的明确视觉阻断；最大辅助字号记录页的筛选工具区确有竖排拥挤，新增UX-022。两张系统Tab截图存在部分图标暂缺，其他同批四Tab完整，持续性及点击影响尚未确认，待新SHA截图/连续帧核实。

- BUILD-007拆分后经产品负责人独立diff复审，普通Button、无障碍语义、内容形状、滚动目标、reduceMotion和全部位姿常数保持；UX-022由主代理独立核对，辅助字号分行，普通字号横排与筛选/排序/重置逻辑保持。当前仅静态复审，实际编译与界面结果仍待新提交。
