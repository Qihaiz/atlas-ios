# Atlas 固定验收覆盖与证据边界

本文逐项对应 [ACCEPTANCE.md](../ACCEPTANCE.md) 的全部 **51 项原固定标准及追加的 SUP-01**，不改写或降低标准。方法名称、断言及源码边界由产品、数据安全、构建三个模块交叉复核，主代理合并核对。覆盖关系最初依据 `0c9e8a1` 建立；后续文案、测试操作定位和追加的界面覆盖均需本次提交自己的执行证据。

**这里记录“测试覆盖了什么”，执行结果统一见 [PROGRESS.md](../PROGRESS.md)。** 编译、单元、模拟器实际操作、截图人工复核和最终签名真机必须分别记录。没有直接覆盖的子条件如实保留；“未覆盖”不自动等同“已确认产品缺陷”，也不等同已验收。所有测试资料均为隔离的合成数据。

## 源码入口

- [数据测试](../Tests/Unit/AtlasDataTests.swift)、[基础回归](../Tests/Unit/AtlasRegressionTests.swift)、[关系测试](../Tests/Unit/AtlasRelationshipTests.swift)、[安全与恢复](../Tests/Unit/AtlasSecurityTests.swift)、[通知测试](../Tests/Unit/AtlasReminderTests.swift)。
- [主要交互](../Tests/UI/AtlasInteractionTests.swift)、[渐进录入与隐私交互](../Tests/UI/AtlasProgressiveInteractionTests.swift)、[保存失败交互](../Tests/UI/AtlasFailureInteractionTests.swift)。
- [平台库故障及长备注](../Tests/UI/AtlasCompletionInteractionTests.swift)、[统计与选择器打码](../Tests/UI/AtlasPrivacyCoverageTests.swift)、[新建凭据保留及清除](../Tests/UI/AtlasCredentialEditingTests.swift)。
- [本地类型建议规则](../Tests/Unit/AtlasAssetSuggestionTests.swift)、[建议按钮真实交互](../Tests/UI/AtlasSuggestionInteractionTests.swift)。
- [固定用例名单](../tools/verification/required_tests.json)、[实际执行门禁](../tools/verification/verify_test_results.py)、[图像证据门禁](../tools/verification/verify_screenshots.py)、[工作流](../.github/workflows/build.yml)。
- [最终签名与真机清单](DEVICE_ACCEPTANCE.md)；证书、真实账户、跨设备恢复与系统交互不能由合成 fixture 替代。

## 方法所属文件

为避免重复长路径，以下使用类名前缀；每个方法名都按当前源文件逐一读取。

|前缀|实际类和源码路径|方法数|
|---|---|---|
|I|`AtlasInteractionTests`，`Tests/UI/AtlasInteractionTests.swift`|10 个 UI 方法|
|P|`AtlasProgressiveInteractionTests`，`Tests/UI/AtlasProgressiveInteractionTests.swift`|7 个 UI 方法|
|F|`AtlasFailureInteractionTests`，`Tests/UI/AtlasFailureInteractionTests.swift`|1 个 UI 方法|
|C|`AtlasCompletionInteractionTests`，`Tests/UI/AtlasCompletionInteractionTests.swift`|2 个 UI 方法|
|V|`AtlasPrivacyCoverageTests`，`Tests/UI/AtlasPrivacyCoverageTests.swift`|2 个 UI 方法|
|E|`AtlasCredentialEditingTests`，`Tests/UI/AtlasCredentialEditingTests.swift`|2 个 UI 方法|
|Q|`AtlasSuggestionInteractionTests`，`Tests/UI/AtlasSuggestionInteractionTests.swift`|2 个 UI 方法|
|A|`AtlasAssetSuggestionTests`，`Tests/Unit/AtlasAssetSuggestionTests.swift`|6 个单元方法|
|D|`AtlasDataTests`，`Tests/Unit/AtlasDataTests.swift`|17 个单元方法；下表只引用相关项|
|R|`AtlasRegressionTests`，`Tests/Unit/AtlasRegressionTests.swift`|10 个单元方法；下表只引用相关项|
|G|`AtlasRelationshipTests`，`Tests/Unit/AtlasRelationshipTests.swift`|4 个单元方法|
|S|`AtlasSecurityTests`，`Tests/Unit/AtlasSecurityTests.swift`|17 个单元方法；下表只引用相关项|
|N|`AtlasReminderTests`，`Tests/Unit/AtlasReminderTests.swift`|22 个单元方法；下表只引用相关项|

UI 用例在隔离合成测试库上执行真实界面操作，使用独立 session 和真实磁盘；重启时移除 reset 参数。大量初始记录由 DEBUG fixture 预置，磁盘失败由限定故障注入；目标录入、编辑、删除和撤销仍通过界面完成。名称搜索结果的 `atlas.search.*Result.<UUID>` 可用于确认记录身份。共享输入工具在 `Tests/UI/InteractionSupport.swift`；输入断言验证替换后值，不能将定位失败解释成业务成功。

## CAP 固定场景

|验收 ID|当前实际 UI 方法及断言|相关单元方法及断言|仍需保留的覆盖边界|
|---|---|---|---|
|CAP-01 首装无数据进入四主页面|`I.testFirstLaunchCanSkipWithoutRecords`：未完成引导启动，点跳过，逐一进入记录/关系/搜索/卡包，每页添加按钮存在；移除引导启动参数后重启，不再出现跳过按钮；保存空首页截图。|`R.testFreshLedgerAndDistinctIdentities` 在任何录入前断言 `Store.isEmpty`。|UI 未逐页断言所有计数均为零；初始空状态的措辞、VoiceOver 阅读及真机首装权限弹窗需截图/人工检查。该单元方法随后添加数据，不可描述成四页空 UI 测试。|
|CAP-02 只记得平台名称即可存账户|`I.testNameOnlyAccountAndAsset`：空账户保存按钮禁用，只填平台名称后保存；按平台名搜索并打开 **accountResult**，断言“未填用户名”；重启后仍可找到该账户。|`D.testNameOnlySequentialAccountsKeepDistinctIDsAndOneExplicitPlatform`：只填平台名连续保存两个账户，只有一个平台、两个独立账户 UUID、空用户名与空联系方式保持，重读一致。`D.testAtomicAccountFailureRollsBackPlatformIdentityAndAccountAcrossRestart` 成功分支断言平台与账户各一条、关系合法。|UI 不直接读取平台/账户数量；“平台和账户各一条”的精确计数属于单元断言。多个同名平台的用户选择分支尚无 UI 自动化；不得用唯一精确匹配自动复用的测试替代。|
|CAP-03 资产只填名称可保存，不制造费用/提醒|`I.testNameOnlyAccountAndAsset`：选择服务器，只填名称，正常保存/搜索/详情，重启仍存在。|`D.testMonthlyCostsExcludeIncompleteAndInactiveRecordsAndConvertWithinEachCurrency`：空/零金额等不进入币种总额。`D.testNoteIsExcludedFromCostsAndExpiryAndClassificationRetainsIdentity`：随手记即使带费用和日期也不计费用/到期。`N.testPastDisabledInactiveNoteMissingAndInvalidDatesExcluded`：缺日期、关闭到期、随手记等不生成提醒事件。|UI 主路径直接覆盖服务器，未逐种运行卡片/域名/订阅的名称唯一输入；UI 未进入统计页或系统通知列表确认零变化。单元规则覆盖不等于真实系统未递送通知；其他类型和通知实际递送保留人工边界。|
|CAP-04 随手记重启可查，分类保持 ID/备注/时间|`P.testNoteClassificationPreservesRecordAndLongNotesAfterRelaunch`：保存随手记与多行长备注；重启前后结果 UUID 相同；备注 AX label 与完整输入精确一致；改成域名再重启，UUID 不变、进入“编辑域名”、不再出现随手记分类入口，完整备注仍相同；保存两张截图。|`D.testNoteIsExcludedFromCostsAndExpiryAndClassificationRetainsIdentity`：修改为订阅后记录数仍为一、UUID/创建时间/备注保持、重读一致；分类后费用/到期规则生效。|UI 与单元分别覆盖改域名/改订阅；创建时间保持是单元断言，不是界面读取结果。完整 AX label 不保证长备注每段视觉均可滚动阅读，需检查截图并人工读到末尾；卡片/服务器分类分支未逐个做 UI。|
|CAP-05 后补邮箱/手机号，取消无半条记录|`I.testInlineIdentityAndCancelEdit`：已存账户内联加入邮箱，保存回详情能看到邮箱；再修改用户名后取消，重启邮箱/关联保留，取消的用户名不存在。`P.testInlinePhoneDiscardLeavesNoRecordThenSavePersists`：已有账户内联加入手机号后放弃父编辑器；重启搜索手机号得到零联系方式与零关联账户结果；再次加入并保存，重启得到各一个结果，账户详情显示规范化手机号。|`D.testAtomicAccountFailureRollsBackPlatformIdentityAndAccountAcrossRestart`：平台+账户+新邮箱同次保存故障，三者均不存在、旧文件字节保持、重启仍无残留；恢复写入后一次提交成功。`D.testAtomicAssetFailureLeavesNoNewRelationshipRecords`：资产内联平台/账户失败时无部分记录，重试后关系重读正确。|手机号 UI 覆盖的是“确认内联草稿后放弃父编辑器”，没有独立执行内联弹层自身的取消/下滑；它编辑已存在的平台账户，新增账户同时创建平台再取消的无半条平台情形主要由保存边界和单元故障回滚支持，尚无独立 UI 计数断言。|
|CAP-06 连续新增两个账户与两个资产，独立且重启保留|`I.testConsecutiveAccountsAndAssetsPersistAfterRelaunch`：账户保存并继续→第二账户普通保存；随手记保存并继续→第二条普通保存；重启后分别搜索四个唯一名称，要求对应类型结果存在。`I.testCoreTabsAndAddCancel` 另测连续两个邮箱且前条输入被清空。|`D.testNameOnlySequentialAccountsKeepDistinctIDsAndOneExplicitPlatform` 直接断言账户 UUID 集合与重启保持；`R.testFreshLedgerAndDistinctIdentities` 断言邮箱 UUID 集合。|连续录入 UI 断言四条均存在，没有直接比较两资产的 UUID 或精确计数；独立名称及分别可检索提供功能证据，但不能写成已经通过所有类型/多轮无限连续录入压力测试。|
|CAP-07 相似记录提示，账户不自动合并|`P.testDuplicateAccountCancelAndExplicitKeepNeverMerge`：同平台同用户名保存触发提示；取消提示后输入仍在，放弃编辑后结果只有一个；再次录入并显式另存，结果为两个独立 UUID，包含原 UUID，重启后 UUID 集合相同。|`D.testNameOnlySequentialAccountsKeepDistinctIDsAndOneExplicitPlatform`：空用户名不自动合并，也不返回重复提示；`D.testWebShortIDsAndDivergentPlatformMetadataMigrateStablyWithoutAccountMerge`：旧数据同域名同用户名仍保留独立账户。|同平台不同非空用户名的新增 UI 分支没有单独方法；重复邮箱/手机号提示、“多个同名平台选已有项”也未作为 UI 用例执行。不能把相似账户测试描述为所有重复检测均已验证。|
|CAP-08 首条保存后放弃第二条，只丢弃草稿|`I.testSavedRecordSurvivesDiscardAndRelaunch`：首条随手记保存并继续、第二条输入后收起键盘，实际下拉编辑导航区及左缘返回尝试，均断言编辑器可操作且草稿值保持；再点取消与放弃确认；重启首条可查、第二条无结果。|没有专门单元“编辑器取消”方法；Store 回滚方法覆盖写失败，不能代替用户取消。|实际覆盖随手记编辑器的下拉/左缘返回尝试与“取消按钮→确认放弃”；其他表单和嵌套层级、系统杀进程时未保存草稿的处理需人工检查。已保存记录在重启后保留有 UI 断言。|

## UI 固定场景

|验收 ID|当前实际 UI 方法及断言|相关单元/源码证据|仍需保留的覆盖边界|
|---|---|---|---|
|UI-01 四 Tab 统一添加；搜索无结果可继续录入|`I.testCoreTabsAndAddCancel`、`I.testFirstLaunchCanSkipWithoutRecords` 逐页断言同一添加 ID 存在；Core 方法在卡包/搜索调用统一添加并执行保存/取消；`I.testCompactLayoutAndLargeText` 从记录页进入随手记。|`Atlas/Features/HomeView.swift`、`Atlas/Features/Entities/EntitiesView.swift`、`Atlas/Features/Graph/ThreadsView.swift`、`Atlas/Features/Search/SearchView.swift` 连接 `Atlas/Features/Detail/EntityEditor.swift` 中统一 `AddSheet`，属于源码证据。|关系 Tab 添加按钮目前只断言存在，没有从该 Tab 实际打开并保存；“搜索无结果后点添加并成功录入”没有独立完整流程。输入未自动上传属于源码/依赖及网络行为审查，UI 点击测试不能单独证明无上传。|
|UI-02 邮箱/账户/资产/平台保存后返回更新详情，取消保留原记录|`P.testIdentityEditReturnsToUpdatedDetailAndCancelPreservesSavedValue`：邮箱修改后详情可见新值；另一次改值取消，重启旧输入和取消输入均查不到，仅已保存的新值同 UUID 存在。`I.testInlineIdentityAndCancelEdit`：账户邮箱关联更新与取消用户名。`P.testNoteClassificationPreservesRecordAndLongNotesAfterRelaunch`：资产类型更改返回详情并重启。`P.testPlatformManualColorSurvivesNoteEditAndRelaunch`：手动颜色 #FF9F0A、编辑备注、返回详情与重启仍保持颜色和备注。|`D.testNoteIsExcludedFromCostsAndExpiryAndClassificationRetainsIdentity` 保持 ID/备注/时间；Store 原子更新与重读测试作为数据支持。|邮箱/账户的有改动取消有 UI；平台有改动取消与资产有改动取消并未各自完整执行。资产测试的最后一次取消是未更改草稿。不要称“四类所有保存/取消分支均已 UI 通过”。|
|UI-03 长备注完整阅读；取消/返回/下滑一致草稿保护|`C.testAccountPlatformAndContactLongNotesRemainReadableAfterRelaunch` 补三类详情实际滚动及完整视口截图（下表）；`P.testNoteClassificationPreservesRecordAndLongNotesAfterRelaunch` 精确断言完整长备注 AX label、保留截图；`I.testSavedRecordSurvivesDiscardAndRelaunch`、`P.testIdentityEditReturnsToUpdatedDetailAndCancelPreservesSavedValue`、`P.testInlinePhoneDiscardLeavesNoRecordThenSavePersists` 执行取消与放弃确认。|`Atlas/Features/Shared/CaptureSupport.swift` 中编辑器草稿保护和备注视图是静态实现证据。既有SavedRecord方法追加键盘关闭后的真实下拉与左缘返回手势，并保存手势后截图。|**部分覆盖。** 长备注 AX 内容完整不等于视觉已读到最后一行；除已覆盖随手记外的下滑/返回、无改动退出以及不同嵌套层级的手势保护仍需人工验证；不能据源码关闭这些子条件。|
|UI-04 50+搜索/排序/状态筛选实时刷新，区分空库/无结果|`I.testCompactLayoutAndLargeText` 在 60 条合成资产上搜索 060；记录列表搜索精确一条；筛选已注销后无结果且零行；重置清空查询并恢复状态；按名称排序并断言前两条为001/002；保存新长名称记录后可搜索、重启仍在。`I.testFirstLaunchCanSkipWithoutRecords` 留空库截图。|`D.testSearchCachesStayWithinTwo512EntryLimitsAndClearOnDeleteAndImport` 断言删除/导入后缓存清空及新旧搜索结果正确。|实际 UI 覆盖上述一种状态、一种排序、60 条随手记；不同类型/不同状态组合、已打开过滤列表中跨 sheet 编辑引发即时增删排序、性能时间/内存没有专用断言。不得把60条测试描述为大量混合账户和资产的完整性能验收。|
|UI-05 无邮箱仍有关系；账户资产与扣款卡反向正确；删除无幽灵节点|`I.testNestedAccountDeletionUndoRemainsAvailable`：内联创建平台/账户/服务器且无联系方式；关系页精确统计计数；账户、平台、资产节点可达并能打开各详情；从资产进入账户后删除账户，资产账户链接消失；6秒后撤销仍可点，链接恢复，重启可进入原账户。`I.testDeleteUndoAndRelaunch`：删除随手记后搜索结果消失，撤销结果恢复且重启存在。|`G.testAccountAssetEdgeSurvivesSkippedVisualLayer` 断言无联系方式情况下直接账户—资产边；`G.testCardReverseTraversalFindsEveryPaymentWithoutDuplicates` 断言卡片反向查到每条付款且无重复；`G.testMissingTargetsAndCrossPlatformAccountDoNotCreateGhostEdges` 排除无效/跨平台边；`G.testRepeatedContactLinkProducesOneEdgeAndIsolatedNoteHasNone` 防重边；`R.testRelationshipCleanupAndUndo` 断言依赖平台不能删、删卡/邮箱解除关联、撤销恢复边。|卡片反向关系的视觉布局与点击未做 UI；删除后回关系图检查所有节点/连线无幽灵也未直接执行，现有 UI 只检查资产详情关系链接和搜索结果。上述图语义单元不能替代这两项界面观察。|
|UI-06 最小支持屏幕/最大字体，键盘不遮保存取消，截图可审阅|`I.testCompactLayoutAndLargeText` 设置 Accessibility XXXL，60条搜索/筛选/排序，并在键盘出现的长名称录入页断言保存、取消可点击；随后保存、重启查找；多个明确命名截图。系统标签栏收缩时通过真实点击展开后再切换。|没有单元测试能证明实际布局。执行设备/尺寸应从 Actions 当前 lane 的 simulator/environment 与 xcresult 取得，不能根据方法名推出真的跑了小屏。|当前 SHA 的 standard 与 compact lane 必须分别完成并查看各自真实截图。历史失败记录与每个SHA结果见PROGRESS；不能以standard设备截图代替compact，或用旧图证明新SHA。横屏、各详情/选择器、其他输入法仍待人工。|
|UI-07 减少动态/透明度、VoiceOver、44pt主要触控，保留风格|现有 UI 方法的 `isHittable` 证明被测场景中的控件可触达；没有显式启用 VoiceOver、Reduce Motion、Reduce Transparency 的方法，也没有全量44pt frame断言。|`Atlas/Design/Tokens.swift`、`Motion.swift`、`Features/Detail/SheetKit.swift` 以及各按钮 minHeight/AX label 的源码是实现证据；不能将其记为系统无障碍操作通过。|**主要需要人工。** 检查焦点顺序/读屏内容、系统开关后动画/材料实际行为、所有主要触控区大小、最大字号整体可读性及风格一致性。没有已运行的自动化证据覆盖此 ID 的全部要求。|
|UI-08 多节点删除首/中/末，不越界/误改|`I.testServerNodeDeletionPreservesRemainingPortsAndRelaunch`：添加三个不同 UUID/端口；删除中间项后首末值保持；改末项为10033，首项仍10001；删首再删末，控件数为0、节点计数为0；保存重启，再进入编辑仍为0；两张截图。|`D.testDuplicateNodeIDsNeverCommitAFileThatCannotReopen` 验证重复节点 UUID 不落盘；它不替代动态 Binding 界面操作。|当前用例覆盖三条节点的一个顺序、端口字段及最终空列表；协议/备注编辑与更多节点批量组合未逐一 UI 测。完整方法通过前不能只因后端校验已过而关闭。|
|UI-09 保存失败有错误，保留草稿，无虚假成功|`C.testPlatformLibraryFirstWriteFailureShowsErrorAndRetryPersistsAfterRelaunch` 补平台库实际失败/重试/重启（下表）；`F.testFirstSaveFailurePreservesDraftAndRetryPersistsAfterRelaunch`：首笔真实界面保存注入底层磁盘失败；显示“操作未完成”及指定错误；无“已保存，可以继续记录”；关错误后编辑器和原名称仍在、可重试；重试关闭编辑器；重启恰好一个结果，可打开详情；三张截图。|`R.testSaveFailureRollsBack`、`D.testAtomicAccountFailureRollsBackPlatformIdentityAndAccountAcrossRestart`、`D.testAtomicAssetFailureLeavesNoNewRelationshipRecords`、`D.testOversizedMutationRollsBackAndNormalLedgerReopens` 验证失败回滚、字节不变/重读与大小边界。|UI 用例直接覆盖随手记普通保存故障；保存并继续、已有记录编辑/删除/撤销、复合账户编辑的可见错误未分别 UI 执行。没有直接断言“成功勾选”的AX节点，已断言草稿仍在和指定成功文案不出现。|
|UI-10 50+联系方式无点阵横溢，可快速选；缓存有界|`P.testSixtyContactsRemainSelectableWithoutOverflow`：seed60邮箱，用查找卡片搜索060，选择后目标UUID卡片标“当前卡片”、位置值60/60；位置组件横向范围及当前卡片四边均位于屏幕内；普通button.tap后断言专属“Seed Contact 060”详情导航栏及邮箱；重启查找仍返回相同UUID；卡包截图。|`D.testSearchCachesStayWithinTwo512EntryLimitsAndClearOnDeleteAndImport`：两个512-entry缓存共1024容量；填到1300组每步不超上限；删除与导入清空；输入长度截断规则与搜索正确。|UI 几何断言覆盖当前第60卡和位置组件，不能证明所有卡片/标签无横向溢出；seed全部为邮箱，手机号卡包、混合种类、最大字号、滑动到其他卡片和选择耗时没有专用断言。需截图审阅与人工补充。|

## 全部 26 个 UI 方法的定位检查

上面的核心映射与下面的补充映射合计包含当前全部 26 个 UI 方法，不存在把单元方法计入 UI 总数的情况。`P.testMaskedSearchAndRelationshipLabelsHidePrivateIdentifiers` 主要对应 **SEC-05**，不属于 CAP/UI 标题里的独立条目，但与 UI-05 同一关系页有关：先在未打码状态断言邮箱和用户名存在；重启打开打码后，搜索结果显示预期掩码、页面 StaticText/Button 标签不含原值；进入关系页同样无原值并断言账户节点掩码。它只覆盖搜索与关系页及这两种字段；统计、资产详情及关联选择器的追加覆盖见下表；其他选择器、备注复制、系统剪贴板到期仍须各自安全测试/人工证据。该方法的每次执行结果必须从对应提交的 CI 核验。


### P6 对原验收缺口的直接补足

新增方法没有替换或删除原 18 个 UI 方法；执行前仍为未验证。`--atlas-test-completeness-fixture` 只在 DEBUG 隔离会话首次 reset 时写入已知 ID、空标签联系方式和多段备注；重启不会再次写入。这类 fixture 证明读取/显示路径，不冒充编辑器创建操作。新增凭据用例从空库通过实际表单创建，不使用该 fixture。

|方法|原固定标准及直接断言|剩余边界|
|---|---|---|
|`C.testPlatformLibraryFirstWriteFailureShowsErrorAndRetryPersistsAfterRelaunch`|UI-09/UX-014：记录→平台→平台库，首次Google预置写失败，真实错误可见；失败后仍可添加且无已添加状态；重试才变为禁用的已添加；重启搜索恰好一平台并进入详情。两张截图。|故障来自限定的首次写入注入，不代表实际磁盘损坏；其他平台库创建/编辑故障路径没有逐条UI覆盖。|
|`C.testAccountPlatformAndContactLongNotesRemainReadableAfterRelaunch`|UI-03/UX-004：合成账户、平台、空标签邮箱在同会话无reset重启后，分别按固定UUID进入详情；完整8行AX内容相等，实际滚动使整段及其下复制控件位于可见视口；三张末行截图。|需看原始截图确认末行实际渲染；测试不证明这三类编辑器输入/保存长备注，也不证明任意长度文本可一次放入屏幕。|
|`V.testMaskedOverviewShowsUnlabelledEmailAndPhoneWithoutRawValues`|SEC-05/UX-011：冷启动卡包邮箱卡片显示遮罩；真实关系→概览，无标签邮箱/手机号可见且保留各一个关联账户计数；label/value不含合成原值，保留统计截图。|固定两种联系方式和此界面，未遍历所有系统读屏状态或任意备注；自由备注不承诺自动识别打码。|
|`V.testMaskedAssetDetailsAndAccountMenusHidePrivateIdentifiers`|SEC-05/UX-011：固定UUID服务器/订阅详情账户行、编辑当前账户值及展开菜单选项均显示遮罩，无原标识；选择同一账户取消不产生脏草稿，账户行与UUID保持；订阅扣款卡名称仍在。两张截图。|不覆盖所有选择器/详情组合，不访问凭据认证，也不是扣款卡反向关系图的视觉测试。|
|`E.testNewCredentialSurvivesPlatformLoginAndVaultChangesAfterRelaunch`|CAP-07/SEC-05/UX-017：真实新建Google账户，默认登录仍为密码；输入合成密码后改平台、Apple登录、1Password，非空SecureField遮罩保持；保存重启，平台/方式/位置及密码查看/复制入口存在。|只证明没有自动清空及非空落盘，不能凭遮罩证明明文完全相同；已存密码再次编辑需要实际设备认证，仍待真机。|
|`E.testNewCredentialClearCancellationAndConfirmedSaveAfterRelaunch`|SEC-05/UX-017：新建会话中取消原生清除确认保留遮罩，再明确确认后外部保存位置的密码框消失；保存重启保留账户与1Password且无密码查看/复制入口。|不是已保存且受保护账户的清除/取消编辑测试；没有加入认证绕过。|


## SUP-01：随手记的本地类型建议

这组覆盖追加用户原补充需求，没有替换原手动分类用例或任何固定标准。`AssetKindSuggestion` 只返回可选类型；`EntityEditor` 仅在随手记草稿显示同一个建议按钮，接受后改草稿，正常保存才提交。

|实际方法|直接断言|覆盖边界|
|---|---|---|
|`A.testExplicitAssetKindWordsAreConservative`|中文明确类型词及英文单词边界匹配卡片、服务器、订阅、域名；显卡、SIM卡、serverless等不猜|有限规则，不承诺任意自然语言分类|
|`A.testDomainsAndHTTPURLsUseValidatedHosts`|ASCII/Punycode域名、HTTP(S)主机；路径/查询中的类型词与@不覆盖主机；损坏标签不猜|只验证格式，无DNS、注册或所有权查询；不支持原始Unicode地址|
|`A.testIPv4AndMalformedAddressesDoNotFallBackToKeywords`|严格四段IPv4；非法数字、userinfo、端口、百分号、控制字符、其他协议和IPv6不回退成关键词建议|不是网络连通性、IPv6或完整URL解析器验收|
|`A.testConflictingTypeWordsProduceNoSuggestion`|不同类型线索冲突返回空，同类重复线索仍可建议|明确HTTP(S)地址以主机优先，详见规范|
|`A.testContactsBrandsNumbersAndLocalFilesRemainUnclassified`|邮箱、数字、模糊品牌、常见文件后缀及路径不猜|有限文件后缀名单并非所有文件格式|
|`A.testUTF8InputLimitRejectsWholeInputWithoutTruncating`|原输入256字节ASCII/中文/emoji边界；257字节、超长输入和控制字符不猜；不截断后强猜|限制建议计算，不限制用户正常手动录入与保存|
|`Q.testDomainSuggestionCanBeIgnoredRevertedAndSavedAfterRelaunch`|出现建议时仍是随手记；忽略后普通保存为随手记；编辑接受域名、改回、再接受，名称和两行备注保持；保存、重启后同UUID为域名，完整备注仍相同；两张截图|属于未分类记录的建议路径；原手动分类长备注方法继续保留|
|`Q.testOtherAssetSuggestionsCanBeRevertedAndDiscardedWithoutRecords`|银行卡、VPS、订阅建议逐一真实接受和改回；名称保持；明确取消并重启后该前缀零记录；一张截图|这三类验证草稿可逆及取消不落库，保存后的类型行为由既有资产保存与分类测试支持，不能称三类都新增了独立保存重启UI|

原94项标准方法全部保留，追加6单元+2UI成为102项；compact原方法仍独立执行。建议截图新增3张，TEST-011扣款卡可见性另增1张，原38张及compact5张保留，总计42+5张。所有执行结果必须属于同一准确提交；本节源码映射不代表已经运行。

TEST-010的共享驱动用于受影响的凭据和新增建议用例：完整可见视口检查、实际滚动和点击、键盘出现后输入。TEST-011使订阅扣款卡以当前详情中的稳定值标识验收名称及完整可见区域；服务器/订阅后续菜单与隐私断言保持。真实层级与运行结果仍以本提交xcresult和截图为准。

## DATA：数据、迁移与恢复

### DATA-01 — 新增、编辑、删除、撤销与磁盘一致；失败回滚

当前对应测试：

- `AtlasRegressionTests.testFreshLedgerAndDistinctIdentities`：首次空库；两个联系方式各自保存；重复 UUID 拒绝；重新创建 Store 后两个 ID 保留；密文不含合成邮箱原文。
- `AtlasRegressionTests.testSaveFailureRollsBack`：把存储目录换成普通文件后，保存返回 false，内存只保留原平台，暴露 storageError。
- `AtlasDataTests.testAtomicAccountFailureRollsBackPlatformIdentityAndAccountAcrossRestart`、`testAtomicAssetFailureLeavesNoNewRelationshipRecords`：写失败后内存无部分记录、当前库密文字节不变；重试成功后重读合法关联。
- `AtlasRegressionTests.testExportDoesNotClaimSuccessAndImportRecovery`：导出不更新成功时间；导入后撤销恢复导入前记录与固定 `lastBackup`；磁盘重读确认两者。
- `AtlasInteractionTests.testDeleteUndoAndRelaunch`、`testNestedAccountDeletionUndoRemainsAvailable`、`testConsecutiveAccountsAndAssetsPersistAfterRelaunch`：真实编辑器录入、删除、撤销及终止/重新启动后的查找。
- `AtlasProgressiveInteractionTests.testIdentityEditReturnsToUpdatedDetailAndCancelPreservesSavedValue`、`testPlatformManualColorSurvivesNoteEditAndRelaunch`：编辑后更新详情、放弃第二次编辑、颜色/备注及记录 ID 跨重启保持。
- `AtlasFailureInteractionTests.testFirstSaveFailurePreservesDraftAndRetryPersistsAfterRelaunch`：首次 live vault 写故障时错误可见，保存输入和编辑器保留，没有成功文案；重试后重启恰好一条记录。

证据边界：尚无对每一种“编辑/删除/撤销”分别注入磁盘失败的 UI 矩阵；目前以共享提交逻辑的故障测试和各正常交互路径组合覆盖。`lastBackup` 的撤销断言属于本项；不要与审计台账 DATA-009 的编号或本验收表 DATA-09 费用统计混淆。

### DATA-02 — 复合保存原子性

当前对应测试：

- `AtlasDataTests.testAtomicAccountFailureRollsBackPlatformIdentityAndAccountAcrossRestart`：平台、联系方式、账户复合提交失败无任何部分记录，旧密文不变，重开依然空；重试后账户绑定正确联系 ID 和平台。
- `AtlasDataTests.testAtomicAssetFailureLeavesNoNewRelationshipRecords`：新平台、新账户和服务器资产一起失败/成功；成功重读账户与平台关系。
- `AtlasInteractionTests.testInlineIdentityAndCancelEdit`：实际内联添加邮箱、保存、取消后续修改、重启。
- `AtlasProgressiveInteractionTests.testInlinePhoneDiscardLeavesNoRecordThenSavePersists`：手机只加入草稿后放弃，重启无联系方式或账户搜索结果；再次加入并保存后两类结果各一条。

证据边界：上述 UI 使用 DEBUG 隔离账本；系统强杀发生在单次原子写过程中的电源中断未做真机测试。Store 复合保存失败的磁盘与内存断言是直接测试，不是仅检查返回值。

### DATA-03 — v1、v2、历史格式迁移信息保留

当前对应测试：

- `AtlasDataTests.testRealNativeV1LinkedFixturePreservesIDsDatesNotesAndDivergentMetadata`：按历史 v1 LinkedApp schema 构造合成 fixture；两个同域名/同用户名但不同元数据的历史账户均保留，原 ID、时间、备注及平台名称、分类、色值可检查，重复解码生成稳定关联 ID。
- `AtlasDataTests.testConflictingNativeV1AccountIDRejectsWithoutChangingCurrentVault`：同历史账户 ID 含冲突内容时拒绝导入，当前密文不变。
- `AtlasDataTests.testEncryptedV2UpgradePersistsV3ImmediatelyWithoutAnyEdit`：已加密 v2 加载后立即落盘 v3，账户及 secret 保留；升级原件与旧密文字节完全一致；重开不再改写。
- `AtlasDataTests.testWebShortIDsAndDivergentPlatformMetadataMigrateStablyWithoutAccountMerge`：历史 Web 短 ID 稳定映射；两个账户不合并，联系方式、原时间、备注和不同平台信息保留。
- `AtlasRegressionTests.testLegacyMigrationEncryptsAndPreservesRecords`：旧明文文件路径迁移到加密库，合成 secret 保留，成功后旧明文移除，新密文不含 secret 原文。

证据边界：均为合成 fixture，不能声称已经恢复用户自己的历史导出文件。最后一项主要证明旧明文存储路径的加密迁移，其 fixture 是当前 Archive 编码，不能单独证明所有历史 schema。真实历史资料需先保留原文件，再进行副本恢复核对。

### DATA-04 — 非法输入拒绝、关系修复保留资料

当前对应测试：

- `AtlasRegressionTests.testInvalidArchiveRejectedWithoutMutation`：空对象、缺关键字段、未知版本及重复平台主键拒绝；前三种逐次比较原密文字节。
- `AtlasDataTests.testUnknownNativeFieldsAtEveryNestedSchemaBoundaryRejectWithoutOverwrite`：根、联系方式、skin、颜色 stop、LinkedApp、平台、账户、资产、节点九层未知字段均拒绝，原密文及原记录保留。
- `AtlasDataTests.testUnknownLegacyFieldsRejectAndLeaveOriginalCiphertextUnchanged`、`testMalformedLegacyTimeAndOrderCannotDriveDeletion`：历史根/联系方式/账户未知字段、非法更新时间/排序数据拒绝，不受删除墓碑影响而丢记录。
- `AtlasDataTests.testDuplicateNodeIDsNeverCommitAFileThatCannotReopen`、`testExtremeDatesRejectAtWriteAndImportAndYieldNoExpiryState`：重复节点及超范围日期在保存/导入前拒绝，现库保持可重开。
- `AtlasDataTests.testDanglingRelationshipsRepairWithoutDroppingActualRecords`：缺失平台生成恢复占位，非法联系/扣款卡引用清除，资产账户平台关系修复；真实账户/资产 ID 保留，migrationNotice 非空，重开一致。
- `AtlasRegressionTests.testPortableEncryptionAndWrongPassword`：便携信封错误密码与密文篡改解密抛错。

证据边界：尚无逐项 UI 展示全部坏信封错误的用例；解密失败与 Store 不写入由分层测试、静态流程共同支持。migrationNotice 测试检查非空，不等于实际用户已看到所有迁移说明。

### DATA-05 — 超限写入、读取边界

当前对应测试：

- `AtlasDataTests.testOversizedMutationRollsBackAndNormalLedgerReopens`：备注超过 `ArchivePolicy.maxBytes + 1` 保存失败，无新增资产，当前密文精确不变；随后实际调用 `exportData()` 并解码，四类记录均等于失败前磁盘账本，导出不改密文，原账本仍可重开。
- `AtlasSecurityTests.testStorageBoundsRejectBeforeChangingCurrentVault`：VaultStorage 超限写拒绝；旧明文读出一致；物理密文超过允许体积时读拒绝。
- `AtlasSecurityTests.testBackupReaderRejectsOversizedFiles`：便携文件超过 `PortableBackup.maxBytes`（36 MiB）在文件读取入口被拒绝。
- `AtlasFailureInteractionTests.testFirstSaveFailurePreservesDraftAndRetryPersistsAfterRelaunch`：共享保存失败 UI 不报成功、不关闭草稿、可重试；其注入的是合成磁盘错误，不是实际 25 MiB 超限。

证据边界：无“在 UI 粘入超过 25 MiB → 拒绝 → 从同页面导出原账本”的完整交互测试；原库可读、可导出且记录完整已有直接单元断言，需以包含这些断言的提交执行结果为准。

### DATA-06 — 删除解除关联与撤销恢复

当前对应测试：

- `AtlasRegressionTests.testRelationshipCleanupAndUndo`：重复/不存在联系 ID 规范化；有账户/资产的平台拒绝删除；删除扣款卡清除卡关联、撤销恢复；移动账户平台解除不再匹配的资产账户关联；删除联系方式清除账户关联、撤销恢复。
- `AtlasInteractionTests.testNestedAccountDeletionUndoRemainsAvailable`：资产详情进入嵌套账户详情、删除账户，回到底层详情后账户关联消失；超过旧的五秒隐藏时限仍可撤销；关系恢复并跨重启保留。
- `AtlasRelationshipTests.testAccountAssetEdgeSurvivesSkippedVisualLayer`、`testCardReverseTraversalFindsEveryPaymentWithoutDuplicates`、`testMissingTargetsAndCrossPlatformAccountDoNotCreateGhostEdges`、`testRepeatedContactLinkProducesOneEdgeAndIsolatedNoteHasNone`：图的账户—资产、扣款卡反向邻居、去重、非法引用与孤立随手记规则。

证据边界：图单元测试检查边集合，不是逐个图控件的真实点击；联系方式/银行卡删除的 UI 逐入口覆盖仍不完整。账户嵌套删除与撤销由专门 UI 方法覆盖，执行结果待当前 SHA。

### DATA-07 — 跨重启本机恢复与故障不破坏副本

当前对应测试：

- `AtlasSecurityTests.testStoreRecoverySurvivesRelaunchAndCanRestoreBothDirections`：保存 A → 导入 B → 新建 Store → `hasRecovery`/精确恢复摘要 → 恢复 A → 从磁盘再读 A；再次恢复拿回 B；四类记录、secret、关系及 lastBackup 全值比较。
- `AtlasSecurityTests.testStoreRecoveryWriteFailureKeepsMemoryDiskAndRecoveryUnchanged`：恢复写入抛磁盘不足后，当前 Store 保持 B、错误非空、当前密文/固定恢复密文/可读恢复内容不变，重开仍 B 且原恢复摘要可用。
- `AtlasSecurityTests.testRecoveryFailurePreservesLiveAndExistingRecovery`：底层替换 live 失败时 live 与旧 recovery 精确字节不变。
- `AtlasSecurityTests.testCommittedRecoveryJournalSurvivesPublicationFailureAndRelaunch`：live 已提交、固定恢复副本发布失败时，journal 能选中正确候选；新建 storage 仍读到正确旧账本；下一次正常保存发布 journal 后仍保留恢复内容，并清除 journal。

证据边界：覆盖主要提交前失败与提交后恢复发布失败、Store 跨重开接口；没有实际进程强杀覆盖每个文件操作边界。此前 Python 状态模型不是 Swift 崩溃注入证据。用户手动删除/损坏 journal 或候选文件后的自动修复未声称受支持。真实本机恢复按钮见 BACKUP-06，不能以这些接口测试代替 UI。

### DATA-08 — 升级原件、损坏库、密钥缺失

当前对应测试：

- `AtlasSecurityTests.testUpgradeCheckpointPreservesExactOldFormatAndIsImmutable`：旧明文加密形成升级原件，解密等于旧字节；写新库后再次调用不会覆盖原件。
- `AtlasDataTests.testEncryptedV2UpgradePersistsV3ImmediatelyWithoutAnyEdit`：旧 v2 加密文件原样保留，当前磁盘 version 确为 3。
- `AtlasRegressionTests.testCorruptOriginalIsNotOverwritten`：坏库阻止普通保存，原坏字节保留；显式导入恢复成功后仍在 preserved 文件找到原坏字节。
- `AtlasSecurityTests.testMissingUnavailableAndMalformedKeysNeverReplaceExistingVault`：缺失、暂不可访问、31 字节错误长度时读写均拒绝，不生成新 key，既有密文字节不变。

证据边界：未运行历史版本 App 去打开新 v3 文件；当前有版本显式断言及旧格式副本策略。真实 Keychain entitlement、锁屏 Data Protection、换 Team、重新安装仍需真机。固定升级原件保留测试不等于已制作任意旧版本可直接安装的回滚安装包。

### DATA-09 — 多币种费用和不完整记录排除

当前对应测试：

- `AtlasDataTests.testMonthlyCostsExcludeIncompleteAndInactiveRecordsAndConvertWithinEachCurrency`：服务器、卡片、域名、订阅费用；年/季/月换算；USD=29.5、EUR=20、CNY=100；不同币种不相加成无单位总数；空/零金额、未知周期、一次性、closed/idle/frozen、note 不产生对应币种总额；重开总计一致。
- `AtlasRegressionTests.testCurrencyAndOneTimeCost`：年 USD、季 CNY 各 10/月；一次性和停用排除。
- `AtlasDataTests.testNoteIsExcludedFromCostsAndExpiryAndClassificationRetainsIdentity`：随手记即使带金额/到期字段也不进入费用/提醒；改为订阅后按原 ID/时间/备注参与正常统计。
- `AtlasRegressionTests.testInputValidation`：合法十进制金额可用；负数、科学计数法超大金额拒绝。

证据边界：非法金额目前由输入验证单元而非“强行注入非法值后费用总计不变”的同一端到端用例证明；费用界面币种展示没有专门截图断言。本项没有汇率换算承诺。

## SEC：安全

### SEC-01 — 敏感动作拒绝/取消不执行

当前对应测试：`AtlasSecurityTests.testSensitiveOperationsDeniedOrCancelled`。对完整备份、CSV、自动备份配置、关闭自动备份、覆盖恢复、本机恢复、查看密码七个合成 reason，认证返回取消/失败时，许可不产生、effects=0、请求数准确、失败信息非空。

证据边界：这是 `SensitiveActionAuthorizer` 的**策略单元测试**；reason 字符串不构成各实际按钮已经被操作或逐按钮闭环已经验证。当前无实际 Face ID/设备密码拒绝、取消的 UI 自动化。`Backup.swift`/SecretRow 入口的 permit 检查经过源码复核；每个真实敏感入口、密码回退、无设备密码场景仍需真机验收。

### SEC-02 — 生命周期使在途操作失效、密码隐藏、遮罩

当前对应测试：

- `AtlasSecurityTests.testSensitivePermitInvalidatedInFlightAndAfterAuthorization`：暂停认证后 invalidate，即使返回 authorized 也不给旧许可；已发许可失效；新一轮可重新取得许可。
- `AtlasSecurityTests.testBackgroundStateRefusesAuthorization`：前台判断为 false 时不调用认证，不发许可。
- `AtlasSecurityTests.testDisableInvalidatesInFlightBackupBeforeWrite`：加密暂停时关闭自动备份，释放后 writer 次数为 0，配置关闭且没有成功时间。

证据边界：没有自动化操作系统 active→inactive→background 的完整 UI 测试；SecretRow 自动隐藏、AppLock 每会话一次自动验证、所有 sheet 的任务切换器遮罩为源码复核和待真机项目。测试 foreground closure 不等同系统 LA 弹窗实际生命周期。后台任务延长也不等于 iOS 保证备份完成。

### SEC-03 — 本机剪贴板、有效期、不清除后续内容

当前对应测试：`AtlasSecurityTests.testPrivateClipboardIsLocalAndExpiringWithoutLaterClear`。注入 writer 断言 `public.utf8-plain-text`、`.localOnly=true`、`.expirationDate=now+60s`；请求 10000s 被封顶为 60s；连续两次复制分别一次写入，第二次内容正确。

证据边界：测试不读写真实全局 UIPasteboard，也没有等待系统到期；不含自动操作系统通用剪贴板的验证。源码无延时清空任务，因此不会主动删除随后复制的内容；系统到期、跨 App 复制、Universal Clipboard 不传播仍需真机验证。各私密复制入口是否调用 helper 依靠源码复核，不能声称每个复制按钮已实际点击。

### SEC-04 — Keychain 三类故障安全失败

当前对应测试：`AtlasSecurityTests.testMissingUnavailableAndMalformedKeysNeverReplaceExistingVault`。分别注入 `errSecItemNotFound`、`errSecInteractionNotAllowed`、success+31字节材料；读/写抛错，keychainAdd 次数 0，原 vault 密文不变。

证据边界：只覆盖注入的 Keychain 返回值；真实设备受锁屏、重签、Team/AppID prefix、卸载重装影响的可达性必须根据用户签名材料和实机核验。没有把模拟测试密钥等同于证书兼容。

### SEC-05 — 私密打码与密码不进入搜索/日志

当前对应测试：

- `AtlasProgressiveInteractionTests.testMaskedSearchAndRelationshipLabelsHidePrivateIdentifiers`：真实 UI 新增邮箱和关联账户，按自动生成标签定位实际关联Toggle并检查0→1；未打码能见原邮箱/用户名；带打码参数重启后搜索结果包含预期遮罩，静态文本/按钮不包含原值；关系页账户标签也遮罩且原值不暴露。
- `AtlasPrivacyCoverageTests.testMaskedOverviewShowsUnlabelledEmailAndPhoneWithoutRawValues` 与 `testMaskedAssetDetailsAndAccountMenusHidePrivateIdentifiers`：补冷启动卡包、无标签联系方式统计及服务器/订阅账户详情和菜单实际显示；具体断言与边界见P6表。
- `AtlasCredentialEditingTests` 两个方法：新建会话内切换选项不清空及明确清除后的落盘状态；不读取已存密码明文，不绕过编辑认证。
- `AtlasDataTests.testSearchCachesStayWithinTwo512EntryLimitsAndClearOnDeleteAndImport`：两类缓存各最多 512 条，删除/导入清空，旧记录不再搜索到；长文本归一化限长。此项只辅助说明搜索数据生命周期，不证明全部打码或密码排除。
- `AtlasDataTests.testEncryptedV2UpgradePersistsV3ImmediatelyWithoutAnyEdit`：升级后及磁盘重开后，以唯一合成密码搜索均无四类结果；CSV 包含账户用户名但不包含密码；完整便携加密备份解密后仍保留平台、账户与密码，密文不含密码原文。

证据边界：UI方法覆盖搜索、关系、指定统计、资产详情和账户选择场景，仍未自动遍历全部详情、所有关联选择器及VoiceOver全部文本。已保存密码不进入搜索与CSV有直接单元断言；没有捕获全部运行日志并验证无密码的自动化断言，无 secret 日志仍结合源码复核。不能由这些特定场景的遮罩用例推广成所有页面真机验收通过。

## BACKUP：便携加密、自动备份与恢复交互

### BACKUP-01 — 加密导出和跨密钥恢复

当前对应测试：

- `AtlasRegressionTests.testPortableEncryptionAndWrongPassword`：便携加密标识可识别，信封不含原文，正确密码解密精确相等。
- `AtlasSecurityTests.testPortablePasswordBoundariesAndCrossDeviceRecovery`：两个临时目录分别用独立随机 vault key；从第一个库读出 → 密码加密 → 第二个新 key 库保存解密内容，读回字节一致；错误密码不改变第二个库密文。
- `AtlasSecurityTests.testStoreRecoverySurvivesRelaunchAndCanRestoreBothDirections`：完整合成 Archive 的 Store 导入/恢复另有四类资料比较，但这是本机恢复测试，不能当作便携文件 UI 操作。

证据边界：新 key 目录是“设备密钥变更”模拟，不是两个真实签名设备；没有用文件选择器完成完整导出→另一设备导入的 UI 自动化。跨设备/iCloud 下载后的密码恢复必须真机验收。

### BACKUP-02 — 错误备份/恢复失败不破坏原库、不报成功

当前对应测试：

- `AtlasRegressionTests.testPortableEncryptionAndWrongPassword`：错误密码与翻转密文字节抛错。
- `AtlasSecurityTests.testPortablePasswordBoundariesAndCrossDeviceRecovery`：错误密码不改已有目标 vault 密文。
- `AtlasSecurityTests.testBackupReaderRejectsOversizedFiles`、`testStorageBoundsRejectBeforeChangingCurrentVault`：文件及明文读写体积边界拒绝。
- `AtlasRegressionTests.testInvalidArchiveRejectedWithoutMutation`、`AtlasDataTests.testUnknownNativeFieldsAtEveryNestedSchemaBoundaryRejectWithoutOverwrite`：错误 schema/version 与未知字段不写现库。
- `AtlasSecurityTests.testStoreRecoveryWriteFailureKeepsMemoryDiskAndRecoveryUnchanged`、`testRecoveryFailurePreservesLiveAndExistingRecovery`：恢复提交失败保持当前数据和可读旧副本。
- `AtlasSecurityTests.testAutomaticBackupFailureDoesNotClaimSuccess`：writer 第一次成功后下一次抛权限错误，lastSuccess 保留原值，status 含“备份失败”，busy 结束。
- `AtlasRegressionTests.testExportDoesNotClaimSuccessAndImportRecovery`：仅生成导出数据不自动标成功时间。

证据边界：这是多层组合证据；尚无真实文件选择器中逐个错误备份的 UI 操作、完整损坏信封字段组合的穷举测试。普通编辑器失败 UI-09 不能替代恢复 UI。

### BACKUP-03 — 密码规则一致

当前对应测试：

- `AtlasSecurityTests.testPortablePasswordBoundariesAndCrossDeviceRecovery`：短密码报错，1024 ASCII 字节可用/1025拒绝，256个四字节emoji可用/257拒绝；seal 对超UTF8界限抛错。
- `AtlasSecurityTests.testInvalidAutomaticBackupPasswordNeverUpdatesConfiguration`：超限密码 configure 抛错，未存密码、未开启配置。

源码补充：密码表单禁用条件、提交验证、配置与 PortableBackup 的 KDF 入口复用 `passwordIssue`/`validatePassword`。

证据边界：没有直接操作密码表单的界限 UI 测试；10字符最小边界的 9/10 精确组合未单独枚举（已有短字符串拒绝及正常长密码成功）。恢复旧备份不强制新密码长度下限的兼容策略不得被误写成界限不一致。

### BACKUP-04 — 文件提供器错误、成功状态与上传区分

当前对应测试：`AtlasSecurityTests.testAutomaticBackupFailureDoesNotClaimSuccess` 通过 fake writer 抛 `fileWriteNoPermission`，检查可发布状态错误、保留上次成功、busy复位；`testAutomaticBackupCoalescesAndRecognizesRestartedSnapshot` 检查首次成功 status 包含“已写入”。

证据边界：这不是实际 iCloud 上传测试，未模拟真实 bookmark 撤权/陈旧、目录移动、File Provider 离线及重新上线；Settings 对 published status 的可见性没有专门 UI 断言。“写入所选目录”不证明远端上传完成。上述真实提供器场景仍需真机与获授权的用户目录验证。

### BACKUP-05 — 自动备份合并、代际取消、空库

当前对应测试：

- `AtlasSecurityTests.testAutomaticBackupCoalescesAndRecognizesRestartedSnapshot`：合法空 Archive 可立即备份；首次恰好一次写入；两个连续编辑的 nextAttempt 合并到固定 time+300；撤销回已成功快照取消待写；新 CloudBackup 对同快照不再排队，重启时新内容仍排队。
- `AtlasSecurityTests.testDisableInvalidatesInFlightBackupBeforeWrite`：加密中关闭后 generation 失效，写入次数为 0，enabled=false，lastSuccess=nil，status=“尚未开启”。

证据边界：封装服务使用 fake seal/writer 与固定时钟，不验证云服务传输；配置“更换目录/密码”的在途代际变更没有单独用例（已有关闭路径）；系统后台挂起、重签导致 Keychain 密码失效、真实最终 provider 写入阶段取消都需真机/运行证据。没有承诺定时精确后台执行或双向同步。

### BACKUP-06 — 恢复入口、摘要和确认

当前直接 UI 自动化：**无**。当前相关但不能替代 UI 的测试为 `AtlasSecurityTests.testStoreRecoverySurvivesRelaunchAndCanRestoreBothDirections`，其中精确检查本机 `recoverySummary()` 及恢复操作。

源码复核：Settings 分别提供“导入备份”和本机恢复入口；便携导入 decode 后形成联系方式/平台/账户/资产数量摘要和迁移说明，先确认，再认证 permit，再调用 Store.importData；本机恢复先取恢复摘要，确认与认证后调用 restorePreviousVersion。页面文字区分本机误导入回退与换设备便携备份，并明确不做实时双向同步。

证据边界：真实文件选择器、密码输入、摘要显示、取消/确认、认证拒绝后未覆盖、成功返回刷新均仍需 UI/真机链路验收。不得把 Store 恢复单元通过写成本项已通过。

## 源文件索引与使用方式

- `Tests/Unit/AtlasRegressionTests.swift`
- `Tests/Unit/AtlasDataTests.swift`
- `Tests/Unit/AtlasRelationshipTests.swift`
- `Tests/Unit/AtlasSecurityTests.swift`
- `Tests/Unit/AtlasReminderTests.swift`
- `Tests/UI/AtlasInteractionTests.swift`
- `Tests/UI/AtlasProgressiveInteractionTests.swift`
- `Tests/UI/AtlasFailureInteractionTests.swift`
- `Tests/UI/AtlasCompletionInteractionTests.swift`
- `Tests/UI/AtlasPrivacyCoverageTests.swift`
- `Tests/UI/AtlasCredentialEditingTests.swift`
- 判定规范：`ACCEPTANCE.md`；接口静态复核：`Atlas/Models/Store.swift`、`Atlas/Supports/{Backup,VaultStorage,PortableBackup,CloudBackup,SensitiveActionAuthorizer,SecureClipboard,AppLock}.swift` 及相关详情视图。

本 SHA 实际执行的方法、结果及对应日志、xcresult、截图统一记录在 PROGRESS 与 Actions 工件；保留以上缺口与待真机标签。不能仅因为固定方法存在、编译成功或旧 SHA 曾通过就关闭整项验收。

## 固定断言逐项映射

### PLAN-01

**固定断言：** 六份文档先于任何业务源码修改提交；基线与远端核对；main / 旧测试 SHA 不变。

**实际证据：** `git show 9691c07eb1bd33971aec00ac6b0ea8da4aa7b78f` 只包含六份工程文档及三份基线审计文档，无业务源码。`git log --reverse 41676d4..HEAD` 的顺序为计划提交 `9691c07` → 首次业务实现 `76b1e24` → CI `77e04f7` → 编译修正 `db94bf7` → `0c9e8a1`（本次覆盖复审快照；后续提交见 PROGRESS）。`PROGRESS.md:9–16,39–44` 记录基线、原分支 SHA 与交叉审查。

**边界：** 本报告可确认 Git 中计划先于业务修改；最终远端分支不变须在交付时重新只读核对。预期 `main=aa3a4c8d45ecbe1f65e3c5204bd10492697d29f6`、`test/atlas-quality=41676d4e4697b58180106887d1355cdc79e8a53c`。本报告未用本地仅有的大迭代分支引用冒充最终远端核对。

### NOTIF-01

**固定断言：** 日期边界、今日 / 未来 / 过期、时区使用固定时钟测试。

**具体用例：** `AtlasReminderTests/testThreeDayReminderUsesLocalTenInMorning`、`testTodayAndWithinThreeDaysUseOneSoonReminder`、`testPastDisabledInactiveNoteMissingAndInvalidDatesExcluded`、`testTimeZoneAndDaylightSavingUseCalendarDays`、`testSchedulerPreservesNonGregorianCalendarInTrigger`（`Tests/Unit/AtlasReminderTests.swift:39–87,301–312`）。固定时钟覆盖当地三天前 10 点、已进入提醒窗口后的单次延后、过期 / 无日期 / 关闭 / note 排除、NaN / Infinity / 极端日期、上海与 UTC 日期差异、夏令时、非公历触发器。

**源码：** `Atlas/Supports/Notifications.swift` 的 `ReminderPlanner` 接收 `now` 和 `Calendar`，scheduler 注入时钟与日历；不依赖测试执行时的真实日期。

**状态与边界：** 以下是测试覆盖边界，执行结果见 PROGRESS。它们验证规则和通知请求构造，不证明设备系统会在预定时刻递送。真机跨时区、系统日历、休眠 / 重启及通知呈现保留在 `docs/DEVICE_ACCEPTANCE.md:74`。

### NOTIF-02

**固定断言：** 一次到期事件反复前台不重复安排；更改日期 / 状态 / 删除取消旧请求。

**具体用例：** `AtlasReminderTests/testForegroundRefreshDoesNotMoveOrRepeatAcceptedEvent`、`testChangingDateCreatesNewEventAndPrunesOldHistory`、`testHistoryRetainsMoreThan2048CurrentHandledEvents`、`testTemporarilyDisabledHandledEventDoesNotRepeatOnReenable`、`testSchedulerRepeatedForegroundDoesNotAddAgain`、`testSchedulerDateChangeAndDisableCancelOldRequests`、`testInFlightAcceptedAddIsRemovedAfterDeletion`（`:89–132,203–221,262–299`）。活动状态排除另由 `testPastDisabledInactiveNoteMissingAndInvalidDatesExcluded` 覆盖。

**源码：** `Notifications.swift:27–53,121–140,173–214`；事件标识由资产 ID 与到期日期确定，接受记录写入 UserDefaults；取消旧任务后等其结束，再执行新快照；当前有效记录的历史不以 2,048 条截断。`RootView.swift:78–108` 在前台、资产变更与日期变化时请求刷新。

**状态与边界：** 以下是测试覆盖边界，执行结果见 PROGRESS。模拟注入的 pending request 列表可证明去重 / 删除竞态，不等于实际 UNUserNotificationCenter 回调、系统杀进程后行为或真实前后台操作已验收。系统层去重与取消仍需真机。

### NOTIF-03

**固定断言：** 仅在系统 add 成功后记录安排；拒绝 / 失败 / 取消不标为已通知。

**具体用例：** `AtlasReminderTests/testFailedAddDoesNotRecordSuccessAndCanRetry`、`testDeniedPermissionCancelsOnlyAtlasRequests`、`testPermissionFailureIsVisibleWithoutSuccessHistory`、`testCancelledSettingsReadDoesNotPromptForDeletedReminder`、`testInFlightAcceptedAddIsRemovedAfterDeletion`、`testRefreshDuringSettingsReadPreservesPermissionDemand`、`testPermissionDemandMergesRefreshAndConsumesOnce`、`testPermissionDemandDropsObsoleteAndAlreadyDecidedRequests`（`:145–260,340–353`）。

**源码：** `Notifications.swift:55–65,132–179,190–218`。在 await 后检查任务取消；合并显式授权意图，普通刷新不抹掉它；只有 add 成功才记录已接受请求。若 add 期间删除资产且系统随后接受，后续任务取消该实际请求并移除事件历史。实现与状态文字只声称“系统已接受安排”，不声称“已通知 / 已递送”。

**状态与边界：** 以下是测试覆盖边界，执行结果见 PROGRESS。FakeReminderNotificationCenter 可控模拟拒绝、失败和竞态；真实授权弹窗取消、系统通知设置改变、系统 API 的最终回调仍需真机。

### NOTIF-04

**固定断言：** 请求数量受限，先安排最近事件，不影响非 Atlas 通知。

**具体用例：** `AtlasReminderTests/testNearestSixtyFourEventsAndZeroCapacity`、`testSchedulerCapacityPreservesUnrelatedRequests`、`testDeniedPermissionCancelsOnlyAtlasRequests`（`:135–143,223–241,314–327`）。分别验证倒序输入仍选择最近 64 项、零 / 负容量、已有两个非 Atlas 请求时只安排 62 项，以及拒绝授权只删除 Atlas 前缀请求。

**源码：** `Notifications.swift:37–53,169–190`，按现有非 Atlas 请求扣除容量，再移除失效 Atlas 请求。

**状态与边界：** 以下是测试覆盖边界，执行结果见 PROGRESS。系统 pending request 的真实数量和当前系统限制仍需最终签名包验证；此处 64 是本应用的保守调度上限，不将其解释为每个系统版本都保证可递送 64 项。

### NOTIF-05

**固定断言：** 系统授权状态、错误可见；锁屏通知内容不含私人名称。

**具体用例：** `AtlasReminderTests/testDeniedPermissionCancelsOnlyAtlasRequests`、`testFailedAddDoesNotRecordSuccessAndCanRetry`、`testExplicitPermissionRequestWithoutEventsExplainsWhyItDidNotPrompt`、`testPermissionFailureIsVisibleWithoutSuccessHistory`（`:223–260,329–353`）。断言状态说明、失败不记成功、无符合记录时显式反馈；失败后重试用例还断言正文不包含 fixture 资产名。

**源码：** `Notifications.swift:100–101,158–180,201–218`：授权与状态可观察；标题固定“Atlas · 到期提醒”，正文固定通用描述，不拼接资产名称或凭据。

**状态与边界：** 以下是测试覆盖边界，执行结果见 PROGRESS。单元断言证明构造的内容与状态值；设置页的可见布局、真实锁屏通知截图及系统隐私设置效果未由这些用例验证，保留真机验收。

### SYS-01

**固定断言：** 快捷指令只打开添加页，通过正常应用锁；无凭据参数 / 输出、无商家共享容器。

**源码证据：** `Atlas/Supports/CaptureIntent.swift:41–58` 只有 QuickCaptureIntent，`openAppWhenRun=true`、`.requiresLocalDeviceAuthentication`；`perform` 仅调用路由并返回空 `.result()`，无资产 / 凭据读写和参数。`:12–37` 合并请求并等待当前界面结束，已有未保存 sheet 优先。`RootView.swift:77,78–108` 在统一根视图呈现 AddSheet，并应用 `.appLock()`。`project.yml` 只有应用、单元和 UI 测试目标，无 Widget / 共享容器或 CloudKit 配置；源树没有 entitlement 文件。

**自动化实际范围：** 当前没有从系统 Shortcuts / Siri / 锁屏直接触发 App Intent 的 XCTest。普通添加入口的 UI 用例不替代该系统验收。Release 编译可验证 API 可编译，但不能证明 App Shortcut 注册及锁屏执行成功。

**状态与边界：** 实现经过源码复核；编译与系统调用的结果分别核验。真正系统入口、设备认证、首次启动、已有草稿、LiveContainer 分别是 `docs/DEVICE_ACCEPTANCE.md:75–76` 的未验证项。源码未依赖商家容器，不等于尚未取得的最终重签包不可能被注入权限；应由签名工具与人工材料复核共同检查。

### CI-01

**固定断言：** 新分支真实触发 Release Xcode 构建与单元 / UI 测试，失败即失败。

**CI 步骤：** `.github/workflows/build.yml:3–6` 精确包含本迭代分支；`Build (unsigned)` `:53–68` 执行 Release 泛设备构建；`Mandatory unit and UI regression tests` `:76–88` 执行 Atlas scheme 两种测试目标；`Compact iPhone accessibility UI regression` `:90–103` 执行固定小屏用例。所有执行脚本使用 `set -euo pipefail`，没有 `continue-on-error`。`project.yml` 的 scheme 同时列出 AtlasTests 与 AtlasUITests。

**实际证据：** run 47687856713 已真实触发、Release 成功、UI 失败即整体 failure，后续 package / IPA 上传未执行。后续各提交的实际运行结果见 PROGRESS。

**边界：** Linux 没有本地 Xcode，不以静态检查声明当前代码编译通过。工作流标准 55 分钟、compact 8 分钟、作业 75 分钟、单用例 180 秒；预算修改扩充了运行窗口，未取消命名断言或截图要求。

### CI-02

**固定断言：** 必需命名用例存在，单元 / UI 均非零，不跳过关键用例；旧测试覆盖不减少。

**CI 与工具：** 工作流 `Enforce named tests and screenshot evidence` `:119–128`；`tools/verification/required_tests.json` 标准固定 102 个、compact 固定 1 个；`verify_test_results.py` 同时发现源码测试，拒绝缺失、零测试、失败、跳过和重试掩盖失败。`EvidenceGateTests/test_zero_test_green_log_is_rejected`、`test_missing_skipped_and_failed_required_case_are_rejected`、`test_retry_cannot_hide_first_failure`、`test_each_named_case_must_really_pass`、`test_current_source_cases_are_included` 为对应工具反例测试。

**读取核对：** 当前源码 76 单元 + 26 UI 与标准名单精确一致。基线 AtlasRegressionTests 的 10 个方法在当前全部保留；原 testCoreTabsAndAddCancel 仍在 UI 套件。历史用例的语义和断言不能仅由名称保留得到证明，交付使用当前完整执行与独立代码复审作为补充。

**状态与边界：** 此处说明源码与清单覆盖；102 + 1 的每次实际执行须以相同 SHA 的日志为准，不以旧提交结果填充新提交门禁。

### CI-03

**固定断言：** 成功 / 失败均保留完整日志、xcresult、真实截图、工具链与设备信息。

**CI 步骤：** `Select and record toolchain`、`Verification tool regression tests`、`Select isolated simulators` 保存 Xcode / SDK / XcodeGen / 环境 / 设备；构建和测试经 tee 保存全量日志；`Export XCTest summaries and actual screenshots` `:105–117` 与 `Upload full verification evidence` `:191–198` 使用 `if: always()`。工件包含整个 verification 目录及 xcresult。

**截图完整性：** 当前标准 42 个、compact 5 个必需名称。`verify_screenshots.py` 按真实 Xcode 26.6 manifest 的 `attachments[].suggestedHumanReadableName` → `exportedFileName` 逐名称绑定；检查路径、唯一性、完整 PNG chunk / CRC / zlib / scanline / palette；输出每张图的测试标识、文件名、宽高、字节数与 SHA256。`PNGIntegrityTests` 6 项、`ScreenshotBindingTests` 5 项覆盖假签名文件、缺实际文件、损坏压缩流、路径逃逸、重复文件和错误 manifest 等反例。

**实际证据：** 此前失败运行仍成功上传完整证据与实际PNG，历史具体数量见PROGRESS。新门禁未将不齐全的旧包判为通过。完整 42 + 5 张必须来自对应提交，并且由人工复核实际图像内容。

**边界：** “命名截图存在”只能证明捕获了图片，不证明 UI 美观、内容正确或所有触控区域达标。`always()` 处理正常步骤失败；平台异常、强制取消或整个作业超时时，无法承诺后处理一定执行。当前 75 − 55 − 8 = 12 分钟给前置构建、导出和上传；实际历史前置约 3 分钟、证据导出上传不足 1 分钟，预算合理但不构成无限等待保证。

### CI-04

**固定断言：** 最终提交有自己的通过结果；IPA 来自同 SHA、含 arm64 与固定 Bundle ID、SHA256 清单。

**CI 步骤：** `Stamp build info` `:130–139` 写入 `GITHUB_SHA`；`Package unsigned IPA` `:140–148` 从当前 Release 构建打包；`Validate IPA and exact revision manifest` `:150–157`；`Upload IPA` `:159–167` 以完整 SHA 命名工件。所有步骤在测试门禁之后。`ipa_manifest.py` 检查 `AtlasCommit`、`com.qihaiz.atlas`、iOS 26.0、arm64 Mach-O、未签名边界，并关联环境、模拟器、两个测试门禁及两个截图门禁，记录 `ipa_sha256`。

**工具用例：** `IPAManifestTests/test_manifest_binds_exact_commit_and_architecture`、`test_wrong_revision_or_bundle_cannot_be_published_as_this_build`、`test_non_macho_or_non_arm64_is_rejected`。

**状态与边界：** IPA 下载入口仅在同提交全部门禁成功后提供；旧失败运行没有 IPA，不能据命名模板虚构工件。下载时计算未签名 IPA 的 SHA256 并比较 `Atlas-manifest.json.ipa_sha256`；重签后 IPA 的摘要应另行记录，不能要求与未签名包相同。测试使用 Debug 测试隔离会话，Release 只做编译及产物检查，Release 真实安装和业务操作仍需真机。

### CI-05

**固定断言：** 提供只读签名检查工具；无 profile 时报告未验证而非兼容。

**源码与用例：** `tools/verification/check_signing.py` 在 macOS 使用本地 codesign / security / openssl，读取包内 profile、实际 signer certificate 与 entitlement；缺 profile 或缺 macOS 工具返回 unverified / 退出 2。`SigningPolicyTests` 的 11 项合成测试覆盖 prefix 与 Team 合法不同时通过、Bundle 变更、签名证书未授权、过期、权能扩张、通配符越界、设备缺失、额外共享 Keychain / App Group 需 review。`ArchiveSafetyTests` 3 项覆盖安全提取、符号链接、未签名 fixture 不虚构 profile。`test_additional_keychain_group_requires_ownership_review` 专门验证商家额外组即使 profile 允许也需 ownership review。无显式 group 时按应用默认组检查。

**实际状态：** 工具与合成回归存在；此前本地 34 项工具回归通过的记录由 PROGRESS 保留，各提交的 CI 工具执行结果见 PROGRESS；真实签名材料尚未取得，不能声明真实兼容。

**必须保留的边界：** 元数据通过不证明信任证书商家、私钥只有用户持有、没有同 Team 其他 app、平台吊销 / 安装许可状态、签名者没有修改原包代码、旧 Keychain 连续可读、Face ID / Files / 通知 / Shortcut 实际可用。工具没有远端 Apple / iCloud 查询，不能检查真实远端上传或跨设备恢复。每个结果固定 `runtime_capabilities=unverified`；容器所有权与额外组另需人工证据。

### CI-06

**固定断言：** main 和 test/atlas-quality 远端 SHA 不变，最终分支源码和四张架构图一致。

**现有工程证据：** `.github/workflows/build.yml:169–170` 保留原 main-only Release 条件，本迭代分支不能执行该发布步骤。`docs/ARCHITECTURE.md` 按实际实现划分产品功能（`:7–47`）、系统技术（`:49–92`）、核心数据（`:94–176`）、本地保存（`:178–227`）、便携备份 / 云端文件 / 恢复（`:229–277`），覆盖用户要求的四类图且将本地存储流程另展开。当前实际实现是 Codable JSON + AES-GCM，不是 SwiftData 或 CloudKit 同步。

**状态与边界：** 本报告只核对该图文结构、通知 / 系统能力 / 工具相关源码。所有最终业务关系须由对应模块负责人独立对照；最终远端两条受保护参考分支 SHA 需交付前再次读取。源码架构图准确性没有自动化“通过”可替代人工逐边检查，不能仅因有 Mermaid 图就关闭此条。
