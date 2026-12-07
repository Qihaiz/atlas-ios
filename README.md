# Atlas · 原生个人数字资产管理

Atlas 帮助你随时记录想起的邮箱、手机号、账户、银行卡、服务器、域名和订阅。只知道平台名，可以先存一个账户；只知道名称，可以先存资产；暂时无法分类，可以存为“随手记”，以后再补充。

当前工程版本 **0.14.0**，最低系统 **iOS 26.0**，Bundle ID 固定为 **com.qihaiz.atlas**。保留 Atlas 的暗色、渐变卡面与原生 Liquid Glass 交互。

## 日常使用

- 四个主页面：**卡包、记录、关系、搜索**，均有统一添加入口。
- 名称优先，其他资料选填；录入账户时可直接补建平台和联系方式，录入资产时可补建平台和账户。
- “保存”完成当前录入，“保存并继续”创建下一条独立记录。相似记录只提示，不自动合并账户。
- 随手记可后续分类；未填写金额、日期或关联的记录不会产生虚假费用和提醒。
- 随手记遇到明确类型词、域名或 IPv4 地址时提供本地类型建议；点选才改草稿，也可以忽略、改回或手动选择。模糊品牌、邮箱、冲突线索和不支持的地址不猜测。
- 记录支持搜索、筛选和排序；关系页展示真实关联，账户与资产、扣款卡与订阅可双向查看。
- 删除后可撤销；嵌套详情页也提供撤销入口。撤销保留到下一次修改或手动关闭，跨重启恢复应使用备份。
- 长备注完整展示，私密复制使用本机剪贴板及系统过期时间。

## 数据与备份

账本以 Codable JSON 在内存中处理，整体通过 AES-GCM 加密后写入应用沙盒。本机随机密钥保存在 Keychain；可选择在加密账本中保存账户密码。应用锁、查看或复制密码以及敏感导出/恢复操作使用设备所有者认证，支持系统允许的设备密码回退。

设置中的**加密备份**使用独立密码保护，可导出并在另一台设备恢复。自动备份只写入用户在“文件”中明确选择的文件夹；选择 iCloud Drive 文件夹可以通过该文件服务转移加密备份。每次写入新文件，旧版本不会自动删除。Atlas 只确认所选位置写入成功，不确认远端上传完成；**这不是实时双向同步**。

实际入口是**卡包右上角齿轮 → 导出加密备份 / 导入备份**。在新安装或另一台设备恢复资料后，需要重新选择自动备份文件夹并设置备份密码；旧设备的文件夹授权和自动备份配置不会随账本转移。

“恢复上次本机版本”用于误导入回退，需要原设备密钥；它不能代替换机备份。换证书、重装或换设备前，请先保存密码加密备份，并确认能使用该密码解密。

原生 v1/v2 数据在验证后升级到 schema v3，并保留不可覆盖的旧格式加密检查点。历史 Web/早期原生版本的导出文件通过独立兼容导入器处理。遇到未知字段、未来版本、重复标识、损坏文件或不合法数据，会拒绝替换并保留原件。v3 新增“随手记”，不能直接交给旧版读取；代码降级需要对应旧格式备份。

## 系统能力边界

- 到期提醒只安排在用且已启用到期日的资产；通知内容不包含私人名称。“系统已接受安排”不表示已经递送。
- App Shortcut 打开受保护的添加页面，不把凭据作为参数或返回值。已打开的页面和未保存草稿优先，快捷入口会等待当前页面关闭。
- 本工程未引入自建服务端、自动上传资产的外部 API 或 CloudKit 双向同步，也未声明或依赖商家共享容器；最终重签包是否额外注入权限须另行核对。
- 第三方重签后的 Keychain、Face ID、文件服务、通知与快捷指令，必须使用最终签名包实机验证。仅保持 Bundle ID 相同不能保证不同 Team/App ID prefix 可以读取旧 Keychain。

## 本轮工程文档

| 文档 | 内容 |
|---|---|
| [PRODUCT_SPEC.md](PRODUCT_SPEC.md) | 产品定位、渐进式录入与功能规范 |
| [AUDIT.md](AUDIT.md) | 统一问题台账、证据与关闭状态 |
| [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) | 模块依赖、实施顺序、数据兼容与回滚 |
| [ACCEPTANCE.md](ACCEPTANCE.md) | 固定回归标准及真机清单 |
| [PROGRESS.md](PROGRESS.md) | 实际执行、准确提交与测试证据 |
| [DECISIONS.md](DECISIONS.md) | 架构、产品及平台能力决策 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 根据实际源码绘制的产品、系统、数据和恢复流程图 |
| [docs/DEVICE_ACCEPTANCE.md](docs/DEVICE_ACCEPTANCE.md) | 最终重签包、真实设备及跨设备恢复的逐项验收记录 |
| [docs/TEST_MATRIX.md](docs/TEST_MATRIX.md) | 51 项原固定验收及 SUP-01 与实际测试断言、人工边界的对应关系 |
| [tools/verification/README.md](tools/verification/README.md) | 测试证据、IPA manifest 和只读签名检查 |

## 构建与验证

本地需 macOS、兼容 Xcode 和 XcodeGen：

```sh
brew install xcodegen
xcodegen generate
open Atlas.xcodeproj
```

独立迭代分支为 [audit/atlas-stability-20261207](https://github.com/Qihaiz/atlas-ios/tree/audit/atlas-stability-20261207)，从核实的测试基线 `41676d4` 创建。原 `main` 和 `test/atlas-quality` 保留作参考。

[GitHub Actions](https://github.com/Qihaiz/atlas-ios/actions/workflows/build.yml?query=branch%3Aaudit%2Fatlas-stability-20261207) 在本分支执行 Release 构建、全部单元/UI测试、小屏最大字号测试和证据门禁。成功后上传：

- `Atlas-unsigned-ipa-<完整提交SHA>`：未签名 IPA 及 SHA256/版本/提交/测试 manifest。
- `Atlas-verification-<完整提交SHA>`：完整日志、xcresult、运行环境及真实截图。

工件按当前工作流保存 30 天，下载私人仓库工件需要仓库权限。使用最终下载的 IPA 自行签名后再做真机验收；未签名包不代表证书或 entitlement 已通过验证。

测试只使用隔离的合成数据。DEBUG UI 会话能够在进程重启后读取同一测试库，Release 不提供测试隔离入口。自动化通过、模拟器操作通过、待人工复核和待签名真机验证分别记录，不把编译成功当作功能完成。

本地可运行跨平台工具回归：

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools/verification/tests -v
```

在 macOS 对最终重签包做只读检查：

```sh
python3 tools/verification/check_signing.py /absolute/path/Atlas-signed.ipa
```

该检查不需要私钥，不上传描述文件；缺材料会报告未验证。证书、私钥、描述文件和真实个人账本禁止提交到仓库。
