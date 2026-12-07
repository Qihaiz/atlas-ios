# OBS-001：run3 / run5 原始像素纠错记录

**撤回这批历史证据中的“部分 Tab 图标/文字缺失”，以及“Nested 录屏约 60–62 秒缺失、63.2 秒恢复”判断。** 已完成并经主代理复核的原始像素审查不支持这些描述。本报告归档该纠错及可复核摘要；这是审查结论纠错，不是代码修复通过，也不是新增 UI 操作验收。

不推断先前整图预览与读图描述不一致的原因。不能将其归因于 App 故障、系统动画、采集、缩放或工具问题。没有新的可靠复现证据时，不把这一批误读继续列为已确认产品缺陷。

## 1. 可下载来源与原结果

|轮次|完整提交|Actions / 固定工件入口|标准组：总 / 通过 / 失败 / 跳过|
|---|---|---|---|
|run3|`0c9e8a1c8253d44763fd9b2bae64419294e235fc`|[47690157006](https://github.com/Qihaiz/atlas-ios/actions/runs/47690157006) / [工件 16005488386](https://github.com/Qihaiz/atlas-ios/actions/runs/47690157006/artifacts/16005488386)|88 / 82 / 6 / 0|
|run5|`cda4bfec7348d2ef7b4a544c5ff080ff26a613ea`|[47695141944](https://github.com/Qihaiz/atlas-ios/actions/runs/47695141944) / [工件 16007613791](https://github.com/Qihaiz/atlas-ios/actions/runs/47695141944/artifacts/16007613791)|88 / 86 / 2 / 0|
|run7（仅模板）|`fda3dd7c1c541add5af004a1ef39a90dfdf8a01e`|[47857939406](https://github.com/Qihaiz/atlas-ios/actions/runs/47857939406) / [工件 16079887745](https://github.com/Qihaiz/atlas-ios/actions/runs/47857939406/artifacts/16079887745)|94 / 91 / 3 / 0|

来源为各工件内 `environment.json`、`standard-xcresult-summary.json` 和 `standard-screenshots/manifest.json`。三轮相关设备均为 Atlas-standard / iPhone 17 Pro / iOS Simulator 26.5（23F77），Xcode 26.6。**run3 的 6 个失败、run5 的 2 个失败、run7 的 3 个失败全部保持原结果**；本报告不证明 compact 或真机通过。run7 只作同状态像素对照，其原测试结果、工件和 35 张 PNG 证据保持不变；既有本轮证据见 [run7 报告](screenshots-47857939406.md)。

|下载后的 ZIP|字节数|SHA-256|
|---|---:|---|
|run3.zip|497,627,765|`cc3bac1daf01ace793e2dabafe5c16efdff59475104c8bfeff83a0181dc38819`|
|run5.zip|339,487,018|`f9d479bb48827ddd78e6b2f100ba8e43997b67307755009ae0848842a6ee0ea0`|
|run7.zip|361,339,627|`bb89db993c04ace61b94b59020227627aeaa19853a970b85fd58ba7e76ed88b3`|

工件链接使用固定 Actions/artifact ID；下载仍受仓库访问权限和工件保留期约束。以下路径均指工件内条目，没有用只能在临时工作区打开的绝对路径作为来源。

## 2. 旧 PNG 原件与区域比较

原图为 1206×2622。先确认旧 PNG 与各自 ZIP 的 `standard-screenshots/<UUID>.png` 文件字节相等，再统一解码 RGB 后比较相同状态区域。JSON 保留 21 张 run3、2 张 run5、4 张 run7 对照图的文件摘要、manifest 名称/测试映射、ZIP 一致性和区域摘要；其中非展开 Tab 界面的摘要只作来源记录，不被用来宣称每张图都应出现展开导航。

|重点原件|工件内 PNG 文件名|PNG 文件 SHA-256|与各自 ZIP 相同|
|---|---|---|---|
|run5 / atlas-sixty-contact-wallet|`36C37124-7504-4C4D-839B-71987C1EF625.png`|`ed9801a53910c6ac6c2c55e0acdba174206d3c7203935072130f1daaa45743ce`|是|
|run5 / atlas-relaunch-records|`2C3AEB3E-593D-483A-810E-51FA16EB6D13.png`|`9684d74fcff2cf05b738df26619321b82c1a455d039d60f7ec20af8546167c98`|是|
|run3 / atlas-sixty-contact-wallet|`AA9C7914-5FEE-46FA-990A-1AC1B5B76CB5.png`|`3a025232320102c34b01b3638aebacceab785f7b7a2d9ba17c372d9f760fad27`|是|
|run3 / atlas-relationships-without-identity|`9E0BECDA-FF1D-472F-9720-A8560140ED44.png`|`e88588eac738d7dfeff42d06ad22efaaad271dbc341ab9af78e2cbd4bd8faba1`|是|
|run3 / atlas-relaunch-records|`D124F70B-3D30-49C0-8EF8-4672992DC53C.png`|`ace70b8d590820266408d25a9035bd8796cf1ae55d8665b8298eff5a997d063a`|是|

区域 A 为 `[360,2380,840,2535)`，包含记录/关系；坐标起点为原图左上，右、下边界不含。下面的 SHA-256 针对**解码后的 RGB 字节**，不是压缩 PNG 文件摘要。

|同状态原图组|区域 A RGB SHA-256|
|---|---|
|卡包选中：run3 空首页及第 60 卡、run5 第 60 卡、run7 空首页及第 60 卡|`6296fd1831303a0df0b7c5d1962967d37addc60667ce9062e64f3879e1fdf471`|
|搜索选中：run3 大数据搜索、重启记录、撤销、编辑后重启；run5 重启记录；run7 重启记录|`b3d881cdf73cb5bd71cd6f554ddd7973bf6d12126f054f755d295e80fc279fa6`|
|关系选中：run3、run7 的无联系方式关系图|`7ddd9da4fd9ec155a992e23c83349ad1bb173e8f4a3d0b33aa9900266b2a23ec`|

每组原始区域已逐字节比较相同。另分别核对卡包 `[150,2390,300,2545)`、记录 `[400,2390,550,2545)`、关系 `[650,2390,800,2545)`、搜索 `[900,2390,1050,2545)`，避免选中背景影响判断。七份符号样本的记录区域均为 `8f2f467531349936a491f227a066d6376adaa26b80c1c2af5bc4d0ece3cd828b`；run3 关系页卡包区域与完整搜索模板相同，关系区域与 run7 同状态相同。

原审查还实际查看了 `[0,2310,1206,2622)` 无损底部裁片及卡包/记录窄裁片；裁片未经缩放或补绘，写出后 RGB 与原区域再次比较相等。原始符号像素与这些裁片不支持先前缺项判断。本次归档不重新把整图预览差异当成缺陷。

## 3. Nested 录屏：三张“不同时间”旧图实际相同

来源为 run3 工件的 `standard-screenshots/3CC443A6-59CB-4E56-82B8-DD0FA7758480.mp4`，manifest 绑定 `AtlasInteractionTests/testNestedAccountDeletionUndoRemainsAvailable()`。原 MP4 为 31,796,992 字节、H.264、1206×2622、2,126 个解码帧、容器时长 122.410 秒；与 run3 ZIP 同名条目字节相等，SHA-256 为 `88da1fa8a1120e34a5415619e4903a4f80ca2613cb21bfee1ec736f2ad42e437`。该方法的原失败不因以下像素核对改变。

已完成的顺序解码从视频头开始，输入前后均无 `-ss`；先转 RGB，再选滤镜时间 55.5–65 秒，得到 154 张底栏裁片及关键完整帧。最终使用 `-fps_mode passthrough`、`-enc_time_base 1:600`，返回 0、stderr 为空；与初次解码的 154 帧 RGB 逐字节相同。JSON 保留完整参数，只有输入/输出绝对路径改为工件相对路径与 `review-output/`，便于复现。

|旧派生文件名|共同 PNG 文件 SHA-256|
|---|---|
|`product-tab-exact-60_4.png`|`881e3b40361b0ebd5ac234e632987272de62e1813fc4a83d4df527d83214c37a`|
|`product-tab-full-decode-60_4.png`|`881e3b40361b0ebd5ac234e632987272de62e1813fc4a83d4df527d83214c37a`|
|`product-tab-exact-63_2.png`|`881e3b40361b0ebd5ac234e632987272de62e1813fc4a83d4df527d83214c37a`|

**三份旧派生 PNG 的文件字节完全相同，并等于上述顺序解码得到的第 1167 帧（从 0 计数）。** 它们不能证明 60.4 秒有缺项、63.2 秒发生恢复。原审查实际查看第 1166/1167 帧的无损裁片，可见四个 Tab，以及 nested-user、Nested Provider、Nested Undo Server 三个关系节点和连线。

这三份旧 PNG 是先前本地审图派生物，不是 Actions 原始附件；本次只保留已经复核的文件摘要和相等记录，没有将它们伪称为可从工件下载的原件。源 MP4 和原始截图可从上述固定工件入口取得；派生 PNG 编码的文件摘要重现可能还取决于编码器版本，原始 RGB 区域摘要须另行区分。

### 时间边界必须分别记录

|源帧索引（0 起）|原始 `pts_time`|`best_effort_timestamp_time` / 顺序滤镜时间|
|---:|---:|---:|
|1165|62.380000|56.561667|
|1166|62.395000|57.995000|
|1167|62.411667|63.996667|
|1168|63.845000|64.128333|

对第 1166/1167 帧另行从头运行的 `showinfo` 给出滤镜时间 57.995 / 63.996667（时间基 1/600，PTS 34797 / 38398），与 best-effort 一致。按该解码时间基，请求 60.4 或 63.2 秒时此前已存在的是第 1166 帧；不能把下一帧或旧文件名当作那个时刻的新画面。

相邻源帧 1166 与 1167 在解码时间基的 57.995000–63.996667 之间没有新解码帧。**这只描述该视频的解码时间，不推出设备真实时间发生停顿、卡顿、生命周期变化或恢复。** 原始 PTS、best-effort/滤镜时间和旧派生文件名不能混用；不猜测时间差来源。

## 4. 归档范围与复核方法

可机读摘要见 [obs001-source-pixels.json](obs001-source-pixels.json)。它保留工件元数据、原结果、27 份 PNG 来源、区域/符号摘要、关键视频帧及时间字段、旧派生图相等记录、真实解码命令和分析输入文件摘要；没有提交大型图像、视频、完整 xcresult 或全部 2,126 帧时间表。

复核时按固定链接下载对应工件，先核对 ZIP 摘要，再按 `artifact_member` 取原 PNG/MP4。PNG 先比较文件摘要，再以指定坐标转 RGB 比较区域字节；视频从头解码并分别记录两类时间字段。已有相等结论来自原始字节比较及已完成的实际裁片审阅，不是由相同文件名推断。本次归档另实际重算了三份 ZIP 的 SHA-256，并重新确认 27 张 PNG 及源 MP4 与各自 ZIP 条目字节相等；没有重新运行 UI 或视频解码。

**只撤回本批历史视觉误判。** 不改产品代码、系统 Tab、业务导航、测试断言或 CI；不改变任何旧轮失败、缺图、未执行 compact 或未产出 IPA 的事实；不提供 97561649 或以后提交的通过证据，也不替代真机验证。run7 原测试结果、工件摘要和其本轮像素纠错结论不受影响。
