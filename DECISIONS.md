# Atlas 决策记录

2026-12-07；所有决策先于业务改动冻结。后续变更在此追加，不覆盖历史理由。

|编号|决定|依据与代价|
|---|---|---|
|D-001|基于test/atlas-quality的41676d4创建audit/atlas-stability-20261207|已核实该分支仍是最新；main=aa3a4c8，均保留|
|D-002|保留Codable JSON+AES-GCM，不改SwiftData|真实源码如此，已有事务回滚；重写无明确收益且放大迁移风险|
|D-003|平台ID内部必需，输入平台名时原子创建平台与账户|消除用户前置顺序，同时维护关系完整性；用户名和身份可空|
|D-004|新增Entity.note，schema v3|无需任务/收件箱新层；随手记不统计不提醒；旧版本不能直接读取v3|
|D-005|不按平台/用户名猜测合并账户|空用户名或相同用户名不能证明同一账户；重复仅提示，由用户选择|
|D-006|一屏可跳过欢迎代替五步重复建档|保留所有常规录入能力，移除空动作和强制首次整理|
|D-007|保持现有暗色/品牌/卡片/Liquid Glass风格|优先修层级、语义、字号、触控与减少动态效果，不做视觉换代|
|D-008|整库敏感出口统一设备所有者认证|单条密码认证不能被全量导出绕过；设备密码可回退，失败不放行|
|D-009|Files用户选目录保存密码加密版本备份|不用商家容器/复杂服务器；提供程序写入不冒充远端上传；不实现双向同步|
|D-010|自动备份合并写入，不自动删除旧备份|限制频率与CPU，避免擅自删除历史安全副本；用户在Files管理版本|
|D-011|可恢复本机副本与便携备份分开|本机副本依赖原Keychain，便携备份承担换设备/Team恢复|
|D-012|真实历史schema合成fixtures+不可降级假装兼容|旧测试仅测明文转加密；新增v3前保留旧格式检查点，代码回滚必须配旧备份|
|D-013|提醒按资产/到期事件持久去重，系统接受后记账|防每次前台重复重发；动态now+60不进入事件ID|
|D-014|App Intent只打开添加页，组件暂不新增target|满足快速入口；无凭据泄露面和共享组依赖；组件若后续做需独立价值/签名评估|
|D-015|新分支CI必须真跑并保留成功证据|原触发/测试硬编码旧分支；日志尾部不足以审计全部执行|
|D-016|签名事实来自最终签名App+profile+设备|未取得第三方材料，不能把profile含权限等同实际成功；交付只读检查脚本|
|D-017|没有外部服务授权时不启用任何云账户连接|所有备份位置选择由用户在系统文件界面完成，测试仅用合成记录|

## Apple 官方依据

- [Liquid Glass adoption](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)：导航/交互层与原生控件、避免过度叠加，尊重无障碍。
- [Document browser](https://developer.apple.com/documentation/uikit/uidocumentbrowserviewcontroller)：系统文件提供程序可管理iCloud访问，区别于应用自身CloudKit容器。
- [Directory access](https://developer.apple.com/documentation/uikit/providing-access-to-directories)：security-scoped URL、minimalBookmark、协调读写与撤权。
- [TN2311](https://developer.apple.com/library/archive/technotes/tn2311/_index.html)：App ID prefix改变可失去原Keychain访问，Bundle ID保持不代表跨Team密钥可读。
- [Device owner authentication](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthentication)：设备所有者认证与设备密码回退。

以上是平台设计依据；实际第三方签名、iCloud/Keychain/Face ID/通知仍需要当前构建真机证据。

## 计划交叉审查补充

- D-018：普通保存成功即完成；保存并继续为独立动作，旧UI测试保留两条记录断言但按新操作路径更新。
- D-019：未保存草稿通过取消确认、dirty时隐藏默认返回及禁止下滑丢弃保护；不新增持久草稿系统。
- D-020：升级检查点不可覆盖；旧明文在验证后先加密保留原版本再迁移；恢复读取先于任何覆盖。
- 三方最终交叉审查均通过，无阻断冲突。

## 实施阶段细化（不改变原目标）

- D-021：恢复采用候选加密副本与提交日志，按当前密文摘要识别真正提交点。新账本写入失败保留旧恢复副本；发布副本失败时日志可跨重启选择正确副本。依据DATA-002/TEST-004失败窗口复审。
- D-022：原生与历史JSON都在覆盖前检查未知字段；日期范围、标识唯一性及大小限制在写入/重读两端一致。迁移差异元数据保留为对应记录备注，不能静默忽略。依据DATA-005…008。
- D-023：密码显示/复制统一一次操作许可；后台/离页失效。备注提供本机限时复制入口。应用锁每会话只自动认证一次，取消后由用户重试。
- D-024：共享详情页提供撤销反馈，不再5秒后自动失去入口。保留到下一次修改或用户关闭；不增加新的回收站管理层。
- D-025：通知授权意图独立合并，取消的旧同步不能继续申请权限。保留尚未过期的当前事件历史，不用固定2048截断造成重复提醒；当前日历与时区一起写入触发器。
- D-026：快捷入口显式要求本机认证，只保留一个待打开标记，等现有sheet结束再显示，避免丢弃用户草稿。此策略仍须最终签名真机验收。
- D-027：最终签名检查单独核对 Keychain 访问组归属。允许描述文件中的合法 App ID prefix 与 Team ID 不同；但即使描述文件允许，额外的共享 Keychain 组也不能直接判定安全，必须标记为需复核。Atlas 源码不申请商家共享组，重签工具是否注入其他组须从最终签名 App 检查。Apple 说明 Keychain 未显式指定访问组时使用首个访问组或 App ID，因此只有证书和描述文件匹配不足以验证私人密钥隔离。依据：[kSecAttrAccessGroup](https://developer.apple.com/documentation/security/ksecattraccessgroup)、[Keychain sharing](https://developer.apple.com/documentation/xcode/configuring-keychain-sharing)。
- D-028：澄清渐进录入的精确平台复用：名称去除首尾空白、忽略大小写后唯一一致时复用平台；多个同名须明确选择，模糊建议须确认。此规则沿用已规划的一平台多独立账户，不合并账户或联系方式，也不变更已有平台元数据。产品规范与原子保存测试统一描述。
- D-029：本分支中修正历史 Release 模板的“数据只存在本机”说明，使其准确描述用户选择文件夹后的加密备份。仅修改文本，不改变 main-only 发布条件；本轮不修改 main、不运行正式发布。
- D-030：模拟器测试遵循实际原生交互：收缩Tab先展开，popover通过系统取消区域关闭，表单先收起遮挡的键盘。不能通过取消原生效果、直接改Store或删断言获得通过；控制语义和运行结果分开判断。
- D-031：卡片光泽/海报装饰保留视觉，但不参与无障碍范围或命中区域。卡片提供单一明确的可访问按钮，测试继续普通激活并确认正确详情，不用测试专属坐标绕开UX-021。依据：[Apple content shape](https://developer.apple.com/documentation/swiftui/contentshapekinds/accessibility)、[单一无障碍元素](https://developer.apple.com/documentation/swiftui/accessibilitychildbehavior/ignore)；装饰、命中和可访问语义分别处理，保留按钮的明确名称与动作。

- D-032：独立复审识别可执行的原验收证据缺口时，追加具体页面UI并加强固定门禁；不以共享组件/单元测试替代页面结果。已有密码编辑入口需要设备认证，测试不添加成功绕过；只在新建草稿中验证选项切换和显式清除，已存凭据/精确明文仍列真机。合成显示fixture只存在于DEBUG隔离会话，不进入Release。

- D-033（UX-023，2026-12-08，实施前）：补足用户明确要求的本地资产类型建议，继续复用随手记表单内的单个建议按钮。依据明确类型词或地址格式提出可忽略建议；模糊品牌、纯数字、邮箱、冲突线索不自动分类。用户主动点击只改草稿，并可在原菜单改回；正常保存仍是唯一提交点。没有外部识别服务、新管理层、静默写盘或账户合并。原域名建议有实现但缺直接UI证明，因此新增SUP-01及直接用例，原手动分类验收完整保留；识别范围必须按实际规则说明，不声称任意自由文本可准确分类。

- D-034（TEST-012/013，实施前）：凭据UI测试按真实系统密码提示选择Not Now，并保留全部保存/重启断言。仅对已观测的确切Sheet启用有界处理，其他测试默认无处理；不改变产品密码行为或系统AutoFill设置。即时条件检查消除无必要等待，失败诊断不查询缺失元素。保持固定方法、截图、180秒及原作业门禁，实际通过前不关闭问题。
