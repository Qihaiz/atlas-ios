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
