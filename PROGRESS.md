# Atlas 实际进度与证据

## 当前状态

2026-12-07：阶段0/1只读审计、阶段2完整计划及交叉审查已完成，计划先行提交 `9691c07eb1bd33971aec00ac6b0ea8da4aa7b78f`。本分支已实际执行两次 Actions；最新已完成的 `db94bf7` Release构建与66项单元测试通过，但9项UI中5项失败，整体未通过，未生成IPA。失败证据已定位，当前修复及扩充覆盖等待下一提交完整重跑。本文不将代码存在或部分测试通过记为全部验收完成。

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
|P1|数据/迁移/原子录入|已运行版本的数据15条、原回归10条均通过；新增断言待新CI|schema3/NativeValidator/LegacyImporter；当前Data17条|
|P2|安全/备份/恢复|已运行版本Security15条通过；当前新增2条Store集成待CI|恢复journal/认证permit/备份状态；当前Security17条|
|P3|产品/UI|关系单元4条通过；UI4过5败；定位后修正并扩充，待重跑|当前18个UI方法，含新分类/手机号取消/重复/打码/60联系方式/失败保存|
|P4|提醒/快捷入口|通知单元22条通过；快捷指令系统调用待真机|通知事件、授权取消、合并与失败；App Intent不读取凭据|
|P5|Xcode/单元/UI/IPA|db94bf7 Release通过，整体UI未通过，无IPA；工具34条本地通过|完整日志/xcresult及7张真实PNG已取得；新标准88项XCTest+compact1待执行|
|P6|独立复审/最终四图/交付|模块交叉复审及实际源码四类图已完成；最终验收未完成|新增DATA-009、UX-019、BUILD-006、TEST-006/007均先登记后修正|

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

- 本地主代理及各模块负责人执行 `git diff --check` 均无错误；本地22项工具回归全部通过，不能替代Swift编译。
- 数据模块由产品实现者独立复审，修正旧密文未规范化落盘、差异元数据丢失、未知字段静默忽略、重复节点ID与极端日期写入边界。
- UI模块由安全负责人独立复审，修正SecretRow离页异步复制、备注剪贴板、嵌套详情撤销不可达。
- 通知/Root/快捷入口由构建负责人独立复审，修正授权取消与合并请求，快捷入口显式本机认证并延后到现有页面关闭。
- 主代理复审VaultStorage恢复日志提交点、CloudBackup代际取消/真实状态、计划门禁与测试约束；真实系统交互一律待Actions或真机。

每个阶段记录准确提交、执行命令/Actions链接、命名用例/数量/失败跳过数、结果附件/截图、复审人及残余项。关闭问题在AUDIT填证据，不仅填“已修”。新增问题先记录再修。最终图以最终代码为准。未完成全部验收前不标产品“全部完成”。
