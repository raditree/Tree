# Changelog

记录本仓库**桌面线**（单机核心进程形态）的变更，自首个开源版本 **1.0.0** 起。
格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/)；版本号与 `pubspec.yaml` 的 `version:` 一致
（有测试钉住两处不漂移）。

> **历史**：1.0.0 之前是闭源迭代期，且是另一条形态（服务端线：Flutter + Python FastAPI）。
> 桌面线把后端逻辑整体迁入本机核心进程、从零重写，历史条目与新代码不逐条对应，因此不再保留；
> 需要溯源请看 git 历史与 [docs/archive/](docs/archive/README.md)。

> **条目口径（只记断言）**：条目只写**新增或修改的断言**——即各模块 `README.md` 的
> 「不变量（assertions）」条款（包级 README 同样算：`tree_local_exec` / `tree_protocol` …），
> 每条给出断言原文与出处文件。**实现细节、重构、修 bug 若没有改动任何断言，就不写 CHANGELOG**
> ——溯源看 git 历史。理由：断言是"行为契约"的最小可验证单位，功能流水账既读不完、也对不上代码。
> 下面的 `### Added` / `Changed` / `Fixed` / `Docs` 是**首个版本（从零重写）的总览**：
> 断言上百条无法逐条列举，保留总览形态，不再往里加条目。

## [未发版] — UI `1.0.58+1`

> 只改 UI 插件（桌面仓版本号不动）。TMarkDown P6a：块渲染拆表收尾（W-9）+ 块级懒渲染
> （W-10）+ 折叠块（T4-1 / T4-2）。

### 断言变化（新增的 README 不变量）

- **块渲染只有一个入口、一张表；折叠默认收起；懒渲染只在"每块都量得准"时开**
  （**新增** `plugins/tree.ui.default/lib/README.md` 不变量 46，
  `test/markdown_fold_test.dart` / `test/markdown_lazy_test.dart` /
  `test/markdown_registry_test.dart` / `test/render_syntax_test.dart` 钉住）：
  十个子条款——① 加一种块 = 加文件 + 注册一行，`build` 与 `measure` 写在同一个 renderer 里
  （改之前 `render.dart` 与 `metrics.dart` 各一份同构 `switch`，靠"人记得同步"维持）；
  ② 围栏分派（HTML / 流程图）优先级**高于**按类型查表，写反会让 mermaid 被当普通代码块；
  ③ 兜底永不空白（查不到 renderer 就画纯文本）；④ `<|TreeFoldStart|> 标题 … <|/TreeFoldEnd|>`
  折叠语法，标题取同行文本、大小写敏感、可嵌套、**默认收起**（用户 2026-12-14 拍板，
  **推翻分册 E 的 D12「默认展开」**）；⑤ **不吞内容**（尾标记同行残留保留、未配对时标记原样
  显示 + 一行灰字）；⑥ 展开态与标尺共用 `RowExpandStore`（提到叶子文件 `expand_store.dart`
  解环），键不带正文、高度缓存键必须带展开态；⑦ 标尺与渲染同源且**头行高度是定值**
  （渲染用 `SizedBox` 服从标尺，反推 `Text` 实高会差 1~2.5px）；⑧ 懒渲染是选一个实现
  （`MdLayoutMode` 三档），`auto` 三条全满足才窗口化，**宁可不懒、不许跳**；
  ⑨ 视口尺寸是布局产物，首帧拿不到 ⇒ 必须补一帧 post-frame 判（漏了就永远停在铺全部）；
  ⑩ 不动消息流的账（`MessageFeed` / 补页 / 锚点 / 行高账一字未改）。

## [未发版] — UI `1.0.57+1`

> 只改 UI 插件（桌面仓版本号不动）。设置页新增**「个性化」分类**，首批五个开关
> （用户 2026-12-13：「设置页增加「个性化」tab，首批包含五个开关」）。

### 断言变化（新增的 README 不变量）

- **「右侧」= 左栏的右侧（中栏 + 右栏）；个性化只放宽不缩窄，且启动那一刻不算闲时**
  （**新增** `plugins/tree.ui.default/lib/README.md` 不变量 45，
  `test/personalization_service_test.dart` / `test/settings_personalize_test.dart` /
  `test/main_page_personalize_test.dart` 钉住）：八个子条款逐条对齐用户口径——
  ① 「右侧」只有一个含义（中栏 + 右栏）；② 两条「自动拉大」只放宽不缩窄、用户一拖就彻底让位；
  ③ 触发面是**用户动作**（焦点在栏内 ∨ 栏内指针按下），并吞掉启动期的第一次焦点落位
  ——**只看 `FocusNode.hasFocus` 会静默不生效**（中栏启动就 autofocus，之后点它不产生焦点事件）；
  ④ 中栏拉大只从左栏借、借到下限就如实停手；⑤ 闲时折左栏三条否决条件（中/右栏已折叠、
  启动首帧、开关关闭），观测点在每帧布局，故自动拉大 / 手动拖 / 折叠展开三个来源一视同仁；
  ⑥ **开机自启动的真源是注册表**（`HKCU\...\Run` 的 `Tree` 值 → 同目录引导壳 `Tree.exe`），
  写失败不改偏好且把原因显示出来；⑦ 两个比值夹在 0.30~0.90 并归两位小数，非法输入不落盘；
  ⑧ 「启动默认折叠右栏」只管冷启动，热重启有快照时不覆盖。

## [1.0.35+1] — 2026-12-13

> 本版 = 桌面 `v1.0.35+1` / UI `1.0.56+1`。只改 UI 插件。
> 用户复测 P5：「为什么消息里的附件没持久化，没显示缩略图」——两个现象两个根因：
> ① 附件没持久化 = **tree.agent 成品没重新构建**（代码 18:59 提交、产物 08:38 构建，
> 跑着的进程里根本没有 T5-1 那段）；② 没缩略图 = **实现漏了需求**（见下）。

### 断言变化（修改的 README 不变量）

- **媒体附件必须出缩略图，且"想看图"与"值得看图"是同一条判据**
  （**补充** `plugins/tree.ui.default/lib/README.md` 不变量 44⑧，
  `test/attachment_thumbnail_test.dart` 钉住）：附件卡第一版把 `image:` 写死成
  `false`，于是图片附件永远只显示一枚图标——而分册 E §1 的 C1 明确要求「图片缩略图」。
  现在 `wantsThumbnail(kind)`（图片 / SVG / 视频 / 音频）是**唯一**判据，附件卡按它传
  `image:`、档位由 `embedTierOf` 同源决定。**两者曾经被拆成两处判断，一拆就漂**
  ——与不变量 40（三套扩展名表）是同型错误。
  种类判定顺序同时钉住：先 `fileKindOf(path)`，认不出再按 MIME 兜底
  （真实上传产物可能没有扩展名，只看路径会把 png 判成"未知"⇒ 又不显示图）。

> **过程教训（写进 CHANGELOG 而不是只写在这里）**：P5 交付时我跑了单测与全量
> `flutter test` 就当成做完了，**没有**走「构建并替换成品 + 热重启」这一步。
> 判据是硬的：`tree_agent.exe` 的 mtime 早于代码提交时间 ⇒ 用户看到的永远是旧行为。
> 从这一版起，改插件代码的交付清单必须包含「构建产物 + 验证产物 mtime 晚于提交时间」。

## [1.0.34+1] — 2026-12-13

> 本版 = 桌面 `v1.0.34+1` / UI `1.0.53+1`。改 UI 与 tree.agent 两个插件（P5）。
> 用户：「`[]()` 渲染成矩形卡…音频给时长、图片给缩略图、视频给封面」/「用户消息中带的
> 文件持久化显示（用自研内嵌文件）」/「不内嵌播放，但封面缩略图还是要做」。

### 断言变化（新增 / 修改的 README 不变量）

- **内嵌文件卡只有一个控件、档位是纯函数、字节还原必须精确**（**新增**
  `plugins/tree.ui.default/lib/README.md` 不变量 44，`test/markdown_embed_test.dart` /
  `test/media_probe_test.dart` / `test/attachment_persist_test.dart` 钉住）：
  `[](路径)` / `![](路径)` / 对话页附件卡 / 未来的内嵌卡**共用** `MdEmbedCard`；
  三档高度（2 / 3 / 4 行）由 `FileKind` 的**纯函数**决定——**卡高不许随异步元信息变化**
  （中栏是反向列表 + 补白模型，一行变高会把视界顶走，与不变量 43⑤ 同一条理由）；
  渲染与标尺共用同一个段落拆分函数 `splitEmbedRuns`（卡**不进 `WidgetSpan`**：
  它比一行高，塞进去会让行高、基线、跨行框选一起错）。
  三级降级逐级写明：路径解析不出 ⇒ 一行文本；元信息拿不到 ⇒ **不显示假大小**；
  媒体信息拿不到 ⇒ 大图标（时长缺失就是不显示，不是 `00:00`）。

- **附件摘要进显示行，用户消息的附件卡不再"切会话就消失"**（**修改**
  `plugins/tree.agent` 的显示行口径，`test/conversation_db_test.dart` 与
  `test/attachment_persist_test.dart` 钉住）：`buildDisplayRecord` 增加 `attachments`
  （每项只留 `name` / `size` / `type` / `path` 四键，**文件内容一律不进显示行**——
  一进就破了"列表页只读轻字段"、还会顶爆分页字节预算）；`displayRowToJson` 不再把它
  写死成 `null`；`backfillPreviews` 扩展成"缺 attachments 的气泡行按详细数据回填"，
  老库因此也能修好。脏形状（sembast 读回 `Object?`）一律吞成 null，**不抛**
  ——一条脏行抛出去就是整个分页端点 500。

- **`content` 端点的文本回包要能逐字节还原才能做媒体探测**（**新增**约定，
  `test/media_probe_test.dart` 钉住）：`MediaProbe` 读头部有限字节算时长 / 取封面，
  零依赖、不解码；字节还原按 `encoding` 分流（`base64` 直接解，否则 `latin1.encode`，
  它是插件 `latin1.decode` 回退的**精确逆运算**），含多字节字符就明确放弃。

> **两条行为变更**（按新口径改了既有断言，不是回归）：
> ① `![alt](工作区路径)` 从"只显示 alt 文本"变成**内嵌预览**（图片出缩略图、
> 视频出封面 + 播放角标）；外部 URL 仍是老形态（本仓不联网）；
> ② 渲染能力清单（`render_syntax.dart`，模型照着它写）删掉旧的"图片只显示 alt 文本"，
> 新增 `[](docs/a.md)` 与 `![](a.png)` 两条。

> **落地时抓到的两个真缺陷**（细节见 `docs/tmarkdown/F-phasing.md` 的 P5 落地记录）：
> 结构指纹只记字符数 ⇒ `[](a.md)` 与 `[](README)` 指纹相同、高度缓存碰撞（实测
> 43.4 vs 65.1）；wav 的 `byteRate` 用大端读 ⇒ 时长一律 null（RIFF 是小端）。

## [1.0.33+1] — 2026-12-13

> 本版 = 桌面 `v1.0.33+1` / UI `1.0.48+1`。只改 UI 插件。

### 断言变化（修改的 README 不变量）

- **行号测量支持"尾部追加复用"**（**修改** `plugins/tree.ui.default/lib/README.md`
  不变量 12，`test/code_gutter_layout_test.dart` 钉住）：`CodeGutterMeasurer` 构造要
  `text.split('\n')`，而懒加载每追加一块就换一个新 `text` ⇒ 早先每块都重切全文、
  重头量，块越多越贵（O(n²)）。新增 `extendTail(newText)`：纯尾部追加时把已量出的行
  与累计高度整体接过去，只量新增那几行；前缀变了 / 变短则返回 null 走重建。
  成本从"与已加载总量成正比"降到"与追加量成正比"。

> **量化记录**（本机 · flutter test，供以后对照）：首块 100 行词法 3ms / 行号测量 35ms /
> 稳态每帧 0ms；**全文**行号测量 252ms（2891 视觉行）；空 `TextField` **首次**挂载
> 542ms、第二次 20ms（一次性预热，与内容无关）；反复重建 TextField 10~60ms。

## [1.0.32+1] — 2026-12-13

> 本版 = 桌面 `v1.0.32+1` / UI `1.0.47+1`。只改 UI 插件。
> 用户：「打开那一刻」卡。根因是**为拿 size 先读了整份文件**。

### 断言变化（修改的 README 不变量）

- **打开大文件不许先读整份**（**修改** `plugins/tree.ui.default/lib/README.md`
  不变量 43，`test/file_viewer_chunked_test.dart` / `test/file_editor_test.dart` 钉住）：
  判断"要不要分段"只需要 size，而早先实现为了拿 size 先发一次**整份读**——115 KB 的
  文件在"打开那一刻"被完整拉回、解码、塞进对象，然后又被丢掉去走分段。现在两条路：
  ① **从文件树打开**：用树列举时已有的 `FileNode.size`（新增 `FileTree.onFileSizeKnown`
  → `FilePanel._knownSizes` → `FileViewer.knownSize`），打开只发**一次 100 行分段请求**；
  ② **不经过树的路径**（中栏点路径走 `FileOpenRequest`）：发一次 **4 KB 探测**
  （`max_bytes: 4096`）拿 size——小请求代替大请求。探测回的 `truncated` 参与判定：
  大到插件只回一段的文件**不许**进懒加载（编辑保存会截短用户文件），仍走老路只读。

## [1.0.31+1] — 2026-12-13

> 本版 = 桌面 `v1.0.31+1` / UI `1.0.46+1`。只改 UI 插件。
> 用户质疑：「现在真的是后台加载吗？为什么打开后整个 UI 一起卡」——**当时确实不是**。

### 断言变化（修改的 README 不变量）

- **后台懒加载必须真的让出事件循环，且不能每块都重建界面**
  （**修改** `plugins/tree.ui.default/lib/README.md` 不变量 43⑤，
  `test/file_viewer_chunked_test.dart` 钉住）：
  ① **让出点必须是真实定时器**：`Future.microtask` 不让出事件循环（只是排进同一
  tick 的队列），整条 `while` 会在一个 tick 里把几百块跑完、UI 一帧没画；
  `endOfFrame` / `addPostFrameCallback` 又会在没人画帧时永不完成（实测只拉到 101 行
  就停）。二者都实测踩过，现在用 `Timer(6ms)`；
  ② **不能每块都 `setState`**：一次重建就要 `TextField` 全文重排（实测 2700 行
  ≈700ms），200 块就是几百次全排。改成攒批刷新（`kChunkFlushChars` = 64 KiB
  ≈2000 行），全排次数降一个数量级；
  ③ `dispose` 里取消定时器后**必须把那个 future 完成掉**，否则后台链永远停在
  await（测试判 "Timer is still pending"）。

## [1.0.30+1] — 2026-12-13

> 本版 = 桌面 `v1.0.30+1` / UI `1.0.45+1`。只改 UI 插件。
> 用户实测反馈两条：「多了一个拇指」「拇指位置根据已加载数据算的（应后台继续加载文件，
> 用户可看到拇指长高，但钉住当前视界不移）」。

### 断言变化（修改的 README 不变量）

- **查看器只有一个滚动条；大文件后台连续加载到底，追加时钉住视界**
  （**修改** `plugins/tree.ui.default/lib/README.md` 不变量 43③，
  `test/file_viewer_chunked_test.dart` 钉住）：
  ① **不再外挂 `Scrollbar`**：`TextField` 自身已挂滚动条（ScrollBehavior 给
  EditableText 那条），外面再包一层就是两条拇指贴在同一右边缘；
  ② **后台连续加载**：一条顺序链把剩下的块一块块拉完（每块之间只让一个微任务），
  用户不滚也会拉到结尾，可滚范围随之变大（拇指"长高"）；
  ③ **只保留一条补块路径**：删掉滚动触发的补块——两条路径共享 `loadNext()` 游标
  会互相抢，表现为"有时拉、有时不拉"；
  ④ **追加时钉住视界**：用户贴底 ⇒ 跟着底部走；不在底部 ⇒ `pixels` 一个像素都不动；
  ⑤ **驱动方式的硬约束**（踩了三次）：不能用 `while` 死循环（改控制器 → 触发重建 →
  又进来）、不能用帧回调 / `endOfFrame`（没帧在画时链永不推进）、**也不能用
  `Future.delayed`**（flutter_test 假时钟不推进，真机白等）——只让一个微任务。

## [1.0.29+1] — 2026-12-13

> 本版 = 桌面 `v1.0.29+1` / UI `1.0.44+1`。只改 UI 插件。
> 用户 2026-12-13：「大文件按需加载与编辑不矛盾，不用显示按需加载，自动懒加载，
> 每块 100 行，边加载边渲染。反正 AST 语法扫描不是瓶颈，懒渲染没问题」。

### 断言变化（修改的 README 不变量）

- **大文件自动懒加载：每块 100 行、可编辑、无提示条，保存前补齐**
  （**重写** `plugins/tree.ui.default/lib/README.md` 不变量 43，
  `test/file_viewer_chunked_test.dart` / `test/chunked_text_source_test.dart` 钉住）：
  ① **推翻**上一版的"只读浏览态 + 提示条 + 加载全文并编辑"——界面上不再有任何
  「按需加载」字样，大文件**照样可编辑**；
  ② 每块 `kChunkLines = 100`（首屏与后续同值），首块上屏后预取一块、滚动继续补；
  ③ **保存前补齐剩余块**（**数据安全，不是 UI 闸门**）：懒加载时控制器里只有前缀，
  直接写回会**把文件截短**——`_completeTextForSave` 按行号把尾巴一次取完、拼在
  用户已编辑的文本后面；取不回来就报错**不写**；
  ④ **大到"整份读都被截断"的文件（> 插件 8 MiB）不进懒加载**：那种情况编辑保存
  必然截短文件，仍走老路只读 + 说明原因；
  ⑤ **自动补的驱动方式有硬约束**：不能用 `while` 一口气拉到底（改控制器 → 触发重建 →
  又进来，自反馈不放手），也不能用"每帧一块"的帧驱动（没有帧在画时整条链永不推进）；
  两种都实测把 `flutter test` 挂到 10 分钟超时。现在是"首块后预取一块 + 滚动驱动"，
  每块都由确定的用户/加载事件触发。

## [1.0.28+1] — 2026-12-13

> 本版 = 桌面 `v1.0.28+1` / UI `1.0.43+1`。只改 UI 插件（P4 的性能收口）。
> 用户实测：「虽然只有 112k，但打开时还是要 10s+，且打开期间整个 UI 卡住」。

### 断言变化（修改的 README 不变量）

- **分块阈值 512 KiB → 64 KiB、首屏 400 行 → 120 行**
  （**修改** `plugins/tree.ui.default/lib/README.md` 不变量 43⑤，
  `test/text_render_perf_test.dart` 新增性能门禁）：先取证再动手，实测结果——
  **词法 25ms、IO 不是瓶颈、屏上单帧重建 0~4ms**，而**全文一次性布局**
  只读 `SelectableText.rich` 549~568ms / 可编辑 `TextField` 603~691ms
  （本机 · flutter test · 软件渲染；真机再叠行号槽逐行量宽与光栅化）。
  结论：打开慢是"把 2721 行塞进一帧布局"，而 115 KB 恰好落在
  "分块阈值 512 KiB 之上、高亮上限 128 KiB 之下"的灰区——整份读、全文高亮、
  还走可编辑 `TextField`。阈值收到 64 KiB 后这类文件改走分块浏览（只读、按行窗口）。
  门禁同时断言"全文布局确实很贵"：哪天 Flutter 优化到几十毫秒，用例会红，
  提醒重新评估阈值，而不是让门禁悄悄失效。

## [1.0.27+1] — 2026-12-13

> 本版 = 桌面 `v1.0.27+1` / UI `1.0.42+1` / files 插件（无独立版本号变化，按 pubspec 0.1.0 打）。
> **跨仓**：`plugins/files`（content 端点加分段读）+ `plugins/tree.ui.default`。
> 溯源见 [主索引](docs/tmarkdown-and-file-explorer-recon.md) 与
> [分册 F](docs/tmarkdown/F-phasing.md) 的 P4 段 / [分册 C](docs/tmarkdown/C-file-explorer.md) §3。

### 断言变化（新增 / 修改的 README 不变量）

- **大文件按需加载：只看一段、编辑前必须拉全文并校验**
  （**新增** `plugins/tree.ui.default/lib/README.md` 不变量 43 +
  `plugins/tree.ui.default/lib/ui/services/chunked_text_source.dart`）：
  ① 阈值与分块**只在一处判**（`ChunkedTextSource.shouldChunk` = 512 KiB、
  首屏/每块 400 行），查看器只认 `TextSource` 接口；小文件走 `WholeTextSource`
  （P4 之前的老路，零行为变化）；
  ② 浏览态**只读**：不建控制器（连 `TextField` 都不出现），正文上方一条提示条写
  「已加载 N / M 行（共 X MB）」+「加载全文并编辑」；滚到离底部还剩一屏就补拉；
  ③ **编辑闸门**：点「加载全文并编辑」= 一次带失败路径的加载——拉整份并校验
  `truncated` / `binary`，任一条不满足就**保持只读**并把原因说出来
  （拿分块内容写回去会把文件截短，这正是老 `truncated` 只读的理由）；
  ④ **降级契约**：分段读失败（插件没升级 / 端点不认参数 / 网络抖）⇒ 退回整份读。
- **files 插件的 `content` 端点支持分段读**（**跨仓**，全部可选）：
  请求 `start_line` / `line_count` / `max_bytes`，响应新增 `total_lines` / `binary` /
  `start_line`。三条硬口径：**不带参数 = 与今天逐字节一致**（一个字节都不多读、
  一个字段都不多加）、行模式**流式扫描**不整份读进内存、远端只透传既有
  `ssh.file.read` 参数**不新增协议**。
- **文本选区右键工具条不再覆盖全屏**（用户 2026-12-13 报告，**修 bug**）：
  根因是 `SelectableRegion` 把 `contextMenuBuilder` 的返回值放进**铺满全屏**的
  Overlay 条目；修法两层——套 `TextSelectionToolbar`（只有它按锚点定位）+ children
  换成 `TextSelectionToolbarTextButton`（SDK 的 items layout 是横向排布、按子项宽度
  累加，纵向容器会量出 0 宽）。钉子用例按**几何**断言（工具条必须远小于窗口）。

### 行为变更（不是重构）

- **超过 512 KiB 的文本文件不再一次整份读**：进入分块浏览态，提示条文案从
  「文件较大，只预览了前一段…」变成「大文件按需加载：已加载 N / M 行」。
  同为只读 + 说明原因，`test/file_editor_test.dart` 的一条断言随之更新。

## [1.0.26+1] — 2026-12-13

> 本版 = 桌面 `v1.0.26+1` / UI `1.0.41+1`（P3：二进制与快捷键）。核心与其它插件无行为变化。
> 溯源见 [主索引](docs/tmarkdown-and-file-explorer-recon.md) 与
> [分册 F](docs/tmarkdown/F-phasing.md) 的 P3 段 / [分册 C](docs/tmarkdown/C-file-explorer.md) §4 §5。

### 断言变化（新增 / 修改的 README 不变量）

- **编辑器命令共用一个键位表与一个派发点，菜单与快捷键读同一份可用性**
  （**新增** `plugins/tree.ui.default/lib/README.md` 不变量 41 +
  `plugins/tree.ui.default/lib/ui/services/editor_commands.dart`）：
  ① 键位表 `kEditorShortcuts` 是**唯一真源**（`Ctrl/Cmd + S/F/H/O/W`，各两条；
  `Ctrl+P` 打印 v1 不做、键位不占）；菜单项写 `EditorCommand.x.hint`，两边不可能漂；
  ② `FilePanel` 的 `CallbackShortcuts` 是**唯一派发点**，查看器与面板各自 `register`
  自己能做的命令（查看器 save/find/replace、面板 revealInExplorer/closeTab）——
  不许在 6 个动作各自的 widget 上各挂一份快捷键；
  ③ `dispatch` **只给可用的那一份、不广播**：分屏时两个窗格都注册了命令，广播会把
  两个 tab 一起关掉；`available` 是实时闭包，菜单置灰与键位响应同一个判据。
- **二进制文件给「二进制文件不支持查看」卡，不再当文本渲染成一屏乱码**
  （**新增**同上不变量 42，`test/file_editor_commands_test.dart` 钉住）：
  判定两路——种类层面 `FileKind.isBinaryKind`（图片 / 图片其它 / PDF / Office /
  压缩包 / 音视频），落到"未知类型"的看内容（前 4 KB 有 NUL）；卡片给三颗动作
  （下载 / 在资源管理器中显示 / 用默认程序打开），后两颗算不出本机路径时**置灰并把
  原因写在卡上**；树里仍然**不隐藏**二进制文件（树陈述"这里有什么"）。
- **`.md`/.`markdown` 之外的查找：`Ctrl+F` 查找条 + `Ctrl+H` 替换**
  （**新增**同上不变量 41④：查找条是纯受控控件，匹配与替换归查看器）；
  只读 / 截断 / 分块浏览态下两颗替换键**置灰并写原因**；替换**不自动写盘**
  （保存仍是用户的事）。

### 行为变更（不是重构）

- **图片（不支持解码的）/ 压缩包 / 音视频 / 其它图片格式不再按文本打开**：
  P2 时它们走"未知类型"的文本兜底（点开是一屏乱码），P3 起统一给二进制卡
  ⇒ `FileKind.canEdit` 对这几类翻成 `false`（不变量 40④ 与 `test/file_kind_test.dart` 同步）。
- **含 NUL 的"未知类型"文件同样给卡**（以前是"只读正文 + 提示条"）：
  `test/file_editor_test.dart` 的两条断言随之更新。

## [1.0.25+1] — 2026-12-13

> 本版 = 桌面 `v1.0.25+1` / UI `1.0.40+1`（P2：文件树跟随 + 分类收口）。核心与其它插件无行为变化。
> 溯源见 [docs/tmarkdown-and-file-explorer-recon.md](docs/tmarkdown-and-file-explorer-recon.md)
> 主索引与 [分册 F](docs/tmarkdown/F-phasing.md) 的 P2 段 / [分册 C](docs/tmarkdown/C-file-explorer.md) §2。

### 断言变化（新增 / 修改的 README 不变量）

- **文件种类只有一个家：`FileKind`（插座①），扩展名表全站一份**
  （**新增** `plugins/tree.ui.default/lib/README.md` 不变量 40 +
  `plugins/tree.ui.default/lib/ui/services/file_kind.dart`）：
  ① 收口前查看器有私有 `enum _FileType` + 5 张 `const List`、树图标有 3 张 `Set`、
  files 插件还有自己一份——**三份表已经漂了**（`.mdx` 树里算 Markdown、查看器里算未知文本）；
  现在 `FileKind` / `fileKindOf(path)` 是唯一判定，查看器与树图标都只做**投影**；
  ② 判定顺序：目录 → 位图 → SVG → 其它图片 → PDF → Office → 压缩包 → Markdown → 纯文本 →
  音视频 → 源码（复用 `languageForPath`，不抄第二张源码表）→ `unknown`；无扩展名与 `.` 开头的
  隐藏文件一律 `unknown`（不猜）；③ **降级契约**：解析不出就是 `unknown`，调用方走"当文本看"的
  既有分支，不返回 null；④ 能力谓词（`canEdit` / `canPreview` / `hasThumbnail` / `isBinaryKind`）
  的口径是**今天的行为**——`canEdit` 为假的恰好是 image / pdf / office 三类，与不变量 12 的类型闸门逐条对齐；
  P3 给「二进制文件不支持查看」卡时这些取值才翻成 false。
- **打开文件时树自动展开并选中它（插座⑥ `FileTreeReveal`）**
  （**新增**同上不变量 16⑫，`test/file_tree_reveal_test.dart` / `test/file_panel_reveal_test.dart` 钉住）：
  树的展开状态 / 已加载目录 / 选中项 / 滚动位置全是私有态，所以调用方（`FilePanel._openFile`、
  `FileOpenRequest` 认领之后、tab 右键的「在树中定位」）只广播"要看哪个文件的树"，由树自己
  逐级展开父目录（每级 `await`，**失败就停在那一级**并给可读原因）、选中、按 `itemExtent` 精算着
  滚进视口。三条硬口径：`workspaceId` 不匹配**静默忽略**、**不重复 `_loadDir`**、
  树**比请求后挂载**时首帧后补认一次。**不自动把树叫回来**（面板太窄时树本来就显示不出来，
  悄悄拉出来会挤掉查看器）。
- **tab 右键菜单 ③ 磁盘组新增「在树中定位」**（**修改**同上不变量 16⑩ 的四组清单）：
  它是面板内的动作（树就是本窗左侧那一格），所以不做置灰判定；面板太窄时树被收起，
  点它只是"没显示出来"，不是"这文件不能定位"。

### 行为变更（不是重构）

- **`.mdx` 在查看器里从"未知文本"变成 Markdown**：三表合一取事实口径（树里一直是 Markdown），
  ⇒ 查看器里对 `.mdx` 多出"预览 / 源码"切换。合并前的偏差本身就是漂移，不是有意的口径。

## [1.0.24+1] — 2026-12-13

> 本版 = 桌面 `v1.0.24+1` / UI `1.0.39+1`（P1：右键菜单换代）。核心与其它插件无行为变化。
> 溯源见 [docs/tmarkdown-and-file-explorer-recon.md](docs/tmarkdown-and-file-explorer-recon.md)
> 主索引与 [分册 D](docs/tmarkdown/D-context-menu.md) / [分册 C](docs/tmarkdown/C-file-explorer.md)。

### 断言变化（新增 / 修改的 README 不变量）

- **全站右键菜单走唯一入口，行高 28 / 进场 90ms / 无非必要投影**
  （**新增** `plugins/tree.ui.default/lib/README.md` 不变量 16⑩ 的实施细则 +
  `plugins/tree.ui.default/lib/ui/widgets/context_menu.dart`）：
  ① `showContextMenu`（右键，弹在鼠标位置）/ `TreeMenuButton`（左键下拉，保留锚点定位与键盘导航）/
  `buildTreeSelectionToolbar`（文本选区右键）**三个入口**收口原先散在 13 处的
  `showMenu` / `PopupMenuButton`；② 定值集中在 `context_menu.dart` 的 8 个常量
  （行高 28 / 字号 13 / 图标 14 / 左右内边距 10 / 竖向 4 / 进场 90ms `easeOut` /
  elevation 4 + 1px 描边），改一处全站生效 —— 取代 Material 2 默认的
  48px 行高、300ms 逐项错峰淡入、左右各 16 内边距（用户 2026-12-07：「又大又丑，
  出来的时候还很怪（平滑出现，太慢了）」）；③ **门禁**：`test/context_menu_usage_test.dart`
  扫源码禁止裸 `showMenu` / `PopupMenuButton`，豁免必须写 `// context-menu-ok: <理由>`
  （并有一条"扫描器自检"用例，防正则假绿）。
- **tab 右键菜单 = 四组十条，复制口径按 VS Code 拆成两条**
  （**修改** `plugins/tree.ui.default/lib/README.md` 不变量 16⑩，
  `file_editor_test` / `file_tree_explorer_test` 钉住）：
  ① 编辑（保存 —— **只在有未保存改动时出现**、切到源码/预览）② 内容（复制内容、
  **复制路径 = 绝对路径**、**复制相对路径 = 工作区相对路径**）③ 磁盘
  （**在文件资源管理器中显示** = 打开所在文件夹并选中该文件、重新加载）④ 其它（下载、关闭）。
  原先那颗含糊的「复制路径」实际复制的是**相对路径**（提示语自己都写着"已复制相对路径"）
  —— 本次拆成两条，文案与行为对齐 VS Code，旧行为**已被推翻**。
  树右键菜单同步：`复制路径` / `复制相对路径` 两条 + `在文件资源管理器中显示`（原「在文件夹中显示」）。
- **算不出本机绝对路径时置灰 + 说明原因，不整条隐藏**
  （**新增**同上不变量）：三段判定（移动端 / SSH 远端 / 未配工作目录）收进
  `ui/services/workspace_reveal.dart`（`WorkspacePathService`），树与 tab 共用一份；
  开菜单**不发任何请求**（`unavailableReasonSync` 只读已缓存配置）——
  配置没拉过时保守置灰，点下去走异步路径补齐，即"置灰可能保守，绝不会假装成功"。
  与"隐藏"的分界写清：整条消失会被读成"这功能对某些文件不生效"。

## [1.0.23+1] — 2026-12-06

> 本版 = REL-1.0.23（桌面 `v1.0.23+1` / 插件 `v1.0.9` / UI `1.0.38+1` 同批）。除下列断言外，
> 还含 #66/#71/#72/#73 的可靠性收口（执行器回包码断链、StreamSink 崩溃、换代窗口假挂载、
> `taskkill` 收尾慢），溯源见 work-log 2026-12-06 与 known-issues。

### 断言变化（新增 / 修改的 README 不变量）

- **展开的折叠组 = 一块固定高度的滑动窗口；工作期最底下那组默认展开，底部工具卡不再豁免折叠**
  （**新增 / 修改** `plugins/tree.ui.default/lib/README.md` 不变量 37 与 19⑦，
  `run_window_test` / `settings_run_window_test` / `message_collapse_test` / `message_panel_units_test` /
  `visual_row_test` 钉住）：
  ① 展开一组后控制条下面多**一扇窗口**（`_RunMemberWindow`），组员在窗口里自己滚（内层反向列表 ⇒
  打开就停在最新那一端），**不再有**「展开更多（20/22）」、骨架行与分段线（用户 2026-12-06：
  「现在这个是用展开更多，用起来不舒服，改成展开折叠的固定窗口大小 + 窗口内滚动，不用这个展开
  更多的按钮了」）；
  ② **不套壳**（用户 2026-12-06：「不用套一层边界/壳」）：没有卡片、描边、底色，只有一层 `ClipRect`
  把滚出去的行切掉；
  ③ **高度 = 内容高夹到设置值**：`RunWindowService`（键 `ui_run_window_height`，出厂 **400px**、
  区间 200–800 步进 20，「设置 → 外观 → 工具组展开窗口」一根滑杆，改完当场生效）——几行的小组缩到
  内容高、长组停在设置值；组员仍按 200 条/页异步到货，滚到最旧端才要下一页；
  ④ **工作期最底下那组默认展开**，`kWorkingTailExempt`（底部工具卡豁免折叠）**删除**（用户 2026-12-06：
  「最底下的默认展开，移除底部工具调用的折叠豁免」）；只在工作期间生效、收工后按「有就折叠」收回，
  用户亲手收掉这组后不再自动弹回；实时组的单元 id 改取**组尾**消息 id（组在头部生长时 id 不变，
  展开态 / 窗口滚动位置 / 用户的收起意图都跟着这一组走）；
  ⑤ 展开只改**一行的有无**：组里多少条组员都不再影响外层高度账（不变量 19⑦ 的锚点事务口径不变）；
  ⑥ **滚轮撞窗口边界 = 弹性空滚一截再放行外层**（`run_window_scroll_isolation_test` 钉住：用户
  2026-12-06 定稿「滚动到底时往下滚空的滚一部分（弹性地滚），滚完用户就知道到底了，弹性复原后
  再滚就外层滚」）：窗口父层的 `Listener` 卡在"窗口 Scrollable 之后、外层列表之前"向
  `PointerSignalResolver` 注册，配三段 phase：窗口能滚时照常只滚窗口；撞边界第一发抢注，经自定义
  `_RunWindowPosition.bounceBy` 用 `forcePixels` 越界（≤72px）+ `goBallistic(0)` 弹回（Bouncing
  物理），外层不动；`ScrollEndNotification` 且 !outOfRange ⇒ 复原，此后再滚放行外层；

- **工具行的文件类行只给文件名 + 类型标识 + 增量缓存；高亮墨色独立成「文本高亮颜色」**
  （**修改** `plugins/tree.ui.default/lib/README.md` 不变量 18，`tool_row_detail_test` /
  `settings_text_highlight_test` / `file_tree_viewer_sync_test` 钉住）：
  ① `read` / `write` / `edit` 的行正文**只给文件名**（用户 2026-12-06：「文件只留文件名，不带完整路径」），
  前面加与右栏文件树同源的单色类型图标（`fileTreeVisualFor`），增量 `+N -M` **紧跟文件名**
  （不许被 `Expanded` 推到行尾）；
  ② 增量按**消息 id** 记进 `ToolDiffStatCache`（`ChatMessage` 构造时记账）：切会话后列表端点回的
  显示行不带 `tool_arguments`，没有这层账就再也算不出增量（用户：「加缓存（不要切一次会话就丢）」）；
  ③ `read` / `write` **整行点击直接进右栏「文件」页**打开该文件并定位到行
  （`FileOpenRequest.line` → `FileViewerState.revealLine`，`read` 用 `start_line`）；`edit` 仍进「详情」，
  详情页顶部新增「打开 <文件名>」按钮（行号 = 带上下文 diff 的 `startLine`）；
  ④ 选中态墨色**不再借 `colorScheme.primary`**（用户：「点击工具查看详情后文本变绿不是很好看」），
  改取「设置 → 编辑器」里的**两项**独立设置（[EditorSettings](plugins/tree.ui.default/lib/ui/services/editor_settings.dart)，
  都与主题色解耦）：「文本高亮」`textHighlightColor`（出厂**白**，画行内文字与悬停 marker）、
  「文件名高亮」`fileNameColor`（出厂 `#6FB8F1`，画工具行文件名、详情页「打开 <文件名>」按钮
  以及 **markdown 渲染里的链接 / 工作区路径**——`MdStyles.link` 与文件预览的 `a` 样式都取它，
  用户：「markdown 渲染的路径发现还是走的绿色那条路」）；
  ⑤ `edit` 行**点文件名**打开文件并定位到这次改动的那一行（`FileOpenRequest.needle` = `new_text`，
  查看器加载完自己 indexOf），点行内其它地方仍进详情；`read` / `edit` 定位后**框选整行**
  （用户：「对应行要框选」「read 工具导航后对应行也要框选」）；
  ⑥ 行尾增量**落库**（用户：「「+x -x」要点开看一次详情才会被缓存」）：`tree.agent` 的
  `ConversationDb.buildDisplayRecord` 写 `diff`（与 `toolDiffStat` 逐字同口径）、
  `displayRowToJson` 透出、`ChatMessage.diff` 接住、`backfillPreviews` 回填老库。

- **对话页顶部只留「+」新建会话，上下文读数搬到右栏「LLM 调用」窗**（**修改**
  `plugins/tree.ui.default/lib/README.md` 不变量 18 ③~⑥ / 20 ⑥，`llm_calls_panel_test` 钉住）：
  ① 中栏标题栏的**会话选择下拉**与**临时员工 badge 入口**按用户 2026-12-06 摘掉（切会话在左栏的
  两级树里、切临时员工在输入框右下的切换器里，一处一个入口），只保留一颗 `+`（`message-session-create`，
  看临时员工过程时拒绝并说明原因）；② 「上下文」读数（`prompt_tokens` / `max_tokens`）不再占中栏
  一条 32px 横条：中栏经新增的 `ui/services/context_reading_store.dart` 按 `(agent, 会话)` 发布
  （身份校验 + 内容不变不通知），右栏「LLM 调用」窗在汇总条上方画一行「上下文」，右栏自己还留一条
  账本兜底（最近一次 `turn` 的输入长度，只有分子、不编分母）。临时员工自己的读数照旧只在它自己的
  身份条里，绝不并进主 agent。
- **左栏会话列表是两级树，「创建会话」占列表第一行**（**修改**
  `plugins/tree.ui.default/lib/README.md` 不变量 36，`session_tree_test` / `session_list_panel_test` 钉住）：
  一级按**类型**（`置顶` / `未置顶`，没有置顶会话时不出现空标题）、二级按**时间**（`今天` / `一周内` /
  `一月内` / `更早`，按本地日历日判今天、`updatedAt = 0` 落「更早」、未来时间戳算今天）；**置顶组不再
  分桶**（语义是"我说了算"），桶内保持中栏发布的活跃倒序（分组口径是纯函数
  `ui/services/session_tree.dart`，只分组不重排）；组标题可点折叠（默认全展开，折叠状态只活在内存）。
  列表第一行是「创建会话」（`session-create`），与对话页那颗「+」是**两个入口**（用户明确要求都留）；
  标题栏那颗「+」撤掉，一个动作只留一个入口。
- **左栏会话列表靠底色分行、行左侧是 pin 键**（**修改** `plugins/tree.ui.default/lib/README.md` 不变量 36，
  `session_list_panel_test` 钉住）：条目之间**不画 `Divider`**，当前会话铺 `primaryContainer`@0.40、
  悬停 @0.18，**文字一律不变色不加粗**——"我在哪一行 / 鼠标在哪一行"只由这两档底色表达；行高固定
  （内容最小 26）所以左侧图钉出没时只有标题右移、行不抖。未置顶只在悬停时插入空心 `push_pin_outlined`，
  已置顶常驻实心 `push_pin`，点一下即置顶 / 取消置顶（置顶按 agent 分键、排到列表最前）。
- **时间线两根结构线各有一档线宽，真源在设置页，且粗细只动线不动字**（**新增**
  `plugins/tree.ui.default/lib/README.md` 不变量 39，`timeline_rail_test` / `settings_rail_width_test` 钉住）：
  连接轨（`TimelineSpine`）读 `RailStyleService.spineWidth`、存旧键 `ui_rail_width`、出厂 **1.5**；
  分级线（`TimelineIndent`）读 `indentWidth`、存 `ui_rail_indent_width`、出厂 **1.0**（离正文更近又是一整块
  区域的左边框，同宽显得更粗）。两值都夹在 1~3、归 0.5 步进，各读各的键（老版本只存过一个宽度时它归连接轨），
  **改一根不动另一根**；设置页「外观 → 时间线连接线」给两个滑杆 + `Npx` 读数，预览用中栏真组件。
  `TimelineIndent.contentLeft` 由 padding 反扣，内容左缘恒在 21px ⇒ 线加粗不改变正文折行点。
- **终端输出广播的每一帧都必须带 `team_id`**（**新增** `plugins/local_executor/README.md`
  「终端会话」节 + `plugins/ssh_executor/README.md` 不变量 17）：执行器插件把 PTY 输出发到自建广播站时，
  消息信封除 `mode_key` 外必须带该会话的 `team_id`（来源：委派信封 `team_id` → `scope.team_id` → 请求体）。
  核心的投递闸门（`StationIsolation.checkMessageScope`）要求消息自证归属，缺了它**整帧被拒**——
  站点只涨 `skipped_scope`、`board_seq` 不动，UI 一帧都收不到，表现为"终端能打开、标题有、屏幕永远空白、
  敲键无反应"（2026-12-03 真机事故的直接原因）。插件不持有 agent/team 数据 ⇒ 建会话时没有 `team_id`
  必须留痕告警、投递被拒按同因去重记一条（不静默、不刷屏）。
- **ConPTY 会话关闭必须先关输出读句柄、再收读取 isolate**（**新增** `plugins/local_executor/README.md`
  同节）：读 isolate 阻塞在原生 `ReadFile` 上，只有句柄被关掉才会返回；顺序反了（先
  `Isolate.kill(immediate)`）会让 Dart VM 对一个跑在阻塞 FFI 上的 isolate 无限重试
  （`Attempt:N waiting for isolate _ptyReadLoop to check in` 刷屏），主 isolate 被拖死 ⇒ 心跳丢失 ⇒
  UI 建会话收到 **504**（2026-12-04 现场，卡了一夜、日志 6.9 万行）。收 isolate 用
  `Isolate.beforeNextEvent`，关句柄后最多等 500ms。

## [1.0.36+1] — 2026-11-29

### 断言变化（新增 / 修改的 README 不变量）

- **主消息流的数据面就不含临时员工的行**（**修改** `plugins/tree.ui.default/lib/README.md`
  不变量 18①，配套 `docs/subagent-out-of-main-feed-plan.md`）：中栏所有取页都带
  `GET /api/conversations/{agentId}?view=main`（服务端 `messages_display` 按
  `subagent_id == ''` 过滤，`total` / `offset` / `has_more` 与 `at` / `from` / `before`
  都在该行集上自洽），实时帧（`message` / `msg_start` / `msg_chunk` / `msg_end` /
  `tool_start` / `tool_end` / `ask_user_question_resolved`）按 `subagent_id` / 消息 id
  **直达** `SubagentTranscript`（新增 `ingest` / `byId` / `has` / `touch`），
  在途摘存覆盖过程分栏且**早于** `SubagentTranscript.clear()`；`MessageList.visible`
  在主栏退役（`!isSubagentMessage` + 零高度槽位的老形态删除）。为什么必须在数据面：
  `MessageFeed` 的不变量是"窗口恒为一段**连续**全局下标"，客户端丢行会留洞 ⇒ 滑块分母、
  `from=` 重锚、`at=` 定位全偏；顺带每页少传约 1/5 的行（真实会话窗口 117 行 → 52 行）。
  缺省 / `all` / 非法值逐字等于改造前，响应回显生效口径 `view`。
- **被过滤掉的行对折叠组透明**（**新增** 同文件不变量 19⑪）：算折叠组跨度时跳过隐藏行
  继续扩段、计数只数可见行，控制条锚在最旧的**可见**成员上。反例即旧实现把隐藏行当边界
  ⇒ 117 行窗口切出 34 根 `×1` 折叠条（透明后 4 根）；折叠展开/收起的锚点补偿一字未改。

## [1.0.8+1] — 2026-11-22

### 断言变化（新增 / 修改的 README 不变量）

- **中栏消息流是「反向 ListView + 向上分页 + 锚点保持」的连续窗口**（**修改**
  `plugins/tree.ui.default/lib/README.md` 不变量 19）：整份会话不再是一张带占位槽的全局槽位表——
  列表 `reverse: true`、局部下标 0 = 最新，已渲染内容恒为一段**连续**的全局下标区间，全局下标挂在
  每一行上；更旧的页用 `before=<窗口最旧一条 id>` 单链追加在末尾（已布局子项零位移，
  `padAboveStamp` / `contentShiftStamp` / `maxScrollExtent` 估算补偿整体退役）；首屏 200 条、
  一页 51 条、只裁旧侧（视口最旧 − 51，展开中的折叠组整段钉住）；阅读期尾巴冻结 + 缓冲，
  「回到底部」带「N 条新消息」角标；滑块按全局下标升序 `first`/`last` 与真实画出的行数算几何，
  窗口外用 `from=` 重锚 + `at=` 定位，落点反馈校正 ≤3 次；折叠组展开 / 收起改为**被点行顶边固定**
  的单点锚点（D3）。删除 `lib/ui/services/message_window.dart` 与两个旧测试文件，新增
  `message_feed.dart` / `message_feed_test.dart` / `message_feed_coordinate_test.dart`。
- **左栏常驻的是「会话」，Agent 列表降为按需挤出的选择器**（**新增**
  `plugins/tree.ui.default/lib/README.md` 不变量 36，同批改 `docs/team.md` §7）：
  活动栏第一颗键改成「会话」（左栏 `_leftPanel == 0` 这一格画会话列表），第二颗才是
  「Agent 列表」——点它在活动栏与会话列表之间**挤出一列**（会话列表被往右挤，不是被浮层盖住），
  选中 agent 后**自动收起**并回到会话列表；该列宽度只由"窗口养不养得起"决定（期望 240 / 下限 160，
  最小窗口 1024 下仍先收窄自己、不挤破中栏 360 的底线）。
  会话面板**不持有会话状态**：中栏是会话的唯一真源，经新增的 `SessionListBridge` 帧后发布快照
  （覆盖切 agent / 加载 / 新建 / 删除 / WS 的 `session_created`、`session_renamed` 全部路径；
  快照没变不发通知；`release(owner)` 只认自己那份发布权），左栏只画 + 把操作转交回中栏。
  会话项只有**标题 + 最后活跃时间**，右键 / 长按给重命名 / 删除（默认会话不给）；
  **锁定态（正在看临时员工的过程）与标题栏下拉同口径**：点会话 / 新建都只提示原因、不执行；
  没选 agent / 没有会话 / 加载失败三种空态都如实说明，且**点任意空白处都能折叠左栏**。
  agent 列表的**内容与顺序口径一个字没改**（含成员、`railAgentsOf` 的排序与兜底），变的只是位置与展开方式。

- **换运行中插件成品走「构建工具一次性替换 + 重启」**（**修改** `plugins/self_updater/README.md`
  不变量 1/2）：`dart run tool/build_plugins.dart --only <id> --install-dir <plugins 目录>`
  在编完并自检后，把运行中的旧入口（exe）改名为 `.old-<时间>`、再落新成品（Windows 允许
  改运行中 exe 的名字，不允许原地覆盖）；`.py` 等未被长期占用的入口走同一条复制路径。
  换完再由 `plugin_hot_restart` 的 `restart` 加载新成品（不支持挂起的插件按冷启动）。
  agent 工具侧不提供 suspend/resume 两段式——那会把"谁能发 resume"变成额外前提。
- **工具读到的图像写进会话库，后面轮次能回放**（**修改** `plugins/tree.agent/README.md`
  的 `read`/图像口径）：`ToolOutcome.images` 改成带字节的 `ToolImagePayload{path, mime, base64}`
  （工具侧 4 MiB base64 上限，超了只报尺寸与字节数）；`AgentToolEnd.images` 用纯 Map 过境，
  `ConversationService` 落成 `CoreMessage.toolResultImages`（键 `tool_result_images`，非空才写）；
  重建历史时在那一批 tool 结果之后按内联 data URL 回放（每轮 ≤ 4 张，`if_vision` 关则不塞图）。
  上传走不通时改用**手里那份字节**内联，不再降级成"看不见"。
- **Markdown 的选择是一棵树，不再按块切碎**（**修改** `plugins/tree.ui.default/lib/README.md`
  不变量 11）：`MarkdownView` 不再用 markdown 包自带的 `selectable: true`（「每块一个
  `SelectableText`」，跨块拖选在块边界就断、Ctrl+C 只拿到半截），改成 `selectable: false` +
  外层一个 `SelectionArea`——段落 / 标题 / 引用 / 表格 / 代码块同属一个选区；代码块因此改用
  `Text.rich`（自建 `SelectableText` 会在选择树里另立一块）。链接点击不受影响（真点击用例钉住）。
- **`read` 给二进制留出「看得见内容」的两条路**（**修改** `plugins/tree.agent/README.md`
  的工具口径，`ToolOutcome.images` 为新增通道）：
  - 按字节取：`read` 带 `offset` / `length` 时走执行站的 `raw` 通道，回
    `（二进制分块）… offset / 本块字节 / 文件总字节 / eof` + base64 正文（缺省 64 KiB 一块，自己递进）；
  - 图像给模型看：按**魔数**认出 PNG / JPEG / GIF / WebP 时正文报格式与宽高
    （`lib/src/tool/image_digest.dart` 零依赖解头部），路径进 `ToolOutcome.images`，引擎在
    整批工具结果之后追加一条带图像块的 user 消息（与用户附件同一条视觉链路）；送不进去
    （视觉没开 / 端点不支持 / 超内联上限）必须附一句说明，**不许让模型以为看见了**。
- **`read` 工具不再把「没有文本」说成「（空文件）」**（**修改**
  `plugins/tree.agent/README.md` 的 `read` 提示口径、`plugins/local_executor/README.md` 与
  `plugins/ssh_executor/README.md` 的 `file.read` 返回）：
  - `local.file.read` / `ssh.file.read` 的**文本模式都回 `size`**（原来只有 `raw` 分块通道有）：
    非 UTF-8 的内容只回 `base64`、`content` 为空，上层只能靠 `size` 区分「空文件」与「二进制」；
  - tree.agent 的 `read` 分三支如实说：二进制（给字节数并明确「不是空文件」）/ 空文件（`size == 0`）/
    `start_line` 越界（给总行数并要求改小）；`truncated` 在正文后标注，不再把半篇当全篇；
  - 事故来源：2026-11-21 一张 11047 字节的 PNG 被报成「（空文件）」，agent 照着假提示对用户说
    「这图读出来是空的」——错的是提示本身。
- **消息卡片改版：复制键落到正文下方的动作行、文字选区半透明**（**修改**
  `plugins/tree.ui.default/lib/README.md` 不变量 11 与 29）：
  - 模型卡片带一层极浅投影，底部新增**恒定占位**的动作行：复制键常驻行内、悬停淡入，
    点完就地翻成「已复制」并在 1.4s 后复位，**不再弹 SnackBar、也不再浮在正文右上角压住第一行字**；
    行高恒定 ⇒ 悬停进出与流式封口都不改气泡高度（窗口化列表的滚动补偿不被牵动）；
  - 用户气泡右下角收一档（`AppRadius.md` → `AppRadius.xs`：聊天气泡的收角）；
  - 文字选区改为**主题色 + 半透明薄涂**（浅色深主色 20% / 深色主题色 30%；原来深色写死
    不透明 `#4DD0E1`）：选中范围看得见、正文不被吃掉，手柄仍是实色。
- **任务栏归为同一个应用：核心与插件进程统一 AUMID**（**新增**
  `packages/tree_core/lib/src/plugin/README.md` 不变量 33、`plugins/tree.ui.default/lib/README.md` 不变量 35）：
  核心启动早期把自身 AUMID 设为 `Tree.Desktop`，并把 `TREE_APP_USER_MODEL_ID` 注入每个插件进程；
  界面插件在 `runApp` 之前应用同一 id，多窗口因此归到同一个任务栏按钮。AUMID 是进程内 API
  （`SetCurrentProcessExplicitAppUserModelID`），核心不能替子进程设置，只能交 id；非 Windows /
  老插件 / FFI 失败均为空操作。
- **全量版随包插件自动登记**（**新增** `packages/tree_core/lib/src/plugin/README.md` 不变量 34）：
  `tool/package_windows.dart --bundle-plugins` 会先跑 `build_plugins`，把全部插件成品与
  `plugin-index.json` 拷进独立的 `dist/full-release/`，产出第二个 zip / 安装包；核心首次启动按
  「索引在 + 成品齐 + 字节数对 + 用户没写过这一条」把插件登记为 `enabled: true`。
  普通版仍不随包成品（②e 断言不变），两条发行链互不影响。
- **插件进程统一托管进 Windows Job Object（无豁免）**（**新增**
  `packages/tree_core/lib/src/plugin/README.md` 不变量 35）：核心创建
  `KILL_ON_JOB_CLOSE` 作业，`PluginHost.start` / `UiHost.start` 拉起进程后立即 Assign
  （含界面插件，无白名单）；核心崩溃或被强杀时插件与孙进程由内核统一收走。

- **右栏「模型信息」窗改为「agent 配置」四 tab**（**修改** `plugins/tree.ui.default/lib/README.md`
  不变量 28，窗口 id `modelInfo` 保留）：
  - 四个 tab：模型配置 / 工具配置 / 记忆管理 / 系统提示词；子面板 `IndexedStack` 常挂，
    **每个 tab 只 PATCH 自己负责的字段**（模型与参数覆盖 / `tool_policy` / `memory-config` /
    `agent.system_prompt`），避免跨 tab 保存把对方加载时的旧值覆盖回去；
  - 期望宽度 480 → 600；新手引导与 `onboarding_steps` 文案同步为「agent 配置」；
- **系统提示词以 `agent.system_prompt` 为唯一提示词源，快照只读**（**修改**同上不变量 28）：
  - 文件窗的「重置系统提示词」由"播种 `.self/system_prompt.md`"改为清空 `agent.system_prompt`；
  - 第 4 个 tab 下半是只读快照查看器：段来源 / 字符数 / `dirty_sources` / 钉住时间，
    不提供直接编辑最终字节的入口（编辑走提示词源与记忆管理）；
- **记忆配置的全部阈值在 UI 可改**（**修改**同上不变量 28；AGENT-MEM D11）：
  记忆管理 tab 提供 score 四维权重、L0 阈值与注入预算、归档阈值、置信度缺省、各层半衰期、
  TOP N、聚类相似度/Jaccard/tag 交集、可复用来源数与 score 累加阈值，分组 + 「恢复默认」；
  模型选择（embedding / 提取 LLM）只由模型 tab 写同一份 `config.json`；另含检索（可含 L4 归档）、
  手动新建 / 编辑（version 自增）/ 移入 L4、管道状态。

- **UI 是零依赖的 `runtime: ui` 插件：契约自持、只增不改，发现面发布 `ui_contract`**
  （**新增** `plugins/tree.ui.default/lib/io/protocol_contract.dart` 的 `uiContractVersion`、
  `plugins/tree.ui.default/lib/README.md` 不变量 4；
  [docs/pluginization/ui-pluginization.md](docs/pluginization/ui-pluginization.md) §4.1 路径表）：
  - UI 不 import 核心包：路径 / 帧名 / 终端与站点模型由它自己手写一份，
    `/api/meta.ui_contract`（`1.0`）是两侧唯一的版本握手；改名或改语义 = 换契约，
    必须换新路径或新帧名并升这个版本；
  - 一致性由 [ui_contract_blackbox_test.dart](packages/tree_core/test/ui_contract_blackbox_test.dart)
    钉住：流式 / 工具卡 / 终端 / 站点重连 / 插件面板五条链路，**全程字面量**驱动真核心 +
    真插件进程，且套件自检不得引用协议包常量；
  - 桌面仓根不再有 Flutter 工程：`flutter analyze / test / build` 一律在
    `plugins/tree.ui.default/` 执行；`tool/package_windows.dart` 用 `--ui-dir`
    （默认该目录）取界面源码与界面版本，安装包 / 核心 / loader 版本仍取桌面仓根 pubspec。

## [1.0.5+1] — 2026-11-02

### 断言变化（新增 / 修改的 README 不变量）

- **显示 / 详细两分：会话历史列表回显示行，重负载按 id 即查详情**
  （**新增** [docs/pluginization/agent_api_contract.md](docs/pluginization/agent_api_contract.md)
  总则 8 与表 1-3；新路由 `GET /api/conversations/{agentId}/messages/{messageId}`；
  [packages/tree_protocol/lib/src/api_paths.dart](packages/tree_protocol/lib/src/api_paths.dart)）：
  - 会话历史列表（`GET /api/conversations/{agentId}`）只回**显示行**（轻量形态，不含
    `tool_arguments` / `tool_result` 等重负载键）；工具行的一行正文由写入侧预生成的
    `preview` 承接（与 `toolLineValue` 同口径，规格 §3.1.2）；
  - 详情端点单条即查、无分页：**在途优先**（流式中的消息未完整落库时回缓存最新态），
    未命中回落会话库；agent / 消息不存在各回 404；
  - 路由基线：插件面 54→55、契约总面 94→95、前端可调用面 72→73（核心永久面 40 不变）
    ——由 [packages/tree_protocol/test/protocol_completeness_test.dart](packages/tree_protocol/test/protocol_completeness_test.dart)
    「委派契约」用例钉住。

  F1（存储层 Sembast 化）与 F4（中栏折叠组）均为实现层变化、未动任何断言，按口径不入册；
  溯源看 git 历史（插件仓 `be0b1b7`、主仓 `f9cc17a`）。

## [1.0.4+3] — 2026-10-18

### 断言变化（新增 / 修改的 README 不变量）

- **界面字体可调：字体族 + 字重落进 ThemeData.textTheme，字号仍是全局 textScaler**
  （**新增** [lib/ui/font_service.dart](lib/ui/font_service.dart)；
  [lib/main.dart](lib/main.dart) `_withUiFont`；设置页「界面字体」一节）：
  - 字体族四档（微软雅黑 / 系统默认 / 黑体 / 等宽 Consolas），系统默认**不指定**
    fontFamily（交给 Windows，不影响 Flutter 默认）；
  - 字重三档（常规 / 中等 / 加粗），按**相对 Material 默认的档位增量**整体抬档：
    null 字重按 w400 起算，标题一起抬（不会被压成正文粗细）。**出厂默认「中等」**
    ——用户 2026-10-18 试用反馈"目前感觉偏细"；
  - 两项都存 `shared_preferences`（`ui_font_family` / `ui_font_weight`，跨版本契约），
    认不出的值回落默认而不抛（load 在启动路径上）；
  - 字号仍由「文字大小」一节管（`textScaler`），与系统无障碍缩放叠加。
  - 用例：`test/font_service_test.dart`（默认值 / 认不出的值 / 幂等 / 持久化 /
    applyTo 的字体族与抬档映射）、`test/settings_font_test.dart`（渲染 / 点击写入 /
    选中态跟随）。

- **内置项不再在「已安装」栏单列：装进来后与自定义条目同一条命；E 的「停用 + 隐藏」整套撤掉**
  （**删除**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md)
  不变量 33「内置项的可见性交给盘」及 `ApiPaths.pluginBuiltinRestore` 的 `kept` 条目；
  [packages/tree_core/lib/src/plugin/plugin_config_store.dart](packages/tree_core/lib/src/plugin/plugin_config_store.dart)
  的 `hiddenBuiltinsKey` / `readHiddenBuiltins` / `setBuiltinHidden` 删除；
  `builtin_plugins.dart` 的播种去掉 hidden 跳过）：
  - 面板「已安装」栏由「内置插件（n）+ 自定义插件（n）」两组并为**单组「已安装插件（n）」**，
    只列真有条目的插件（内置与自定义同一种卡片、同一颗开关、同一套 编辑 / 删除 / 重启）；
    内置项"去哪儿装"交给「未安装」栏（发布仓库索引）。
  - `DELETE /api/plugin/configs/{id}` 对内置 id **不再特殊**：整条删掉 + 断开实例
    （与自定义项完全一致）；没落过条目的内置 id 如实 404。内置 id 的保护只剩**新增那一侧**
    （POST 不许自定义条目冒名内置 id，仍 400）。
  - `GET /api/plugin/builtins` 顶层不再递 `hidden_builtins`；
    `POST /api/plugin/builtins/{id}/restore` 端点删除。核心侧的
    `POST /api/plugin/builtins/{id}/enable|disable` 端点与其用例**保留**（不再有 UI 调用）。
  - 详情页管理区不再有「已隐藏」分支与「恢复显示」：内置项按 id 现查清单补
    `isBuiltin` / `resolution`，开关一并走 PATCH enabled。
  - 用例：`packages/tree_core/test/plugin_config_api_test.dart`（DELETE 同一条命 + 无条目
    内置 id 404 + 顶层无 hidden_builtins）、`plugin_config_store_test.dart` /
    `plugin_tool_define_self_updater_test.dart`（hidden 往返与不播种用例删除）、
    `test/plugin_panel_admin_test.dart`（单组 + 同一颗开关 + 普通删除确认框）、
    `test/plugin_detail_page_test.dart`。

- **右栏从"一根固定分栏"改成「窗口宿主」：设置 / 文件 / 详情 / 各内置页与插件面板槽位都是按需打开的窗口**
  （**新增** [lib/README.md](lib/README.md) 不变量 28；
  [lib/ui/widgets/right_panel_host.dart](lib/ui/widgets/right_panel_host.dart)、
  [lib/ui/pages/main_page.dart](lib/ui/pages/main_page.dart)；
  **用户 2026-10-18**：「右侧面板不要做那种固定的栏，改为窗口式，像 VS Studio 一样，把设置、文件查看、
  详情、etc 统一化，按需打开」）：
  - **右栏长期存在**：一个窗口都没开也还在（空态里一颗「打开窗口」按钮）；因此**没选中 agent 时**插件卡片
    点进的详情也有地方显示（旧形态下未选 agent 右栏是空白占位，详情无处落 —— 用户反馈的痛点）。
    「文件」窗在未选 agent 时显示「请先在左侧选择或创建一个 Agent」，其余窗口照常可用；
  - 顶栏是一排窗口 chip +「+」创建按钮 + 折叠按钮；**「+」是页内路由页**（不是 `Navigator.push` 全屏），
    可用窗口**5 列 × 4 行**网格排列、超过 20 个分页；点一项打开并聚焦，chip 可关闭；
  - **窗口种类由主页面算好传入**（`List<RightPanelEntry>`）：7 个内置（文件 / MCP 配置 / 模型信息 / 问题回复 /
    正在执行的 tool / 详情 / 设置）。片 E 起旧插件 `panel` 槽位（`lib/ui/widgets/plugin_ui_slots.dart`）已退役。
  - **「详情」窗**标了 `autoOpenOnSelection`：中栏选中工具 / 思考行、插件卡片 `DetailSelection.inject` 时
    **自动打开并聚焦**；
  - **设置**收进右栏「设置」窗（[SettingsPage](lib/ui/pages/settings_page.dart) 的 `embedded` 模式，不再
    `Navigator.push` 全屏、「重新显示新手引导」改走 `onReplayRequested` 回调）；
  - [FilePanel](lib/ui/widgets/file_panel.dart) 只剩「文件」窗身体（文件浏览 / Git / Todo），顶层页签撤掉；
    原先挂在顶层 Tab 栏的「重置系统提示词 / Spec」落到文件区工具条上，功能不丢；
  - 已打开的窗 `IndexedStack` **常挂**（切窗不重建，文件树展开态 / 查看器缓冲不丢）；
    `WorkspaceRefreshService.takeAreas()` 改由**主页面一个监听者**消费，再按区域透给「文件」窗与
    「正在执行的 tool」窗（"取走即清空"，两个监听者会互相抢）；
  - 用例：`test/right_panel_host_test.dart`（默认开窗 / 空态仍在 / 5 列分页 / 开窗关窗 / 注入详情自动开 /
    切窗常挂）、`test/plugin_ui_slots_test.dart`（插件面板作为窗口出现且更新即时生效）、
    `test/tool_runs_panel_test.dart`（打开窗才拉数据 + 顺序在详情之前）、
    `test/tool_row_detail_test.dart`（源钉：FilePanel 无顶层页签 / 详情是窗口且带工作空间 /
    选中自动开窗 + 右栏收着就展开）、`test/main_page_center_collapse_test.dart`（折叠键改到窗口顶栏）。

- **右栏窗口化试用反馈第二批（用户 2026-10-19，六条）**（**修改** [lib/README.md](lib/README.md)
  不变量 16 ⑧/⑩ 与不变量 28；[lib/ui/widgets/right_panel_host.dart](lib/ui/widgets/right_panel_host.dart)、
  [lib/ui/widgets/file_panel.dart](lib/ui/widgets/file_panel.dart)、[lib/ui/widgets/file_viewer.dart](lib/ui/widgets/file_viewer.dart)、
  [lib/ui/widgets/thinking_card.dart](lib/ui/widgets/thinking_card.dart)、[lib/ui/pages/main_page.dart](lib/ui/pages/main_page.dart)）：
  - **窗口 chip 行常显横向滑动条**（`right-panel-chip-scrollbar`），鼠标滚轮竖直滚动**映射成横向翻页**——
    开的窗口多了也不会把后面的 chip 与关闭键顶出视野；**chip 字重跟随界面字重设置**（从 `DefaultTextStyle`
    派生，不再写死 w400/w600）——用户：「窗口标签栏被挡住了，需增加滑动条。而且窗口文字粗细似乎不受设置影响」；
  - **「文件」窗支持多文件同时存在**（tab 条）：打开的文件排成 tab，点树 / 点 tab 都能切；一个文档一份
    `EditorBuffer`，切 tab 不丢改动，没有 tab 再引用才释放；**分屏仍是"当前文件再开一个视图"**（两侧共享同一
    缓冲）——推翻旧的"单文件 + 最多两个窗格"模型（用户：「支持多文件同时存在（目前仅支持单文件+二分屏）」）；
  - **「Git 历史」/「Todo」从文件窗移出、各归一独立窗口**（右栏内置窗口 7 → 9 个）（用户：「移除文件浏览
    窗口内的 git 与 todo」「增加 todo 的单独窗口」）；
  - **窗口尺寸过窄时右栏自动折叠**（可用宽度跨越 **1120px** 阈值那一下动作）：变窄自动收、变宽只对**自动收的**
    自动展开，用户手动收的不抢着开（用户：「窗口尺寸过小时自动折叠」）；
  - **「文件」窗的 markdown 预览改用真渲染器**（`flutter_markdown_plus` 的 `MarkdownBody`，与中栏消息同源；
    删掉自绘 `_MarkdownRenderer`）：代码块 / 表格 / 引用等内置块正常渲染（用户：「内置代码块、表格等无法正常渲染」）；
  - **思考条摘要去斜体**，与工具调用条一致（用户：「思考条目上的文字是斜体，改为与其他工具调用条一致」）。
  - 用例：`test/right_panel_host_test.dart`（chip 行常显滑动条 + 滚轮横向翻、chip 字重跟随主题）、
    `test/main_page_center_collapse_test.dart`（缩窄跨阈值右栏自动折叠 / 恢复自动展开 / 手动收的不被自动打开）、
    `test/file_editor_test.dart` 与 `test/file_tree_viewer_sync_test.dart`（多文件 tab：切 tab 不丢内容、关一个还有别的）、
    `test/split_panes_test.dart`（源钉：`_openFiles` / `_buffers` / 分屏是同文件第二视图 / `_releaseBuffer`）、
    `test/tool_row_detail_test.dart`（源钉：文件窗无 Git/Todo 子 Tab、git/todo 独立窗口、chip 滑动条、真 markdown 渲染器）、
    `test/message_stream_style_test.dart`（思考条不斜体）。

- **查看器旧头部退场：文件级动作右键 tab；查看器滚动条常驻（用户 2026-10-19，两条）**
  （**修改** [lib/README.md](lib/README.md) 不变量 16 ⑧/⑩；[lib/ui/widgets/file_viewer.dart](lib/ui/widgets/file_viewer.dart)、
  [lib/ui/widgets/file_panel.dart](lib/ui/widgets/file_panel.dart)）：
  - 多文件 tab 条上已有文件名，[FileViewer](lib/ui/widgets/file_viewer.dart) 的旧头部（返回 / 文件名 / 路径 /
    语言标签 / 保存 / 预览源码 / 复制 / 下载 / 刷新）**整个去掉**（用户：「文件浏览页有一个标签了，旧的就可以
    去掉了（相应功能右键标签）」）：预览/源码、复制、重新加载（放弃未保存的改动）、保存收进 **tab 右键菜单**
    （活动文件才有这些条目——动作要落在挂载着的查看器 state 上；保存只在有改动时出现），下载与关闭对
    **任何** tab 都可用；未保存的改动改为 **tab 上的小圆点**（`ListenableBuilder` 听共享缓冲），保存失败
    一律 SnackBar 可见（静默自动保存失败也不静默）；
  - 查看器内容区（Markdown / SVG 预览、只读正文、编辑正文）包**常驻滚动条**（`Scrollbar(thumbVisibility: true)`，
    桌面端滚动条不自动出现）——用户：「还有这个为什么又没给滑动条」。
  - 用例：`test/file_editor_test.dart`（右键 tab 真点击：切到源码 / 保存真发 PUT / 重新加载回到盘上那份 /
    关闭；未保存圆点亮灭；关 tab 的静默写回与取消确认；保存失败只剩 SnackBar）、
    `test/file_tree_viewer_sync_test.dart`（端到端不受影响）、`test/split_panes_test.dart`（源钉）。

- **文件视图第三批：长文件懒加载、顶栏收敛成一条、tab 对标标准编辑器、「+」跟随最后一个 chip（用户 2026-10-19，四条）**
  （**修改** [lib/README.md](lib/README.md) 不变量 12（行号槽增量测量）、不变量 16 ⑧/⑪、不变量 28；
  [lib/ui/services/code_gutter_layout.dart](lib/ui/services/code_gutter_layout.dart)、
  [lib/ui/widgets/file_viewer.dart](lib/ui/widgets/file_viewer.dart)、
  [lib/ui/widgets/file_panel.dart](lib/ui/widgets/file_panel.dart)、
  [lib/ui/widgets/right_panel_host.dart](lib/ui/widgets/right_panel_host.dart)）：
  - **长文件懒加载**（用户：「2000 行的文件加载就要卡几秒了（长文件甚至崩溃）」「文件改为懒加载」）：行号槽原本
    把**全篇**逻辑行各 `TextPainter.layout` 一次（2000 行 = 2000 次同步布局）压在打开那一帧，且可编辑时**每敲一个键**
    都重来一遍——新增 `CodeGutterMeasurer` 做**按需增量测量**（只量到看得见的那一段、往下滚才继续）；`CodeGutterLayout.compute`
    保留为"一次量完"入口（测试用）。同时把行号槽宽度里的 `text.split('\n')`（每次重建分配一个 O(行数) 列表）
    换成手数换行符；
  - **顶栏收敛成一条**（用户：「各类框格导致大量空间被浪费」「文件标签在中间也不合理」）：旧的标题行 36 + tab 30 +
    查看器工具条 32 + 两条分隔线（≈100px）合并为**一条 32px**——左段是**铺满整宽**的 tab 条（无文件时退回标题），
    右段是工作空间动作与视图动作；
  - **tab 对标标准代码编辑器**（用户：「标签对标标准解释器」）：扁平矩形（去掉圆角胶囊），活动 tab 顶部一条
    **2px 主色细条** + 用正文底色与下方内容连成一片，非活动 tab 融进顶栏、相邻 tab 间一条竖直分隔线；key 不变；
  - **「+」跟随最后一个 chip**（用户：「窗口的「+」固定在右侧不够人性」）：把「+」移进 chip 那条横向滚动行、
    排在 chips 之后（标签多时随视图一起滚），不再隔着半屏钉在最右；折叠键仍钉最右。
  - 用例：`test/code_gutter_layout_test.dart`（增量测量量到目标高就停 / 与一次量完逐行等价）、
    `test/right_panel_host_test.dart`（「+」紧跟在最后一个 chip 之后、不贴右端）、
    `test/file_editor_test.dart` 与 `test/file_tree_viewer_sync_test.dart`（行号槽与文件窗端到端不受影响）。

- **插件发布源从"只有 GitHub"改成"有序多源（Gitee 优先、GitHub 兜底），逐源回退且来源如实标出"**
  （**修改**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md)
  不变量 29「离线不许看起来像最新」一段；用户 2026-10-20：「关键是你是否支持了从 gitee 下载插件」）：
  - 新增 `PluginReleaseSource`（坐标 + REST 基址 + 令牌的**鉴权形式** + Accept 头，做成**数据**
    而不是请求处的平台分支）与 `defaultPluginReleaseSources`；默认顺序 **Gitee → GitHub**，
    `TREE_PLUGIN_RELEASE_ORDER` 可改、认不出的 key 回落默认，token 走 `GITEE_TOKEN` / `GITHUB_TOKEN`；
  - `refresh()` **逐源尝试、第一个通的胜出**并把 `source` 写进回包（面板「本次来源 X」），
    全部失败时把**各源原因**都报出来（"Gitee 不通、GitHub 限流"不是笼统的"刷新失败"）；
    索引缓存另记 `release-source.txt`，`install` 查资产时**优先回同一个源**（两边的 tag 未必同步）；
  - 单次 HTTP 加 **30 秒超时**（建连 + 读响应 + 收流）：被墙的源必须能变成"这条链不通"，
    而不是让面板永远转圈；HTTP 失败文案**去 GitHub 化**（403/429/401/404 按**当前源**说）。
  - 用例：`packages/tree_core/test/plugin_downloader_test.dart`（新增 7：逐源回退与全失败、
    源顺序解析与默认清单、来源带进回包、真实 socket 上的读超时）。

## [1.0.4+2] — 2026-10-18

### 断言变化（新增 / 修改的 README 不变量）

- **卸载一条插件有了自己的端点与四段顺序；内置项卸载 = 删文件 + 条目保留停用**
  （**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md)
  不变量 32「卸载 = 四段顺序，内置项只落『停用』；换文件闸门的等待有预算、照旧不 kill」；
  `ApiPaths.pluginReleaseUninstall`）：`POST /api/plugin/release/{id}/uninstall` 按
  **停用 → 等退出确认（不强杀）→ 删 `plugins/` 里的文件 → 落盘条目**四段走，闸门等不到
  退出就 400 + 可读原因、磁盘一个字节都不动。内置项只落最后一步的分岔：删文件但条目
  **保留并置 `enabled: false`**（回到“待从仓库装”那一格，不从面板消失）；自定义 /
  从仓库装的条目整条删掉。删除范围是三来源并集（索引 `files[].target` ∪ 内置成品名 ∪
  条目指进 `plugins/` 的路径），**目录外的解释器绝不碰**；半删也照常落盘条目，失败逐个
  列在回包里。

- **换文件闸门的等待加了预算：install/uninstall 不再可能永不回包**（**修改**同一不变量
  32 的“闸门等待有预算”款；[packages/tree_core/lib/src/plugin/plugin_bus.dart](packages/tree_core/lib/src/plugin/plugin_bus.dart)
  `quiesceForSwap`，遗留问题，随卸载一并修）：原实现只等「退出确认 / 心跳判失活」两条腿，
  而任何入站报文都 `recordBeat()` ⇒ 一个“话多但不退”的进程既永不判失活、也永不退出，
  闸门无限等、HTTP 调用侧没有任何可读回包（真机现象：正在运行的内置 id 从仓库更新时
  install 挂住不返回）。现在按 `staleWindow + interval`（由判活参数派生）加第三条腿，
  到期回可读拒绝、**照样不 kill**——D8 拦的是“按时长杀进程”，不是“按时长放弃等待”。

- **保护规则收窄为「不许盖别人的成品，自己的条目自己可更新」；`source` 回归纯展示键**
  （**修改** [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md)
  不变量 29：原「内置 id 只在本机带着它那一份成品时不给覆盖」+「随包的文件名也不给盖」
  两条款）：归属改按 **id** 判 —— `_readEntry` 里 `files[].target` 撞上 `protectedFileNames()`
  （本机存在的内置成品名）时，只有 `target` 正是这个 id 自己那件成品才放行，撞的是
  别人的才整条跳过。旧判据的两半各挡错了对象：`source: release` 豁免让 release 装过的
  文件对所有第三方敞开（挡轻了），`shipsOwnArtifact(id)` 对内置 id 一律 400 把“从仓库
  更新自己”挡死（挡重了，而那是缺成品的内置项唯一启用路径）——两者连同 400 拦截一并
  删除，`source` / `repo_version` 从此任何行为路径都不读（出处：
  [docs/plugin-development.md](docs/plugin-development.md) 同段口径）。

- **内置项卡片与详情页长出「从仓库装它 / 从仓库更新」按钮**（随不变量 29 收窄而来，
  同一份断言的界面面）：缺成品时文案「从仓库装它」、已装/有更新时「从仓库更新」；点击
  **先自动刷新索引再 install**，索引里没有这一条、刷新失败、安装被闸门拦住都把原因
  **就地**写在按钮下方（不只是一条转瞬即逝的 snack）。

- **插件面板拆三栏（未安装 / 已安装 / 站点），发布索引进页面后台自动拉——覆盖阶段 5
  「面板打开不联网」那条定稿**（用户 2026-10-18 拍板）：核心 `GET /api/plugin/release`
  仍只读缓存、一个 URL 都不碰（不变量 29 的“读列表不联网”款**不变**），变的是前端
  **不再等用户点「刷新」**：
  - **三栏**：默认停在「未安装」；「未安装」= release 索引条目 + 「添加自定义插件」入口，
    按**名字 / id** 可检索（只过滤条目行，来源行 / 错误 / 索引路径 / skipped 不随检索消失）；
    「已安装」= 开关与配置 + 插件实例 + 看门狗；「站点」= 四类站点。
  - **进页面后台自动拉一次**：先读缓存立刻可看（拉期间显示缓存那份 + `online:false`），
    首帧后再后台 refresh——**失败不阻塞、不转全屏圈、也不弹 snack**（原因写进区块内联行）；
    手动点「刷新」失败照旧弹 snack。降级口径与核心回包不变量 29 的 `cached` 款一致。
  - 用例：`test/plugin_panel_admin_test.dart` 原「面板打开只读本地缓存（不联网）」用例
    **改写**为“先读缓存、再后台拉”，新增三栏归属 / 检索 / 后台失败降级 3 条；
    `test/plugin_panel_test.dart`、`test/plugin_detail_page_test.dart` 站点与实例断言
    按栏归属切栏后原样保留。

- **详情页不再全屏 push，改为注入右栏 DetailPanel 兼职显示；详情页长出管理按钮**（用户
  2026-10-18 定稿 C）：
  - **注入而非路由**：`DetailSelection` 新增注入态（与消息选中互斥，任一被选中即顶掉另一），
    `DetailPanel` 有注入时整格直接返回那一页；面板 `_push` 从 `Navigator.push` 改为
    `inject`。注入态没有路由可返回 ⇒ 两个详情页的 AppBar 都给了显式关闭按钮（× = clear）。
    侧栏/右栏的 `_onDetailSelected` 改双判空（有注入也切到详情格并展开右栏）。
  - **插件页管理按钮区**（启用 / 停用 · 重启 · 热重启 · 编辑 · 卸载）：启用停用按身份分流
    （内置走 enable/disable 端点、自定义走 PATCH `enabled`）；编辑**交回面板开同一个
    [PluginEditorDialog]**（字段校验与拉起进程的二次确认只有一处实现，页面不复述）；
    卸载先弹确认，成功后 clear 掉这一页（条目没了、页面失去对象），核心拒了（等不到退出
    确认）就把原因**就地**写在按钮下方。写成功后面板重拉清单/快照并**重新注入**本页，
    构造器按 id 重查当前清单——详情不停在写之前的旧条目上。
  - **站点页新增启用 / 停用开关**（默认启用，缺键即启用）：只发 `enabled` 单键（局部 PATCH），
    用核心回的改后详情当场翻面；与「禁用订阅者」是两层开关（一个关站点、一个关某订阅者的
    投递），互不覆盖。`PluginStationInfo` 补 `enabled` 解析（旧核心缺键 = 启用）。
  - **文件头口径同步**：PluginDetailPage「插件页仍然只读」、StationDetailPage「三条写口径」
    都已不成立，改写为 C 起的管理台口径（站点页补第四条写面，注明是哪两层开关）。
  - 内置项空条目时管理区提示改为指路「发布仓库」（内置项**不随主包**，成品从仓库拉，
    装好条目落盘才有开关与卸载）。
  - 用例：`test/plugin_detail_page_test.dart` harness 改为**面板与 DetailPanel 并排**，
    新增注入/关闭、管理按钮请求形状（含内置分流）、卸载确认与失败就地显示、站点开关
    6 条；原“点进详情”用例因面板不再被全屏路由遮住，重复文案的断言按详情页范围收窄。

- **文案批（D，用户 2026-10-18 定稿）：四句在“成品不随主包”后说了假话 / 说错了对象的话**
  （均无断言面变化，`dart analyze` / `flutter analyze` / 两包全量测试按基线全绿）：
  - **核心解析失败话术**（[packages/tree_core/lib/src/plugin/builtin_plugins.dart](packages/tree_core/lib/src/plugin/builtin_plugins.dart)
    `resolve()` 两条 failed 原因）：原句“发行包应当把 … 放在 plugins/（tool/package_windows.dart
    已包含这一步）”在 S4 之后是**假话**（打包已不带插件成品）——改为指真路：
    “成品不随安装包：去「插件」页的「从发布仓库更新」装它，装完回来打开开关”，
    开发态的 build_*.dart 提示保留；查找路径（诊断信息）原样在前。
  - **内置 spec 描述里的“随包二进制”**（同文件 `specs` 四条 description + 两条无日期注释）：
    统一改成「Dart 二进制，不随主包、成品从发布仓库装」——描述是给 agent 与用户看的，
    “随包”在新分发方式下不指任何东西（带日期的历史注释不动）。
  - **release 空提示改说给装机用户**（[lib/ui/widgets/plugin_panel.dart](lib/ui/widgets/plugin_panel.dart)
    「从发布仓库更新」的空态）：原句“发布时要把 plugin-index.json 与各插件文件一起传到
    release”是**对发布者说的话**，摆在装机用户界面上读起来像让人自己去传——改为
    “要等发布方把 … 传到 release；传完点「刷新」就能看见”。
  - **S5 指引补“先点刷新”**（[tool/package_windows.dart](tool/package_windows.dart)
    `使用说明.txt` 的「内置插件」段）：装的路径原话“点刷新 … 再装它”补成“**先**点刷新
    （拉 tree-plugins 仓库的 release 成品）再装它”，步骤顺序说得不含糊。

- **内置项可见性交给盘：DELETE 对内置项改为「停用 + 隐藏」，`hidden_builtins` 里的 id 不播种**
  （**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md)
  不变量 33「内置项的可见性交给盘」；用户 2026-10-18 定稿 E）：
  - **`DELETE /api/plugin/configs/{id}` 对内置项不再 400**：停用（条目保留置
    `enabled: false`）⇒ id 记进 `plugins.yaml` **顶层 `hidden_builtins`** ⇒ 200 回
    `hidden: true`；成品文件一个不碰，**没落过条目的内置 id 也 200**（只隐藏、不凭空造
    条目），未知 id 照旧 404，自定义条目整条删除不变。
  - **`GET /api/plugin/builtins` 顶层递 `hidden_builtins`，面板只列未隐藏项**：隐藏项仍带
    完整数据留在 `builtins` 里（名字 / 说明 / 解析），面板主列表过滤它们，另设「已隐藏（N）」
    段承接找回入口；内置卡片的「删除」按钮是这次的触发点（确认框写明藏到哪、怎么回来）。
  - **详情页给「恢复显示」**（`POST /api/plugin/builtins/{pluginId}/restore`，`ApiPaths.
    pluginBuiltinRestore` 入 `kept`）：只摘 id，**条目与开关一个字不动**（恢复显示 ≠ 重新
    打开）；隐藏态的管理区只渲染这一颗按钮，恢复成功面板重拉后自动换回正常按钮。
  - **不播种**：[seedDefaultEnabledBuiltins] 命中 hidden 名单的一律跳过（面板都不列它了，
    落一条只会“越藏越深”），摘掉名单后照常播。
  - 用例：`plugin_config_api_test.dart`（原「删除被拒 400」用例改写为三端点 + 无条目内置
    项 + 404 共 6 段）、`plugin_config_store_test.dart`（名单往返）、
    `plugin_tool_define_self_updater_test.dart`（不播种 ⑤）、
    `test/plugin_panel_admin_test.dart`（删除确认框 / 「已隐藏」段）、
    `test/plugin_detail_page_test.dart`（隐藏态只留恢复按钮）。

## [1.0.4+1] — 2026-10-18

### 断言变化（新增 / 修改的 README 不变量）

- **“内置项不给装”的判据从「清单」改成「本机事实”**（**修改**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md)
  不变量“内置 id 只在本机带着它那一份成品时不给覆盖”与“随包的文件名也不给盖”；
  [docs/plugin-development.md](docs/plugin-development.md) §发布仓库）：插件成品从不在安装包
  里之后，“清单项 = 随包成品”不再成立。旧判据直接把内置 id 锁死：新装机上那些条目
  **既开不了（没有 exe）又装不上（被内置身份挡住）**，而面板上只看得见一个弹不开的开关。
  - `BuiltinPluginCatalog.protectedFileNames()`（从 `specs` 推导）**删除**；判据移到
    `PluginDownloader.protectedFileNames()`，只看两个本机事实：文件在 `plugins/` 里存在
    **且** 该 id 的条目没标 `source: release`。后一半不能省：随包成品与装进来的成品住在
    **同一个目录**，只看“在不在”会把上一次刚装好的那条也变成受保护 ⇒ 从此它自己再也
    更新不了（把保护做成死锁）。`core_server` 的“撞内置 id”改用 `shipsOwnArtifact(id)`，
    两道防线共用同一份事实与同一个平台口径（不在路由层再拼一次 `.exe`——那是第二个
    “两边对不上谁也不报错”的假绿面）。
  - **`source` 多了一个行为读者**：两边文档原先都写“行为一律不读来源标记”，现在改成
    “基本只是展示，**只有受保护名这一处例外**”。手工抹掉它不改坏运行，只会让那条重新
    变成“核心自带的那一份”，代价是再装一次。
  - 从 release 装一个内置 id 时，**`builtin: true` 跟着条目走**（路由层回写）。丢了它面板
    就把内置项当自定义项，而 `migrateBuiltinEntries` 从此不再管这条 ⇒ 下一次内置换代没人
    替这位用户改命令（“配置看上去正常但起不来”那一类最难查的坑）。
  - **首启动播种不需要改**：`seedDefaultEnabledBuiltins` 本来就先 `resolve(spec)`、产物解
    不开就跳过并留一行——所以 `defaultEnabled: true` 保持原样（用户 2026-10-10 的拍板未被
    覆盖），新装机也不会播出一条“开着却没有文件”的条目。

- **内置项“本机没有成品”是一种状态，不是故障**（**新增**文案与 widget 用例
  [lib/ui/widgets/plugin_panel.dart](lib/ui/widgets/plugin_panel.dart) `_builtinCard`、
  [test/plugin_panel_admin_test.dart](test/plugin_panel_admin_test.dart)）：成品不随包之后，
  新装机上每一项内置插件都是`resolution.ok=false`。以前面板只给一行红色的
  “运行时未就绪：在 … 找不到 tree_xxx.exe”——读起来像装坏了，而用户真正需要的是一句
  “去下面「从发布仓库更新」装它”。现在两条都显示：**指引行**（`plugin-builtin-needs-repo-<id>`，
  非错误色）+ **原始错误**（它列了查找路径，是诊断信息，不能拿指引替掉）。
  用例钉了三件事：① 解析不到 ⇒ 指引出现；② 指引里的**节名必须与面板实际标题一致**
  （“从发布仓库更新”写错名字等于指引到一个不存在的地方）；③ 成品在 ⇒ 不许出现这一行。
  便携包说明（`使用说明.txt` 的「内置插件」段）与“重新解析”按钮的 tooltip 跟着改口径。
  - 写用例时踩到一条通用的坑（已写进注释）：同一个位置的同类 widget 在第二次
    `pumpWidget` 时**复用 State**，而面板只在 `initState` 拉数据 ⇒ 同一个 `testWidgets` 里
    连 pump 两次会拿旧状态断言（实测假红）。正/反两种夹具宜拆成两条用例。

- **安装包不再带插件成品；`plugins/` 只许有文档**（**新增**自检
  [tool/package_windows.dart](tool/package_windows.dart) `_assertNoBundledPluginBinaries`，
  并**删除**②d 的插件分支 / ②e `_copySelfUpdaterArtifacts` / ②f `_copyRepoPluginArtifacts`；
  用户 2026-10-18 指令）：插件成品只有一个出路——tree-plugins 的 release，装机后由用户在
  面板上“从仓库装”。
  - 为什么不是“删掉那三步拷贝”就完事：随包成品与“从仓库装”的成品住在**同一个目录**，
    一旦哪里又拷进去，它就会被 S3 那层保护当成“核心自带的那一份”⇒ 用户装的那版
    **永远更新不到新版**，而现象只是“更新按钮按了没反应”。所以判据写成**抛错**而不是注释。
  - ②d 保留的只有 `agents/tree_agent-linux-*`：它们**不是插件成品**，是被连出去之后在
    **远端机器**上跑的执行体，用户不会去面板上装它们。
  - **自检顺手抓出一个真东西**（实测）：`releaseDir` 从不清空、`flutter build` 也不清，
    而 Inno 的 `[Files]` 是整目录递归通配 —— 默认目录里还留着上个时代的 4 个 `.py`
    （打包链 2026-10-17 起就不再产 Python）与一个 8.8 MB 的 `tree_ssh_executor.exe`，
    不加这一条它们会原样跟着进 zip 与安装包。判据因此连 `.py`/`.pyc` 一起拦，
    且**只报不删**（`--release-dir` 可以指向用户装好的目录）。
  - 跑出来的证据：同一条 `--skip-build --no-zip` 命令先**红**（点名 5 个残留带体积）、
    清理后**绿**（exit=0，“插件成品：确认不在包里”），并且那一次的核心握手自检（含优雅退出）
    也在同一份日志里。

- **插件源码的家在插件仓；那份合同现在有三个读者**（**新增**
  [packages/tree_protocol/test/plugin_repo_contract_test.dart](packages/tree_protocol/test/plugin_repo_contract_test.dart)、
  [plugins/_kit/plugin_kit.dart](plugins/_kit/plugin_kit.dart)、
  [tool/build_plugins.dart](tool/build_plugins.dart)；阶段 9：示例插件从 Python 脚本迁为 Dart 成品）：
  - **字段纪律不再只住在两端**：`plugin.json` 的校验以前只有发布方与装机端（`PluginDownloader`）
    两个读者；现在多了**源码自己**这一道（id = 目录名、三段版本、`command` ∈ `files`、
    `files` 必须纯文件名、值域只许列出的那几个、id 与 command 都不得重复）。两边各说各话的
    现场表现是"面板列不出来"或"装上去起不来"，两边都难归因。
  - **骨架那张方法名表必须逐个已登记**：插件要零核心依赖（不能 `import package:tree_protocol`），
    所以 `plugins/_kit/plugin_kit.dart` 自带一张方法名常量表——代价由用例兜住：表里每个值都
    必须在 `PluginRpcMethods.all` 里（转储/取回那两条是**执行站命令名**、不是 method，按 D10 分开设域）。
  - **`runtime: binary` 必须有 `<id>_plugin.dart` 入口**：构建脚本按约定找它；找不到以前会
    以"跳过"的形式静默过去，现在源码侧用例直接红。
  - **`_kit` / `release` 不是插件**：没 `plugin.json` ⇒ 合同里就该被跳过；被当成插件就会被
    装机端列进清单（那个条目永远起不来）。
  - 一个插件一个文件、**管道只一份**：`hello` / `ping` / `tools/list` / 异常收敛 / `suspend` 转储
    全在骨架里（旧示例是五个各抄一份读循环，那五条副本在不同示例里以不同方式漂）。
  - **产物必须自检过**：`tool/build_plugins.dart` 编译完立即跑 `<exe> --selftest`，非 0 就整个
    构建失败——"能编译"不等于"协议对"，而协议错在用户机器上的表现是"插件起不来"。
    （本条后半句写于成品还进包时：**成品现在不进安装包**，`build/plugins/plugin-index.json`
    只交给发布仓库那条路读，打包链反过来自检“包里不许有成品”，见上面那条。）
  - **取回只能由核心的 `hello` 点名触发**（**修改** [docs/plugin-development.md](docs/plugin-development.md) §6.5 第 5 步）：
    骨架只在 hello 的 params 带了 `resume_dump_id` 时下一次 `plugin.stateFetch`。因为**取回就是消费**
    （`statePool.take`，一份只喂一世），而键按 `pluginId` + 核心算的代际认（不接受插件指定）——
    没点名自己去取，多实例插件里先抢到的那一个会让真正该续的那一世只拿得到 `has_snapshot:false`。
    旧的 Python 示例是无条件取回；现在这条由自检钉住（"没有 resume_dump_id ⇒ 不下 stateFetch"）。
  - **骨架里每一张名字表都要有真源**：`M` 对 `PluginRpcMethods.all`、`Ui` 对
    `nonProtocolPluginMethodLiterals`（`ui/manifest` / `ui/update` 是插件 UI 帧的约定 method，
    家另在 `PluginUiFrameType`，**故意不在** RPC 登记面）、`kUiViewTypes` 对 `PluginUiViewType.all`。
    两张表拿同一个名字 = 两边谁也不信谁；控件集清单漂了的现场表现是"面板报了个未知类型"，
    而插件自己看到的是"声明成功了"。
  - **`runtime: binary` 的内置插件换了代，老落盘配置必须启动期重写**（**新增**
    [packages/tree_core/lib/src/plugin/builtin_plugins.dart](packages/tree_core/lib/src/plugin/builtin_plugins.dart)
    `migrateBuiltinEntries`、
    [packages/tree_core/test/builtin_entry_migration_test.dart](packages/tree_core/test/builtin_entry_migration_test.dart)）：
    `plugins.yaml` 存的是**解析后的** command/args（只有面板拨开关才会重写），所以清单从
    `python + compact_plugin.py` 改成 `tree_compact` 之后，老用户那条仍指向一个已经不在包里的
    `.py`——表现是“上下文压缩突然起不来”，而配置看上去完全正常（归因要穿过落盘配置 / 打包
    清单 / 发布索引三处）。迁移的四条口径都是**少改**：只动 `builtin: true` 的条目、只处理清单
    已是 binary 的这一代（python→python 的重写会白白在开机时探一遍解释器）、命令已是目标二进制
    就什么都不做（**幂等**：每次开机都跑，不能每次改用户的文件）、解析失败则保持现状并留一行。
    迁移的是命令，不是开关：用户的 `enabled` 与 `env` 原样保留。
  - **`--only` 不得把发布索引截成一条**（**修改** [tool/build_plugins.dart](tool/build_plugins.dart)）：
    `build/plugins/plugin-index.json` 就是发布合同本体，装机端拿它列可装清单——以前单编一个插件
    会写出一份只有一条的索引，其余插件从市场上“突然消失”，而原因藏在一次本地开发构建里。现在
    `--only` 与旧索引**按 id 合并**（全量构建仍不合并：仓里删掉的插件必须从索引消失，留着就是幽灵条目）。
  - **抢救摘要那段尾逗号修复以前是坏的**（实现事实，但由自检当场抓出）：Dart 的
    `String.replaceAll(Pattern, String)` **不展开** `$1`（把 `$1` 当字面量插回去），所以
    `{…,}` 会被“修”成 `{…$1`——看着像走通了 salvage 分支，实际把 json 越修越坏。改用
    `replaceAllMapped` 并由自检钉住（“本地能修好就不该再调模型”那一条）。这也是“产物必须跑
    真代码自检”的理由之一：它不需要真核心，却能拓住一个静默错误的分支。
  - 迁移已全部收完：**`minimal`、`suspendable`、`terminal_probe`、`compact` 与 `sample` 五个
    都在插件仓（Dart）**，桌面仓的 `examples/plugins/` 目录**整个删除**（最后一份 Python 示例
    迁完就没有东西住在那里了；分片迁移是为了每个切片能单独回滚）。随之两条口径：
    **随包产物只从 `build/plugins/` 出来**（`BuiltinPluginCatalog.scriptRoots()` 不再把示例目录
    当回退——失败信息里不许列一个查不到的地点，由
    [packages/tree_core/test/builtin_plugin_script_roots_test.dart](packages/tree_core/test/builtin_plugin_script_roots_test.dart)
    钉住）；**打包链不再产 Python 文件**（`tool/package_windows.dart` 的 ②c 从“整目录拷示例 +
    过滤 `__pycache__`/`*.pyc`”缩成只拷指南；成品也不再进包，见本节首条）。
  - **插件文档的候选面不许认祖先目录里的泛化文件名**（**修改**
    [lib/app_version.dart](lib/app_version.dart) `PluginDocs`、
    [test/version_info_test.dart](test/version_info_test.dart)）：删掉 `examples/plugins` 那一档后，
    **不顺手**换成“向上认 `<祖先>/plugins/README.md`”——`<仓根>/build/plugins/` 同样是祖先目录里的
    `plugins/`，认它等于把“只认 `plugin-development.md` 这个专有文件名”那条既有纪律重新打开
    （当初就是 Flutter SDK 自带的 `flutter/docs/README.md` 会把用户送到无关文档上）。
  - **执行站命令失败时 payload 必须跟着异常一起走**（**修改**
    [plugins/_kit/plugin_kit.dart](plugins/_kit/plugin_kit.dart) `CmdFailureException`）：核心对
    `llm.call` 的口径是 `StationCommandOutcome.failedWith(error, payload)`——“调用失败”也带着
    `text` / `error_kind` / `truncated_suspect`（known-issues #31）。以前 `command()` 只把 error
    包成异常，
    payload 就在这一跳被丢掉，结局是插件报“原文 0 字”当场弃权、把已经付费的那次总结整包扔掉
    （真进程用例 `compact_plugin_e2e_test.dart` 把它钉住了：那三条抢救用例到此才跑得绿）。
  - 计数：tree_protocol 门禁 44 → **49**（新增 5 条源码侧合同用例；扫描面 += `plugins`，并
    跟示例目录一起删掉 `examples/plugins` 那一条——门禁对不存在的扫描面是显式失败）；
    tree_core 1455 → **1463**（新增 7 条换代迁移用例 + 1 条 sample 清单用例）；
    插件自检 minimal 9 条 + suspendable 16 条 + terminal_probe 77 条 + compact 194 条 +
    **sample 215 条**（都是假核心，跑的是与成品 exe 同一个 `run()`）；四份 sample/compact
    真进程用例现在都跑插件仓的 Dart 源码入口（以前本机没 Python 就整组静默跳过）。
- **整轮接管只能夺「编排」，不能夺「写」**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 31、
  [docs/plugin-development.md](docs/plugin-development.md) §5.6、
  [docs/architecture.md](docs/architecture.md) 组件表）（用户 2026-10-17 checklist 第 4 项
  「tool loop 是否支持插件化」；plan 阶段 8）：
  - **内置点位 34 → 35**（中转 11 → **12**，预建 32 → **33**，快照 34 → **35**）：新增中转站
    `system.relay.loop.run`（别名 `loop.run`，唯一订阅者）。它与 `llm.handle` 的分界是这条断言的
    核心——**handle 只交一跳**（第几跳、工具怎么排、何时收尾仍由核心定），**loop.run 交整轮**
    （一条用户消息 = 一个 run，循环形状归接管者）。分流发生在**上下文装配完、进入内置
    `LlmSession` 之前**那一次（不是每跳一次）；无人接管 ⇒ 内置 loop 逐字不变，且引擎与
    `LlmSession` 都不认识插件总线（只多一个 `AgentLoopHandler?` 槽，由
    `CoreServer._wirePluginRelayPoints` 赋值）。
  - **接管信号只有一个**：回 `{stream: true}`（与 `llm.handle` 同一约定，**不另外发明**一套
    「还必须带 `taken: true`」）；不回 / 明确 `taken: false` / 只回整包 ⇒ 都按未接管走内置 loop，
    但**每一种都留下一行说明**——「我装了插件为什么没生效」不能变成零线索的悬案。
  - **写侧不可剥**：落库、`tool_start` / `tool_end` 卡片、用量账本、取消与判死全部仍在核心。
    卡片由**核心**从执行站 `tool.call` 那一条唯一入口播（接管者回带 `run_id` ⇒ 走同一套
    `tool.pre` / `tool.post` / `tool.timeout` / 审批 / 台账），所以「插件自实现 loop 会绕过核心
    站点」这条风险是被路径本身堵住的；接管者往事件流里直接推 `tool_call` 增量**不产生任何
    历史**（只留一行日志告诉它该走哪条路）。接管期间同一会话的 `agent.message` **被拒**——
    不开第二条写入口，否则就是双写历史。
  - **孤儿行为当场拒**：`tool.call` 带的 `run_id` 不在册（这一轮已收尾 / 属于别的插件 / 从未
    接管）⇒ 这次调用**失败并给可读原因**，不是「工具照跑但卡片丢了」；`run_id` 由核心拼
    （= `request_id`），插件自述的归属一律不采信。工具真的跑了而卡片没播出去 ⇒ 不抹结果，
    但必留下一行（「卡片没上屏」与「没人管」是两件事）。
  - **收尾只播一条 `AgentDone`**：不管这条流是从接管者的 `done` 帧、从用户取消、还是从心跳
    丢失关的（两条 Done 会让会话以为这一轮既正常结束又被取消）。取消形状照内置——只
    `cancelled: true`，**不发 `AgentError`**（被用户停下不是出错）。单方面收尾只靠「显式取消 /
    心跳丢失」两条（D8：不拿时长杀长任务）。
  - **usage 与内置同表**（写成公开函数 `loopRunUsageMap` 就是为了能直接钉住）：`total_tokens`
    端点给了真值就用真值、没给才 prompt + completion；`cached_tokens` 为 0 ⇒ **不写键**（端点
    没给这个字段就绝不编造 0）；`max_tokens` 由引擎递进来，拿不到就不写——进度条宁可少
    一段，也不能拿一个假的上限算百分比。
  - **不另造一套流式机制**：登记、归属校验、早到帧暂存、`station/cancel` 下发、心跳丢失收尾
    全部复用 `llm.handle` 那条插件流（`_openPluginLlmStream` / `_guardPluginStream`）——两套守护
    一定会漂，而漂了的表现是「取消偶尔不生效」这种最难查的 bug。
  - **工具表内置与接管者必须同一份**：`tools` 与 `messages` 一起进 payload（这份表同时决定
    缓存前缀，不变量 15），不由接管者自己拼。
  - 用例：`plugin_loop_relay_test.dart`（**20**，分两层）——总线内一层钉接管判据三种（各留一行
    说明）、payload 形状、在册可查与归属、取消只一条 Done、孤儿 `run_id` 被拒、卡片成对、
    `agent.message` 双写拒绝、`usage` 同表；**真进程一层**（夹具 `fake_llm_plugin.dart` 新增
    `--loop-mode stream|tool|late-tool|decline|whole`）钉 `station/stream` 的帧真能翻成会话认的
    那套事件（text/notice/usage/done 按序且只一条 Done）、接管者的工具真经执行站 `tool.call`
    回到核心（卡片由核心播、`end.id == start.id`）、**收尾后再拿同一个 `run_id` 发工具 ⇒ 工具
    根本没跑（`toolCaller` 零记录）且插件收到可读的拒**。派生计数同步 8 份（点位表与预建数量、
    快照、中转站条数）。
- **加一个点位要同时交付六件；看现场一律只读；并发形状必须有上界**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 30、
  [docs/plugin-development.md](docs/plugin-development.md) §3.1 / §6.9 / §7.1）（plan 阶段 6：A 级点位批 +
  稳定性四项）：
  - **内置点位 22 → 34**（广播 10 / 执行 11 / 中转 11 / 收集 2），执行站命令 20 → **26**：广播新增
    `turn.done` / `turn.cancelled` / `turn.error` / `ask.paused` / `config.changed`；执行站新增
    `system.execute.station`（`station.list/state`）与 `system.execute.usage`（`usage.query`），并把
    `terminal` 点位从 1 条命令扩到 4 条（`listRuns/stopRun/log`）；中转站新增 `tool.repair` /
    `tool.probe` / `llm.register` / `compact.skip.reason`；收集站新增 `plugin.capability.define`。
    每个点位都是**六处同时交付**（表项 + 常量 + 进 `StationHubIds.all` + 核心投递口 + readme 四段式
    + 派生用例计数），漏任何一处都是「面板上看得见、永远没人投」。
  - **“问”与“推”分开钉住**：轮次类广播**订了才投**，命中分流表的事件**不再走 legacy 事件流**
    （否则一个事件两种形状同时在插件侧漂）；topic 由点位 id 去前缀**推导**，不另记表。载荷**只报
    结论不报内容**（轮次不带正文、`ask.paused` 不带题面与选项）；`config.changed` 的 `unchanged`
    **一律不发**；取消与错误同时发生 ⇒ **先报错误**；插话与用户按停靠 `source` 分开（不变量 5）。
    证明不了归属就不投并记一行；投递失败只记日志，绝不拖垮生成。
  - **控制面“只看不动”**：`station.list` 是**投影**（不递 readme / 公告板 / config）、中转点位把唯一
    处理者写成 `handled_by` 且**不省略键**；`station.state` 认订阅时那套别名（订得到就问得到）。
    归属只有一条：内置点位对任何 team 可见，**插件自建站只对订阅者所在 team 可见**，`team_id`
    证明不了 ⇒ fail-closed 拒；接管权易手**仍只走 `station/subscribe`**，这一族不开第二条路。
  - **读口的字段表只许一处出处**：后台任务行 `exit_code`/`pid` 拿不到写 `null` **不省略键**；
    `requested=false` 必带 `reason`（**不假装杀成功**）；只看/只动目标 agent 自己的任务；上限
    （`limit` / `tail_chars` / `tail_bytes`）**能下调不能上调**并 echo 生效值；`usage.query` 的行形状直接
    用 `UsageCall.toJson()`，聚合只在核心算一份。
  - **有界与水位**：`plugin_status` 帧**只增两个键**——`state_pool`{entries,bytes,denied,上限} 与
    `restart_buffer`{本插件在队,上限,overflow,dropped,replayed}，`overflow`（超限当场拒）与 `dropped`
    （主动弃）必须分得开；站点在途等待加**每站点缺省 64** 的准入上界，超限**当场回 failed 且不排队**
    （排队只是把无界改成延后；判活已取消时长硬上限，没数量上界就没任何东西守着并发形状），计
    `overload_skipped` 并把上限写进 `gauges`。旧前端看不到新键也不受影响。
  - **压力口径**：`plugin_mass_restart_stress_test.dart` 分两层——内存层 3 条进常规闸门（50 路并发下
    三处有界结构不越界、不静默）；真链路 1 条（**50 个真插件进程同时 hotRestart**）默认**跳过**，需
    `$env:TREE_MASS_STRESS='1'` 才跑：一层就要 50 个 Dart VM、重启窗口两世并存使峰值翻倍，不该压垮
    开发机。本次**实跑一次全绿（37 秒）**；取保守侧的这一点写在这里。
  - **A 级点位批已全部接完，没有遗留项**（原先写进这里当「遗留项」的四条中转与一条收集，同一天
    就补完了）：它们差的从来不是表项，而是那一个投递口——而四个槽在核心里早就存在
    （`LlmAgentEngine.toolResultRepair` / `toolResultProbe` / `llmRequestRegistrar` /
    `PluginBus.compactionSkipSink`），所以接法全是「表 + 装配」，引擎与 LlmSession 一行未改。
    接的口径：**接管只能改文案或附加观测，不能替换判据**——`tool.repair` 只决定那句修复说明
    写什么（落库与 `tool_end` 帧仍只走内置那一条）；`tool.probe` 三档分得开（没接管 / 有结果 /
    肯定没有）；`llm.register` 里**内置登记表永远先建立**（它是流式可关闭性的唯一执行点），
    取消 / 关闭 / 判死仍然只在核心里（不变量 4 / 15）；`compact.skip.reason` 只覆盖还账上那一条
    且保留分级位，已经推进会话历史的那条通知**不回改**。
  - 用例：`plugin_turn_broadcast_test.dart`（12）、`plugin_station_query_test.dart`（8）、
    `plugin_execute_mounts_test.dart`（+5）、`plugin_station_wiring_test.dart`（+1）、
    `plugin_relay_capability_test.dart`（15：repair/probe/register/skip.reason/capability）、
    `plugin_mass_restart_stress_test.dart`（3 进闸门 + 1 靠环境变量）、`plugin_status_compat_test.dart`
    （帧键集合）。派生计数 9 份同步（点位 34 / 预建 32 / 快照 34 / 命令 26；一个插件现在同时挂
    **两个**收集站）。
- **插件管理只拉 release，不拉源码**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 29、
  [docs/plugin-development.md](docs/plugin-development.md) §6.8、插件发布仓合同
  [plugins/README.md](plugins/README.md)）（用户 2026-10-16 定稿：「plugins 里是插件代码，
  插件管理只拉 release」；plan 阶段 5 原定“`git clone` 源码仓”被这条口径**取代**）：
  - **索引就是那张合同**：`releases/latest` → `plugin-index.json`（`schema: 1`）。schema 不认
    就整份拒并说“不猜新字段的含义”（猜错的表现是“装上去起不来”，比“没得上”难查）；
    `plugins[]` 里**坏条目只跳过自己**并逐条写下原因（一个手错的 JSON 不许带走整份清单）。
    三道防线各自钉死：`asset`/`target` 必须纯文件名（与 `TreePaths.safeSegment` 同一条防穿越线）、
    `bytes` 不符 ⇒ **不缓存半截文件**、`command` 必须出现在 `files[].target` 里。
  - **换文件必须先过闸门**（`PluginBus.quiesceForSwap`，新增公开方法）：旧进程**已确认退出**
    才动 `plugins/`。核心**不为换文件而 `kill()`**（唯一强杀入口仍是用户的「强制停止」，
    不变量 15），也**不按墙钟等**：赛跑的是“退出已确认”与“心跳判失活”两个事件（D8）；
    没等到就回可读原因且旧文件一字未动。停下来那一世记 `stopped` 而非 `restarting`（不变量 27
    的路由判据因此不会把请求暂存后去重放一个装不上的新版）。顺序固定：缓存 → 闸门 →
    同目录临时名 → 逐个原子改名（Windows 上正在运行的 exe 删不掉，“先换文件再重启”不成立）。
  - **落盘与热应用不在下载器里**：`plugins.yaml` 仍只有 `_pluginStore` + `_applyPluginChange`
    那一条既有路（不变量 10/20 的延伸）；条目上的 `source: release` / `repo_version` **只是展示键**
    （行为一律只读已知键，写坏了也不影响运行），详情页据此回答“从哪里装的、哪一版”。
  - **内置 id 不给覆盖**（取保守侧并在此记录）：`BuiltinPluginCatalog.specOf(id)` 命中就拒，
    **不看条目在不在盘上**——内置身份由静态清单认定，两边各开一个开关就会抢同一条目。
  - **随包的插件文件名也不给盖**（与上一条是两道不同的防线）：`files[].target` 撞上
    `BuiltinPluginCatalog.protectedFileNames()`（新增公开方法：示例/压缩脚本、SSH 执行器与
    自迭代插件的二进制）就**整条跳过并写下原因**——担心的是“不撞内置 id 也能把
    `sample_plugin.py` 覆盖掉”，而现象是“示例插件突然起不来”，归因要翻到一份远端 JSON 里。
    跳过发生在**列清单**时（面板当场说得出原因），不是等用户点了安装才失败；被跳过的条目
    一个字节也不写进 `plugins/`。
  - **REST 三条路由的失败形状写进契约**（`ApiPaths.pluginRelease` / `pluginReleaseRefresh` /
    `pluginReleaseInstall`，均已进 `kept`）：读列表不联网（一个 URL 都不碰）并把
    `online: false` 写进回包；**刷新失败也回 200 + `ok:false` + 缓存那一份**（`cached`），否则
    “GitHub 限流”会显示成“仓库里没插件”；只有安装失败回 400 + `detail`（那一次确实什么都没改）。
    未接入时三路由回可读 **503**（与插件总线未接入同口径，不用 501“功能开发中”）。
  - **脚本型条目用与内置插件同一个探测口径**（`BuiltinPluginCatalog.detectRuntime`，新增公开
    方法）：探不到解释器就**拒装**而不是写一条注定起不来的配置；解释器回 `BuiltinRuntime`
    （命令 + 前缀参数）而非字符串（Windows 上命中的常常是 `py -3`）。
  - **缓存与放置分目录**（`TreePaths.pluginsReleaseDir` = `<数据根>/plugins_release`）：半成品
    不该出现在插件查找路径里，否则“下载了一半”会变成面板上一条起不来的插件。
  用例：`test/plugin_downloader_test.dart`（20，整条发布链**离线**跑：假取回器注入）、
  `test/plugin_config_api_test.dart`（+9：含“旧一世被优雅停掉后才换文件、再拉新一世”的真子进程用例）、
  `test/plugin_panel_admin_test.dart`（+6）、`test/plugin_detail_page_test.dart`（+2）。

- **框架自迭代插件：把「热重启一个插件（含重启它自己）」做成 agent tool**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 28、
  [插件仓 self_updater/README.md](https://github.com/raditree/tree-plugins/blob/master/self_updater/README.md) 不变量 1-5、
  [docs/plugin-development.md](docs/plugin-development.md) §6.7）：
  - **对外面是三张常量表，不是“等做 tool 时再说”**（把不变量 26 的划分接到 tool 面上）：
    `PluginToolSurface.agentToolCommands`（控制面四条）可申报成 tool、`lifecycleOnlyCommands`
    （`plugin.stateDump/stateFetch`）**永不进工具表**（D9）、`auditedCommands` = 前者。
    形状是**一个 tool + `action`**（`plugin_hot_restart`）而不是四个同族 tool；`action` 的枚举
    由映射表推导（写成固定表就会漏项：模型按说明书填了合法值却被拒，而这种错只有运行时才看得见）。
  - **自重启不许挂死**（D2 的最后一格）：目标 == 发起者 ⇒ 核心**先应答再动手**（`Timer.run`
    排到下一事件循环回合；microtask 不够：回包本身就在当前回合的微任务队列里），回包带
    `deferred: true` + “结果以新一世取回快照时的读数为准”；**审计行据此写「已受理」而不写成功**。
  - **每一次控制面动作留一行审计**（谁 / 何时 / 目标 / 结论），挂在 `handlePluginCommand` 这一处
    而不是四个调用点；快照两条不审计。时间戳固定 `±HH:MM` 偏移形状（由用例正则钉住：审计的唯一
    价值就是事后能读、能 grep）。**失败原因的键有两个名字**（挂载层惯例 `error`、热重启结论 `reason`）：
    只读前者会把“新一世没起来”说成“未给出原因”（违反不变量 6）⇒ 挂载层现在两个都读。
  - **「强制停止」是全框架唯一能因为界面按钮而 `kill()` 的入口**（`PluginBus.forceStop`）：
    D8 不许的是**时长**判死，不是用户显式动作；它同时覆盖实例表与收尸台账两处目标，停完
    逐个数退出确认，并如实说明“条目仍启用 ⇒ 下一次对账会再拉起来”。REST 仍是**同一条**
    `ApiPaths.pluginConfigRestart`（`/api/plugin/configs/{pluginId}/restart`）扩展 body
    `mode ∈ {cold, hot, force_stop}`（`cold` 缺省不带 body ⇒ 旧请求逐字一致；未知值显式拒），不新开路径。
  - **内置清单必须显式带 `suspension`**（**修改**不变量 25 的落点）：`PluginConfig.fromJson` 不保留
    未知键 ⇒ 清单不写这一项，落盘条目就永远没有它 ⇒ “声明了可挂起的内置插件”被冷重启，而界面上
    看上去就是“状态莫名没了”。`self_updater` = `kind: binary` + `granularity: team` + `scope: {}` +
    `defaultEnabled: true` + `suspension: keep`；播种严格（条目根本没有才种 / 解析失败只记日志不落盘 /
    用户关过绝不再自动打开）。空 `scope` ⇒ 工具走 `tools/list` 申报，给了 team ⇒ 走收集站
    `plugin.tool.define`，**两条申报路共用同一份参数表**（漂移出的两个工具比“没工具”更难查）。
  - **插件包零核心依赖 ⇒ 协议常量各自一份**：`packages/tree_self_updater` 只依赖
    `tree_tunnel_protocol`（与 `tree_ssh_plugin` 同一条约束），漂移由 tree_protocol 的门禁把
    `tree_self_updater/{lib,bin}` 列入扫描面来钉；“工具命名空间 `plugin__self_updater__*` 与插件
    在 `hello` 里自报的 id 同串”由真子进程用例钉。
  - **随包自检给的是退出码**：`tree_self_updater --selftest`（输出走 stderr，“stdout 只有协议帧”
    这条规则不因模式而变）；`tool/build_self_updater.dart` 从根 pubspec 注入版本，
    `tool/package_windows.dart` 拷 `build/plugins/tree_self_updater.exe` 进发行包 `plugins/`，
    缺失只打印不算失败（与其他插件二进制同口径）——**装机后没有它 = 阶段 3 白做**。
  - 用例（真子进程 + 可计数证据）：`plugin_tool_define_self_updater_test`（6：内置清单形状、
    播种四态、两条申报路、schema 逐字一致、产物解析 + 自检退出码 0）、
    `plugin_self_restart_tool_test`（6：代答不挂死、重启别人的完整结论、可读失败、
    归属拒、审计、强制停止）、`plugin_hot_restart_station_test`（11→13：审计面与 `reason` 键）；
    新包自身 `packages/tree_self_updater`（16）。本次计数：tree_core **1357 passed / 3 skipped /
    0 failed**（上一轮 1343 + 14），tree_protocol **44**，tree_self_updater **16**，
    `flutter test` **880**（877 + 3）。

- **插件重启期保活：有界暂存 + 重放 + `plugin.state` 广播**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 27、
  [docs/plugin-development.md](docs/plugin-development.md) §3.1/§6.6）：
  - **重启窗口对外是「暂时不可用」而不是「不在了」**（D2）：`lifecycle ∈
    {restarting, suspended, booting}` 时站点请求在**唯一投递点**进有界暂存队列
    （每插件默认 32 条 + 全局字节上限），`ready` 后 FIFO 重放；重放前逐条复查
    归属与 `request_id` 是否已收尾（迟到无害口径），不过的那条**丢弃并计数**。
    配置驱动的换一世（`applyConfigs` 看 args/scope 变了）与 `hotRestart` / `restart`
    算**同一个窗口**：一个命题不能一套保活一套不保活。
  - **溢出走既有 fail-open；队列只以三种方式收尾**（ready 重放 / 落到 stopped|failed
    以可读失败收尾 / 核心退出），且收尾点挂在生命周期跃迁那一处：分散到四个调用方
    一定漏一处，漏掉的那一处就是「会话永远等一条不会被投递的请求」。
  - **保活押后的订阅注销，在新一世重新申报时必须当场作废**（新断言）：否则改了
    `scope` 的重启会让旧团队还能把请求递给新归属的进程，而中转站「全站只许一个
    处理者」会反过来把新一世拒成 `key_conflict`。插件侧 `station/subscribe` 与核心
    侧的工具表收集**两条申报路都要销账**（收集站的订阅是核心自己下的）。
  - **新增广播点位 `system.broadcast.plugin.state`（别名 `plugin.state`），内置点位
    总数 21→22**（`station_points_test` 钉住；广播站 4→5、预建 20→21）：单向通知，
    回包仅作送达确认；发布点 = `_setLifecycle()` 与看门狗 degraded/恢复处（与 `health`
    同一个判定源，不另造时钟）；**归属证明不了就跳过并记日志**（宁可不广播）。
    阶段跃迁**不进** `plugin_status` 帧（帧的产出点一个都没多）。
  - **判死定义一个字节都没动**（不变量 15）：窗口里的活性读数如实报「无信息」
    ⇒ 站点退回既有活性窗口（I×N），既不谎报活着，也不拿「暂时不可用」当死证；
    `callTool` 在窗口里等的是**生命周期跃迁这个事件**，不是时长（D8/不变量 4）。
  - UI（只读，向后兼容）：`lifecycle` 在面板 / 详情页 / 监控服务各成一个徒，钉
    「**活性看 `health`，生命周期看 `lifecycle`**」；`status`/`health` 的既有分支
    一字未改，新键缺失 = 保持原值（旧核心连新前端也不崩）。
  - 用例（真子进程 + 可计数证据）：`plugin_restart_keepalive_test`（7）、
    `plugin_restart_buffer_bounded_test`（9）、`plugin_state_broadcast_test`（6）、
    `plugin_status_compat_test`（6，把 `status`/`health` 的产出值与逐字文案钉住）。
    本次计数：tree_core **1343 passed / 3 skipped / 0 failed**（1315 + 新增 28），
    tree_protocol **44 passed**，`flutter test` **877 passed**。

- **插件热重启：两阶段关闭 + 内存池续跑 + 生命周期第三个轴**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 23/24/25/26、
  [docs/plugin-development.md](docs/plugin-development.md) §2.1/§3.1/§6.1/§6.5）：
  - **退出只认事件与心跳，不认时长**（D8，**修改**原有行为）：`close()` 里**没有任何 `timeout(...)`，
    也没有任何 `.kill(...)`**（源码级用例钉住：`plugin_close_no_hard_timeout_test` “D 源码红线”）。
    原实现是 `exitCode.timeout(2s)` → 超时 `kill()`，且 `shutdown` 后立刻 `_failPending` ⇒
    **把正在转储的在途请求自己关掉**。默认**不等退出**（赖着不退的插件不许拖住串行对账），
    未确认退出的宿主进**收尸台账**，看门狗对它们**只记丢拍、不 ping**（stdin 已关，ping 必定假），
    连续 N 拍无入站证据才强杀；任何入站报文都是 `recordBeat` ⇒ “心跳在、只是慢”永不被杀。
    钉住的可数证据：同一台账下“每 5ms 发一次心跳”跑 15 轮看门狗 `straysKilled == 0`；
    “沉默但不退”在第 1/2 拍不杀、第 3 拍才杀，且原因写的是“收尸”而不是“超时”。
  - **可续跑状态只进核心进程内存，一世一份**（D4）：`PluginStatePool` 不落盘；索引键
    `(pluginId, generation)`，**generation 由核心推进**（插件报的 `dump_id` 只做核对，不许当键用）；
    写入归属取配置声明，取回 **fail-closed 精确相等**（改了 `team_id` 就不给旧快照，且被拒不算消费）；
    单条过大**整条拒收不截断**，超限按 LRU 丢最旧。**零磁盘转储**由用例钉住：整场热重启跑完，
    数据根下不多一个文件。
  - **活性 / 启停 / 阶段是三个独立的轴**（D11/D3）：`health` / `status` / `lifecycle` 取值集合互不相交
    （`plugin_lifecycle_test` 钉住），对前端与快照只**新增可选键** `lifecycle` / `generation`；
    `status`（`registered/disabled`）与 `health`（`ok/degraded/unavailable`）的产出值与升级前**逐字一致**。
    映射**集中在 `PluginBus` 一处**（`lifecycleOf()` 唯一读 / `_setLifecycle()` 唯一写，不从四个源反推）；
    重启窗口**不降回 stopped**，对外一直是 `restarting`。`suspension` 缺省为空 = **不可挂起**（热重启就冷启动）。
  - **`suspend` 是本任务唯一新增的 method**（D10「A+B 混合」）：转储/取回走已有的
    `station/command`，因此新增内置点位 `system.execute.plugin`（别名 `plugin`，6 条命令），
    **内置点位总数 20→21**（`station_points_test` 钉住 `StationPoints.all.length == 21`，
    执行站命令并集 14→20）。两套归属口径**刻意不合并**：控制面四条要求 `scope.team_id`（证明不了就拒），
    快照两条要求“发起者就是插件本人且只能动自己的键”（快照本来就没有目标 agent）。
    `plugin.stateDump` / `plugin.stateFetch` **不得被申报成 agent tool**（`PluginToolSurface` 定成常量，D9）。
  - **自重启不许挂死**（D2 的卡点）：`plugin.restart` / `plugin.suspend` 的目标 == 发起者时，核心用
    `Timer.run` **先应答再动手**（microtask 不够：回包就在当前回合的微任务队列里）。
  - 代价与取舍（写清楚，不是“看起来完成了”）：代际**相邻才能取回**，所以一次启动失败会占掉一代，
    来下一世就拿不到更早那份快照（保守侧：宁可冷启动也不递错状态），用例
    `plugin_state_pool_scope_test` 把这条当契约钉下。
  - 用例（真子进程 + 可计数证据，不靠“看起来成功”）：`plugin_hot_restart_test`（11）、
    `plugin_hot_restart_station_test`（11）、`plugin_close_no_hard_timeout_test`（6）、
    `plugin_state_pool_scope_test`（5）；参考实现 `plugins/suspendable/suspendable_plugin.dart`（Dart，带 `--selftest`）。
    本次计数：tree_core **1315 passed / 3 skipped / 0 failed**（基线 1282 + 新增 33），tree_protocol **44 passed**。

- **SSH 执行从「平行通道协议」迁入中转站点位**（**修改**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 17（重写定位）、
  [docs/ssh-tunnel-protocol.md](docs/ssh-tunnel-protocol.md) §0/§2、
  [docs/plugin-development.md](docs/plugin-development.md) §3.1、[docs/architecture.md](docs/architecture.md)）：
  - **中转站的新定位 =「处理拓展点位」**（不只「数据拦截-回填」）：新增内置点位
    `system.relay.ssh.execute`（别名 `ssh.execute`，中转站**唯一订阅者**），SSH 执行因此与工具改写**同构**，
    **共用中转站四条不变量**（fail-open / scope 校验 / 唯一订阅者 / 无静态超时）。内置点位总数 **17→20**
    （中转 6→7），`station_points_test` 钉住 `StationPoints.all.length == 20`。
  - **选路优先站点、回退旧插件、再回退内置**：核心把每个 SSH 动作（`ensure`/`request`/`state`/`reconnect`/`close`）
    投成一次 `station/request`（`PluginBus.relaySshExecute`，`StationTunnelLink`）；旧的 `tunnel.*` 方法 +
    `hello.capabilities` **作为兼容层保留**（`PluginTunnelLink`，只服务不订点位的旧插件）。两信号核心 **OR**
    ⇒ 热切换窗口两种启动顺序都稳定；**两条复用同一个 `TunnelSshTransport`**（liveness / PTY / 回退判据逐条一致），
    稳定性不回归。
  - **降级仍只发生在「有没有中转站」这一维且永远明示**（不变量 12 不破）：可回退类失败直接落内置 dartssh2，
    **不做「站点失败再撞一遍旧路」**（同插件同台账同结果）。**判死口径**：插件重启 ⇒ 台账清空 ⇒ `conn_id` 消失
    ⇒ `snapshot.down` ⇒ 如实判死（与旧路径一致）。

- **插件内置站点的三条定稿**（**新增**
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 20/21/22、
  **新增** [packages/tree_core/lib/src/server/README.md](packages/tree_core/lib/src/server/README.md) 不变量 17、
  [docs/plugin-development.md](docs/plugin-development.md) 新增 §3.3）：
  - **断言 3（`readme` 必填）原本不成立 ⇒ 现在成立**：`station/register` 缺 `readme` 回 `ok:false` + 指名
    `readme` 的中文原因，且**不会建出半个站点**（拒绝都发生在校验阶段）。内置点位的介绍来自核心的**点位表**
    （`readme` 空则回落 `description`），面板因此永远不留空白。`readme` / `shared` / `allowed_plugins` / `config`
    与每个订阅者的禁用标记一起落盘 `config/stations.yaml`；**同名重复注册 = 幂等**：返回既有站点、不报错、
    **也不覆盖**第一次写的介绍（插件重启会再注册一遍）。
  - **断言 2（可被其他插件调用）原本不成立 ⇒ 现在要显式声明才成立**：自建站默认只有建它的插件能用；
    `shared: true` ⇒ 别人能 `station/subscribe`（成为下游）、也能 `station/trigger`（调用它）；
    `allowed_plugins` 非空 ⇒ 名单外一律拒（原因里写出当前名单）。**订阅与触发共用同一把闸门**
    （`StationInstance.callableBy`），因此不存在"绕开订阅直接喊"的旁路；**所有者永远能用我自己的站**。
    三条硬口径：**内置点位不可被插件触发**（要用内置能力请下 `station/command`）、**执行站不可触发**、
    触发消息**必须带确定的 `mode_key`**（空 mode 在订阅里是通配，但投递判定是"消息 → 订阅者"）。站点自定义
    `config` 随 `meta` 下发给订阅者（`meta` 里另有 `triggered_by`）——否则界面上配的"其他参数"就是摆设。
  - **断言 1（左侧站点栏可见）原本就成立**：站点 id 不含 team / mode（plugin 不变量 2），快照不按 team 过滤，
    自建站与内置点位因此在同一份列表里出现。本次把它**写成断言并补了钉子用例**（原来只是事实、没人钉住）。
  - **面板对站点的写面只有三格，且禁用 ≠ 退订**：① 可订阅插件数量（内置站**唯一**可改项）；② 自建站另可改
    `readme` / `shared` / `allowed_plugins` / `config`（PATCH = 局部更新，**没发的键不改动**）；③ 按订阅键位
    `plugin_id|scope` 开关某个订阅者。禁用只让触发时不投给它，**订阅关系与回包通道都留着**，每条跳过写进
    `result.skipped` 并计入 `skipped_disabled`——**不静默**；禁用标记跨重启保留，插件重新上线也**不会把用户
    关掉的东西悄悄打开**。
  - 三个站点端点（`GET /api/plugin/stations/{id}`、`PATCH .../config`、`POST .../subscribers/{key}`）成功时
    **直接回 `StationInstance.describe()` 整块、不加 `ok` 包装** ⇒ 前端只需要一个解析器（不另造一套只给面板用的
    DTO）。失败走状态码 + `detail`：未知站点 404（**不给空对象让前端渲染一张空白详情页**）、非法值 400、
    **空 PATCH 也算 400** 而不是"成功但什么都没改"。

- **插件与站点的卡片都能点进详情页；插件介绍有唯一的写入处**（**新增** [lib/README.md](lib/README.md) 不变量 27）：
  - **插件页全程只读**（介绍 / 基本信息 / 内置运行时 / 运行态 / 提供的工具 / 它建的与它订阅的站）；改配置仍只走
    卡片上的「编辑」弹窗——**两处都能写就会分叉**。介绍读 `plugins.yaml` 的 `description`：`initialize` 里的说明
    **刻意不取**（启动失败的插件最需要介绍，而它恰恰没握手过）。编辑弹窗新增「介绍」一格，POST / PATCH 都写这
    一键，**空串不写这一键**（不给全表添一行噪声）。
  - **站点页是唯一的写面**，进页面**必定重新 GET 一次真值**（卡片那份来自 WS 节流的快照）；写成功后直接用核心回的
    **改后详情**刷新，不再发第二次 GET（少一次往返，也不会"界面比核心新"）。内置站的介绍与自定义配置**只读**并
    写明原因；缺东西就说什么缺（介绍为空给出「去哪儿补」的指引，详情读不出来给红条 + 重试），**不猜**。

- **巨型思考的渲染成本必须与总长解耦，且流式时全量历史可回滚阅读**（**修改**
  [lib/README.md](lib/README.md) 不变量 11）：摘要只扫头部窗口 512 字（短文本与全文实现
  逐字一致）；右栏详情页**全量在场、分块增量渲染**——每 ~6000 字定居成缓存 widget
  实例（同实例短路），每帧只重画尾块，切块围栏感知；**尾部窗口方案被用户否决**
  （「那我不能看生成历史吗？」）写进断言。
  测试：`test/thinking_window_test.dart` 11 例（摘要等价对拍、分块拼接==全文、无孤立
  代理对、`identical()` 钉定居块实例、围栏 hold/破硬顶每块自洽、封口全定居）。

- **max_tokens 截断的半截工具参数必须被自动修复成合法 JSON**（**新增**
  packages/tree_core/lib/src/llm/README.md 不变量 15，
  现场见 [docs/known-issues.md](docs/known-issues.md) #36）：
  - 端点对截断本身**从不报错**（实测：流式/非流式都是 200 + `finish_reason=length` + 半截
    `arguments` 原样透传）；500 发生在**下一轮**——半截串落库后端点渲染历史时解析失败，
    **确定性失败、会话永久中毒**（重试同一请求必然断在同一处）；
  - 三层防线：**修复本体**（未生成部分嵌 `【⚠️TRUNCATED_BY_MAX_TOKENS⚠️】`，每个候选真过
    `jsonDecode` 才放行；合法/修不出来返 null 区分三档，救不了的包壳 `{"truncated_arguments": 原文}`，
    **会话绝不带着解析不了的串落库**）→ **会话组装处**（修复版照常执行、工具结果附续写指引：
    从标记处续写、**不重复思考**——thinking 与前半段都在历史里，模型不必重烧那几十 k token）
    → **回灌把关处**（合法串**逐字放行**不换前缀，半截串当场修复——**存量中毒会话下一次请求即自动救活**）；
  - 续写指引只进**送模型那一份**（`modelContent`），UI 口径 `result` 不变（不变量 5 同构）；
    传输层截断 500 快速通道保留作兜底。
  - 测试：`packages/tree_core/test/truncated_tool_args_repair_test.dart` 15 例（含真机 500 报错里
    那段半截 markdown 的还原；会话 e2e 钉 marker 只出现一次——回灌不二次补洞）。

- **插件有两种形状，而“能不能独立编”这件事不再口头负责**（**新增**
  [plugins/README.md](https://github.com/raditree/tree-plugins/blob/master/README.md) 的「两种形状」与
  `plugin.json` 字段表、[packages/tree_protocol/test/plugin_repo_contract_test.dart](packages/tree_protocol/test/plugin_repo_contract_test.dart)、
  [tool/build_plugins.dart](tool/build_plugins.dart)；阶段 9 延伸：`ssh_executor` / `self_updater`
  从本仓 `packages/` 搬进插件仓）：
  - **入口约定只有一条**：两种形状都是 `plugins/<id>/<id>_plugin.dart`，package 型的
    `bin/<原二进制名>.dart` 已改名进约定（第二套约定一定会漂，而它的表现是“这个插件突然编不了”）；
  - **形状靠“目录里有没有 `pubspec.yaml`”判**，不靠 plugin.json 加一个 `type` 字段：字段是给人
    填的（填错与不填都会发生），而 pubspec 在不在是编译时的事实，两个读者不可能各执一词；
  - **新增 `app_version_define`（开发期字段，不进索引）**：声明“把仓根 pubspec 的 `x.y.z` 注进哪个
    `String.fromEnvironment` 键”。分工写清了：合同测试钉“键名在这条插件自己的源码里出现过”（防注到
    一个与它无关的键上），而“注对了”由**产物自检**核（`ssh_executor --selftest` 第 7 条：自报版本
    不等于兜底值 `0.0.0-dev`）——“看上去注入了”而插件拿着 `defaultValue` 自报一个假版本，目标机
    驻留目录按版本命名 ⇒ 每次装都当新版重推；
  - **门禁的扫描面从五条目录收成两条**（`packages/tree_core/lib/src/plugin` + `plugins`）：
    两条插件搬进插件仓后归 `plugins` 这一面管，**而不留占位路径** —— 门禁对不存在的扫描面是显式
    失败的，“目录被移动时必须显式失败”正是它存在的理由（留着就是把它自己写的纪律删了）；
  - **代价也要说清**：package 型的 path 依赖 `../../packages/tree_tunnel_protocol` 把“本仓 clone 在
    桌面仓的 `plugins/` 下”从**构建便利**升级成**编译前提**；单独 clone 插件仓的人编不出这两条。
    取舍理由与“为什么不用一个 `type` 字段”同源：协议帧形状只住一处。

> 版本说明：本节随 **1.0.4+1** 发布（原先写先记 `Unreleased`、pubspec 仍在 1.0.3+4 的那句已过期，
> 三处一致在 `chore(version)` 那一刀里已改）。下面的「验证」是**发版当日逐条重跑**的计数。

### 验证

- `dart analyze lib test` 零告警；`flutter test` **877 例全绿**（叠上本节与上节改动；工作区里若叠上
  那份**未提交的在途主题色改动**（`lib/ui/theme_service.dart` / `lib/ui/widgets/welcome_mark.dart`），
  `test/welcome_mark_test.dart` ④ 会红——它钉的是渐变尾色的字面量，与本任务无关）——
  新增 `test/plugin_detail_page_test.dart` 12 例
  （两类卡片进详情页、卡片开关不误跳页、站点页必定重新 GET、禁用发 `disabled: true` 而不是退订、内置站只改上限），
  `test/plugin_admin_api_test.dart` 6 例（新增插件带 `description`、站点三端点的路径转义与 body 形状），
  `test/plugin_panel_admin_test.dart` 钉住介绍写进 `plugins.yaml`。
- `cd packages/tree_core && dart test` **1258 例通过 / 3 跳过**（含新增
  `truncated_tool_args_repair_test` 15 例）：自建站 `readme` 必填、`shared` + `allowed_plugins`
  闸门、`station/trigger` 投递与 `config` 下发、`updateConfig` 按内置/自建分开、禁用标记落盘、三个 HTTP 端点的
  状态码与原因。

## [1.0.3+4] — 2026-10-11

### 断言变化（新增 / 修改的 README 不变量）

- **临时员工的工作数据可按 id 复查，入口与过程都不再依赖消息窗口**（**扩展**
  [lib/README.md](lib/README.md) 不变量 21、[packages/tree_core/lib/src/store/README.md](packages/tree_core/lib/src/store/README.md)
  不变量 11、**新增** [packages/tree_core/lib/src/server/README.md](packages/tree_core/lib/src/server/README.md) 不变量 16）：
  - 事实澄清：临时员工的**对话与工具调用本来就随会话落盘**（与主 agent 同一份父会话
    `messages.jsonl`，靠 `subagent_id` 标记归属；名册 `subagents.json` 早就落盘）。用户
    2026-10-11 断言「subagent 的工作数据不落盘，导致非常不稳定」的真实缺口是**取数通路**：
    详情页的过程只能从**窗口化**的中栏消息流里攒（不变量 19 只热视口附近）——老过程被窗口
    淘汰、重启后只加载末尾页时，"入口还在、点进去是空的"。
  - **新增端点** `GET /api/agents/{agentId}/subagents/{subagentId}/transcript?session_id=`（协议常量
    `ApiPaths.agentSubagentTranscript`）：直读那份落盘、按 id 一次取全、按时间戳排序；先装载**请求
    那一会话**的名册再核对 `(ownerAgentId, sessionId)`（兜住"重启后名册还没进内存"的时序，不误判
    "不存在"）；未知 id / 跨会话 / agent 不存在 ⇒ 404 + 可读原因，**不静默回空表**。
  - **前端**：进入临时员工视角即拉一次复查，`SubagentTranscript.mergeTranscript` **合并**进分栏
    （同 id 保留窗口里的活对象、新 id 按时间序插回、只收本员工的、幂等）；复查按会话记账（整表作废即清），
    拉取失败**不清空**已有分栏（与名册同一降级口径）。
  - **「跨会话不保留」照旧是硬不变量**：本次不新增任何跨会话存储，切 agent / 换会话时名册层、消息层与
    复查记账一起清。
  - 测试：`packages/tree_core/test/subagent_transcript_api_test.dart`（含"换装配读同一份落盘"的重启复查）、
    `test/subagent_transcript_api_frontend_test.dart`（请求形状与解析）、
    `test/subagent_transcript_test.dart`（合并语义 + 面板接线源钉）。

- **SSH 执行器：判死口径精确化、判死即静默、判死必须能穿透到核心、重建后拾回挂账任务**（**修改**
  [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 22、**新增**
  [插件仓 ssh_executor/README.md](https://github.com/raditree/tree-plugins/blob/master/ssh_executor/README.md) 不变量 15/16、
  **同步** [docs/ssh-tunnel-protocol.md](docs/ssh-tunnel-protocol.md) §10.1 / §10.8）：
  - **判死 = "我这条会话绑定的那个中转站实例已不可用"**（而不是"当前有没有插件"）：插件停用→启用
    或崩溃被重拉会换一个进程实例，旧会话绑的是旧实例；只看"当前有没有插件"会让这条绑着死实例的
    链路被**永久缓存**（真机：每 10 秒刷一行"心跳失败：输出流已关闭"，而且"重启插件也没用"）。
  - **判死即静默收尾**：判死那一拍**停掉心跳**、并把活性台账**立刻**置失活；否则已判死的会话会
    一直拉状态、把日志刷满，反而掩盖判死那一条。
  - **判死必须能穿透到核心**：`SshWorkspaceIO` 实现 `FallbackableWorkspace` 并把 `tunnelDown` /
    `fallbackReason` 透传给传输层 —— 中间断一环，核心 `_ioFor` 的"判死 ⇒ 撤换缓存"就是**死代码**
    （真机症状：面板里手动关掉隧道之后，那个 SSH 工作空间再也用不了，只能重启应用）。
  - **重建即拾起 + 召回要告知**：判死重建时，**新建 SSH 工作空间的第一时刻**就调 `restorePending`
    （认领 = 对账，**不重跑、不新起**）；认领成功后往**原会话**投一条"SSH 链路已恢复：已召回 N 个
    挂账的后台任务…"并列出清单，拿到**真实退出码**再投一次结束提醒。
  - **左栏面板**（`ssh_executor` 插件）：只读状态 + 两段式关闭 + 动作结果/失败**一律当行显示**；
    `conn_id` 带**进程内随机前缀**（防插件重启后序号重来、旧请求打到新隧道）。
  - **后台任务台账**：`session_id` 为空 / 缺失不再被判成"形状不对"跳过（执行站起的后台任务
    以前跨重启接不回来）。
  - 测试：`tree_local_exec` 判死钉子（换实例 ⇒ 判死 / 实例还在 ⇒ 不判死 / 判死后停心跳 / 透传）+
    `tree_ssh_plugin` 面板 18 条与 `conn_id` 形状断言 + `tree_core` "挂账被召回时要告知"。

## [1.0.3+3] — 2026-10-11

### 断言变化（新增 / 修改的 README 不变量）

- **"重连中"不再被当成"判死"**（新增 [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md)
  不变量 22、[插件仓 ssh_executor/README.md](https://github.com/raditree/tree-plugins/blob/master/ssh_executor/README.md) 不变量 6、
  [docs/ssh-tunnel-protocol.md](docs/ssh-tunnel-protocol.md) §0/§2/§5/§6/§8 + **新增 §10**、
  [docs/architecture.md](docs/architecture.md) §11 新增两行 + §13 不变量 15）：
  - 插件在 `connecting` / `booting` / `reconnecting` 时对请求回 **`error_kind: tunnel_not_ready`**
    （**新协议值**，且**不在** `TunnelErrorKinds.fallbackKinds` 里）；`down` / 已关闭 / 通道断在
    请求中途仍回 `tunnel_down`，且文案**不再承诺**"未执行"（中途断无从得知远端有没有执行到）；
  - 核心**判死只有两个来源**：心跳快照 `state == down`（插件退避耗尽 / 不可调和）、
    插件进程已不可用（`TunnelSession.pluginAvailable` 实时查 `PluginBus`）；**请求级失败一律不判死**；
  - 前台请求遇到 `tunnel_not_ready` ⇒ **等隧道回到 `ready` 再发一次**（确定未执行 ⇒ 不是重放；
    兜底预算 `_maxReadyWait` = 30 min），只有判死才以 `SshLinkStaleException` 如实失败。
  - **症状与根因**（用户真机 2026-10-11）：物理断网 ⇒ 后台 hook **立刻**失败、还提前回退内置；
    因为上一版把"重连中"也报成 `tunnel_down`，核心据此**瞬间判死**——`512a124` 加的核心侧忍耐
    （不误发 / 30s 慢探 / 判死才收尾）**从未有机会生效**。
- **执行器自己察觉断连后优雅退出；重建前收掉上一世 agent**
  （新增 [插件仓 ssh_executor/README.md](https://github.com/raditree/tree-plugins/blob/master/ssh_executor/README.md) 不变量 13/14、
  [packages/tree_agent/README.md](packages/tree_agent/README.md) 不变量 20）：
  - 插件在 `ready` 期间每 **20s** 发 `agent.ping`（单次 10s 响应窗口，连丢 **3** 拍 ⇒ 拆掉重建）；
    `tunnel.reconnect` 走**同一探针** ⇒ **卡死（进程还在、但不回帧）也能换掉**（此前是 no-op 空转）；
  - 拉起 agent 时**总是**传 `--idle-timeout-ms 90000`：agent 只要收到**任何一帧**就重置该计时，
    而插件一直在 ping ⇒ **健康链路上永远到不了**；物理断网（对端 sshd 收不到 FIN、通道给不出 EOF）时
    **执行器自己优雅退出**（用户口径："执行器应该自觉优雅结束"），新执行器起来后从落盘台账接管后台任务；
  - 重建前按**启动时那次性 token** 在 `/proc/<pid>/cmdline` 里核对后才 `kill` 上一世 agent
    （核对不上就**不杀**，只记日志）。
  - **症状**（同上）：恢复网络后目标机上多出一个执行器进程（`lsof` 两个 pid），反复抖动会累积。
- **agent 版本只由插件自报；出包校验二进制里的版本串**
  （[docs/ssh-tunnel-protocol.md](docs/ssh-tunnel-protocol.md) §2/§6/§10.5
  + [插件仓 ssh_executor/README.md](https://github.com/raditree/tree-plugins/blob/master/ssh_executor/README.md) 补充决定 1）：
  - 核心**不再声明** agent 版本 / sha256 / 二进制名（`TunnelConnectRequest` 删掉这三个字段）——
    那两个值从来就没被插件读到过（核心只发 `config`、插件读 `request['agent']`，键从来没对上）；
    版本以**插件自报**（编译期注入）为准，sha256 由插件本机算；
  - `tool/package_windows.dart` 复制 `build/plugins`、`build/agents` 之前**校验产物里的版本串**与
    `pubspec.yaml` 的版本（`+` 之前）一致，不一致**直接拒绝出包**并告诉你要先跑哪条构建命令。
  - **症状**：1.0.3+2 的发行包里装着 **1.0.2** 编的插件与 agent（版本升了没重编二进制）⇒
    目标机上出现 `~/.tree/agent/1.0.2/`、版本对账形同虚设，而功能上完全看不出来。

> 注：本次改的是**产品行为**（断连处置与执行器生命周期），因此**必须重新出包**；
> 版本按用户要求留在 1.0.3 线上加构建号为 **1.0.3+3**（"先别出 4"）。

## [1.0.3+2] — 2026-10-11

### 断言变化（新增 / 修改的 README 不变量）

- **断连期间不发 hook 结束通知；只有退避耗尽（判死）才发一次"失联"提醒，且不再重试**
  （新增 [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 21、
  [docs/architecture.md](docs/architecture.md) §11 新增一行）：
  - **还在退避重连**（中转站按 1s→…→60s、累计 30 分钟封顶）⇒ **什么都不发**：那时我们真的不知道
    远端任务的死活（退出码在目标机磁盘上），按"可能结束了"发通知就是**假装知道**；
    并且**不猛戳** —— 重试是中转站的职责，核心侧按 `backgroundStalePollInterval`（默认 **30s**）慢探；
  - **退避耗尽 / 判死**（`FallbackableWorkspace.tunnelDown`）⇒ 才以 `SshLinkStaleException` 收尾
    ⇒ `TerminalHooks` 记 `remoteFailureExitCode = -1` 并投递**一次**提醒
    （文案写明**可能目标主机关闭 / 不要大量重试**），**此后不再探测**。
  - 触发前提（此前三处都不符合该口径）：`_TunnelBackgroundExec` 的探测**任意异常都会立刻收尾**
    （断连期间可能误发通知）、**断连时仍按 3s 猛戳**、且**判死之后永远不再收尾**
    （该发的失联提醒反而发不出去）。

> 注：本节落在 `v1.0.3`（裸版本，构建号 0）**之后** —— 用户要求**留在 1.0.3 线上加构建号、
> 不升 1.0.4**，所以 1.0.3 的**发布产物不含本改动**，本次重新出包为 **1.0.3+2**。

## [1.0.3] — 2026-10-11

### 断言变化（新增 / 修改的 README 不变量）

- **SSH 执行器改为「中转站 + 目标机执行体」，并有唯一的选路点与明示的降级路径**（新增
  [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 18/19/20、
  [docs/architecture.md](docs/architecture.md) §2/§11/§13-#12~14、
  [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 17）：
  新增 `TunnelSshTransport`（经 `ssh_executor` 插件连目标机 `tree_agent`，协议见新增的
  [docs/ssh-tunnel-protocol.md](docs/ssh-tunnel-protocol.md)）与 `packages/tree_tunnel_protocol`
  （三端共用的协议常量/帧编解码）。**红线**：降级只发生在「有没有中转站」这一维且永远明示
  ——"插件在但隧道建不起来 / 退避耗尽（累计 30 分钟）"⇒ 回退内置 `DartSshTransport` 并写日志，
  为此 `WorkspaceToolRunner._ioFor` 会在 `FallbackableWorkspace.tunnelDown` 时**撤换 `_ios` 缓存**；
  "隧道在、某次操作失败"⇒ 如实暴露、不重放、不回退；**任何情况都不许落到 local**。
  `SshWorkspaceIO` 与其全部消费方（工具 / 执行站 / 文件面板 / PTY / 视觉 / 活动日志）**一行未改**。
- **后台任务改由目标机 agent 托管（跨日稳定性）**（不变量 20）：
  有 `TunnelBackgroundExec` 能力时，`setsid` 脱离 + 输出直写工作空间内日志 + **退出码与进程台账落目标机磁盘**，
  重连/重启后 `exec.list` 对账；**断链期间 `exitCode` 继续等而不失败**（真相在目标机磁盘上，
  这是相对 `nohup` + 本机哨兵轮询方案的一处语义改进）。无该能力时原样保留既有 `nohup` 路径，行为不变。
- **PTY 接入隧道**：`shell.*` 由目标机 agent 用 `script -qec` 提供；**目标机没有 `script` 时显式抛
  `PtyUnsupportedException`**（沿用不变量 8，**不静默降级**成无 TTY 的 exec）；`shell.resize` 做不到就如实回报
  `supported:false`（沿用不变量 9）。
- **协议常量只从 `tree_tunnel_protocol` 取**（§13-#13）：方法名 / 错误码 / 帧编解码 / 版本三端共用，
  绝不允许手写字符串（手写必然漂移，而漂移只在真机上暴露）。

### Added

- `packages/tree_tunnel_protocol`：SSH 执行器协议的共享定义（方法名 / 错误码 / 行分隔 JSON 帧编解码 / 版本）。
- `packages/tree_agent`：目标机 Linux 执行体（stdio 行分隔 JSON-RPC 2.0）。
- `packages/tree_ssh_plugin`：`ssh_executor` 中转站插件（binary 型内置插件，`defaultEnabled`）。
- `tool/build_agent.dart` / `tool/build_ssh_plugin.dart`：产出 `build/agents/tree_agent-linux-{amd64,arm64}`
  与 `build/plugins/tree_ssh_executor[.exe]`；`tool/package_windows.dart` 把它们复制进发行包。

## [1.0.2+6] — 2026-10-07

### 断言变化（新增 / 修改的 README 不变量）

- **链路级故障（服务端拒绝新通道）也要能重建**（修改 [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md)
  不变量 6、[docs/architecture.md](docs/architecture.md) §11）：判死判据**一个字没动**（仍只看"连续 N 拍心跳窗口内没有回包"），
  补的是**触发面**——2026-10-07 现场出现过一种心跳判活覆盖不到的形态：心跳走 SSH **global request**（不占 channel），
  一直有回包 ⇒ `isStale == false`；但服务端开始**拒绝新的 session 通道**（`SSHChannelOpenError(2: open failed)`）。
  于是文件浏览（SFTP subsystem 通道，**建连时就已开、之后一直复用**）仍然可用，而每次**新开**通道的 git 历史 /
  terminal 工具全挂；**只靠心跳判死就永不自愈**（现场 10-07 07:29→12:47，远端实测可达，只能重启应用）。
  现在 `DartSshTransport.run` / `openShell` 一旦以链路级错误失败，就经新增的 `SshLinkFaultRelay`
  （[packages/tree_local_exec/lib/src/ssh_link_fault.dart](packages/tree_local_exec/lib/src/ssh_link_fault.dart)）
  起**同一份**后台重建（单飞 + 退避 + 可停止，与心跳失活共用同一个 `SshReconnectPump`）；
  **换会话成功之后才清故障标记**（顺序反了就是"假活"）；本次调用仍**如实失败**、不阻塞调用方，
  文案追加「已触发链路重建，请稍后重试」。证据链与遗留见 [docs/known-issues.md](docs/known-issues.md) #32。
  SFTP 侧不改：那条通道是建连时开的，不受"新开被拒"影响；它真坏掉时连接整体已坏，心跳会带走它。
- **执行站新增 `ssh.reconnect` 命令**（修改 [docs/plugin-development.md](docs/plugin-development.md) §3.1 与 §6.1）：
  `system.execute.ssh` / 别名 `ssh`，参数 `agent_id?`；与 REST `POST /api/agents/{id}/ssh/reconnect`、
  右栏文件面板「重连」按钮**同一份实现**（`WorkspaceToolRunner.reconnectSshLink`）。三种结局
  （成功 / 该 agent 不是 SSH / 重建失败）如实表达，未接线时显式失败。内置点位清单随之
  **17 → 18**（执行 7 → 8）、执行站命令 **13 → 14**（测试门禁已同步）。

### 新增回归用例（**先证伪，再修**）

- [packages/tree_local_exec/test/ssh_link_fault_test.dart](packages/tree_local_exec/test/ssh_link_fault_test.dart)
  6 例（一次上报就拉起重连 / 重复上报只记数、不叠第二个 / 失败按退避继续到成功 / `clear()` 后循环退出 /
  关停后不再试 / 日志只喊一次）；**用例自己不调 `pump.start()`**——把 `report` 里的 start 摘掉，
  「一次上报」「重复上报」「失败重试」三例即红。
- packages/tree_core/test/plugin_execute_new_commands_test.dart
  新增 `ssh.reconnect` 用例（目标透传 + 三种结局如实；未接线可读失败；四元组 fail-closed 同样管住它）。

### 文档

- [docs/known-issues.md](docs/known-issues.md) 新增 **#32**（现象 / 根因 / 修复 / 验证 / 遗留）。
- [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md)：不变量 6 补"链路级故障"一节，
  文件表与测试清单同步。
- [docs/architecture.md](docs/architecture.md) §11 补"链路级故障"触发面。

## [1.0.2+5] — 2026-10-05

### 修复（真机复现后立刻补上的那一跳）

- **失败载荷必须穿到插件**（修改 packages/tree_core/lib/src/llm/README.md
  不变量 14、[packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 5、
  [docs/plugin-development.md](docs/plugin-development.md) §6.1）：`llm.call` 解析不出 JSON 时，核心会把那次
  **已付费的模型正文原文**放进失败回包（`StationCommandOutcome.failedWith(error, payload)`）——可这份载荷在
  `StationInstance.execute()` 的 `ok:false` 分支被丢掉了，于是插件收到空 `payload`、报"原文 0 字"当场弃权
  ⇒ 一次 **448,317 prompt（447,616 命中缓存）/ 22.3s** 的总结调用被整包丢弃、回退内置压缩
  （真机现场 2026-10-05 18:29，证据链见 [docs/known-issues.md](docs/known-issues.md) #31「真机复现」）。
  现在失败载荷**一路走到插件进程**，三段自愈（免费本地结构修复 → 一次"判断完整性 + 修 json"调用 → 才弃权）
  真的能被触发；`[core:llm-call]` 明细另补**解析错误的原话（含 offset）**——首尾预览看不出"坏在哪个字符"时
  它是唯一的线索。协议口径同步进指南：**失败回包也可能带 `payload`**
  （`{ok:false, error, error_kind, text, text_length, truncated_suspect}`），
  老插件只读 `ok`/`error` 时行为**逐字不变**（纯增量）。
- 顺带把 [docs/development.md](docs/development.md) §6 的 `tree_core` 验收基线从 **1188 更新为实测 1199**
  （只升不降；差额是下面这 4 条回归用例）。

### 新增回归用例（**先证伪，再修**）

- packages/tree_core/test/plugin_execute_new_commands_test.dart
  「llm.call：解析失败也必须把原文（text）经执行站回给插件」——钉住执行站那一跳；**把本次修复 stash 掉该用例即失败**
  （`payload` 为 null）。
- packages/tree_core/test/compact_plugin_e2e_test.dart
  （**真 Python 进程 + 真总线**）三条：① 正文只有尾逗号这类纯语法问题 ⇒ **零额外调用**（本地修复免费）就接管，
  摘要标注"由本地结构修复得到"；② 真截断 ⇒ **恰好 1 次**修复调用（断言该次不带 `tools` / `response_format` /
  `max_tokens`）后接管，摘要标注"由一次 JSON 修复调用补全 + 模型判定原文被截断"；③ 三段全败 ⇒ 回退内置，
  不接管原因带 `repair_failed`（**不再是"原文 0 字"**）。同样先证伪：stash 掉修复跑 ①，输出与真机一字不差。

## [1.0.2+4] — 2026-10-05

### 断言变化（新增 / 修改的 README 不变量）

- **SSH 链路失活后要能重建（判据不变，动作补齐）**（修改 [packages/tree_local_exec/README.md](packages/tree_local_exec/README.md)
  不变量 6、packages/tree_core/lib/src/tool/README.md 不变量 3、
  [docs/architecture.md](docs/architecture.md) §11；**用户要求 2026-10-05**：
  「保持心跳失活判超时的断言，但判超时后重连 + 显式『重连』入口」）：判死判据**一个字没动**（连续 N 拍心跳窗口
  内没回包 ⇒ 判失活，在途操作显式失败），补上判死**之后**的动作——传输层在判失活的那一拍起**后台重连**
  （`SshReconnectPump`：单飞 + 退避 5s→10s→30s→60s、之后每 60s 一次，直到成功 / 关停；**退避是节奏，
  不是时长上限**），并给它一个**显式入口**（`ReconnectableWorkspace` → 核心 `POST /api/agents/{agentId}/ssh/reconnect`
  → 右栏文件错误块上的「重连」按钮）。重建"先建新、再换旧"：成功才换会话并清空丢失计数，失败可读上抛且
  **保持失活态**；**判失活不淘汰 `_ios` 缓存**（缓存是"按 agent 一个 IO"的语义边界，重建是传输层的内部动作）。
  为什么必须有它：一条已经断掉的 TCP 不会自己活回来——现场连丢 **1325 拍**（≈3h41m）、远端实测可达，
  应用却再没恢复过，只能重启（[docs/known-issues.md](docs/known-issues.md) #29）。
- **失活文案说真话**（同一条不变量 6）：`SshLiveness.staleMessage` 不再写「心跳恢复后自动恢复」，改为
  「旧连接已判死、不会自行恢复（核心会按退避自动重连，也可用「重连」立即重建）」。
- **核心日志的落盘行带时间戳**（修改 [packages/tree_core/lib/src/util/README.md](packages/tree_core/lib/src/util/README.md)
  不变量 8，**用户要求 2026-10-05**：「给 log 加时间」）：文件行格式 = `<ISO8601 带时区> pid=<pid> <原行>`
  （例 `2026-10-05T07:24:31.123+08:00 pid=4242 [core:tool] …`）；**stderr 那份逐字不变**（开发期习惯与
  按 stderr 断言的测试都不受影响）。为什么：这次定位 SSH 失活只能靠"会话消息时间戳反推 core.log 行"，
  因为文件行只有 `pid=` 没有时间。
- **文件面板错误块上的「重连」按钮**（新增 [lib/README.md](lib/README.md) 不变量 16 ⑨）：右栏「文件 → 文件浏览」
  根目录加载失败时，错误块上给一个显式重建远端链路的入口（调 `POST /api/agents/{agentId}/ssh/reconnect`，
  `{agentId}` 取当前 agent 的 id——**不是** `workspaceId`，后者是 `ws_<id>`；成功后就地重拉文件树）。

### 修复补记（2026-10-05 同日；用户要求补记，**不升号**）

> 为什么要补：本版要出的产物里含下面两条修复，而上面那批断言变化只覆盖 SSH 重连那一轮 ⇒
> 不补这一段，tag 指向的代码与 CHANGELOG 的描述就对不上（用户 2026-10-05 拍板「补」）。

- **图像真正送达模型：两条路径 + 一次被证伪的判定**（修改
  packages/tree_core/lib/src/llm/README.md 不变量 8）：
  `if_vision` 的图先走 Files API（`file_id` 引用 + 跨轮缓存），端点不支持 / 上传失败（非 2xx、网络错、
  响应无 `id`、缺 `base_url`·`api_key`）时**回退内联 base64**
  （`{"type":"image_url","image_url":{"url":"data:<mime>;base64,…"}}`，载体是新类型 `VisionImageRef`），
  超 32 MiB 或连字节都读不到才退回"只给路径"；三条硬约束不变（只读工作空间 IO / 失败绝不阻断本轮 /
  密钥只进 `Authorization` 头）。**实测口径（别再被旧结论带走）**：那台中转站
  （`token.ai-galaxy.com/v1`）的 `/files`——**不带 / 表单带 / 查询串带 `model` 三种一律 400**
  `Model name not specified`（探针 `packages/tree_core/tool/probe_vision_upload.dart`，可重跑）；
  官方 `api.deepseek.com` 不带与带都成功（未知字段被忽略）⇒ **加 `model` 字段不是那次 400 的解药**
  （该端点就是不支持 Files API），真正让图送达模型的是**内联回退**
  （[docs/known-issues.md](docs/known-issues.md) #30）。
- **压缩总结解析失败不再白花钱**（新增
  packages/tree_core/lib/src/llm/README.md 不变量 14、
  修改 [packages/tree_core/lib/src/plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 5）：
  `llm.call` 解析不出 JSON 时，回包补齐 `error_kind='json_parse'` / `text`（模型正文**原文**）/
  `text_length` / `truncated_suspect`，**文案按实际响应形式分支**（`text` 形态下根本没发 `response_format`，
  不再谎称"站点硬设了 `json_object`"），并落一条 `[core:llm-call]` 明细（此前该分支**一条日志都没有**）；
  `StationCommandOutcome.failedWith(error, payload)` 把这份 detail **原样回给插件**；站点回包新增
  **可选键 `reason`**（纯增量）⇒ 插件"为什么没接管"能进核心日志与 `relay_skip_reason` / 会话提示。
  插件侧三段自愈（硬上限 = **1 次额外调用**）：免费本地结构修复 → 一次"判断完整性 + 修 json"调用
  （不发 `response_format`、不带 `tools`、**不设 `max_tokens`**）→ 才不接管；抢救回来的摘要一律显式标注
  "可能不完整"；`SUMMARY_INSTRUCTION` 收紧为"只输出一个 JSON、四键必须齐、**完整优先**"
  （[docs/known-issues.md](docs/known-issues.md) #31）。

## [1.0.2+3] — 2026-10-04

### 断言变化（新增 / 修改的 README 不变量）

- **中栏可折叠：折叠后让出的宽度归展开着的侧栏**（新增 [lib/README.md](lib/README.md) 不变量 25、
  [lib/ui/pages/main_page.dart](lib/ui/pages/main_page.dart) 的 `_buildCenterPane` / `_buildSidebar(fill:)`、
  [lib/ui/widgets/message_panel.dart](lib/ui/widgets/message_panel.dart) 的 `onCollapse`，
  `test/main_page_center_collapse_test.dart` 钉住；**用户要求 2026-10-04**：
  「中间页支持折叠（右侧面板文件浏览时还是不够用）」）：中栏收成 **40px** 窄条，让出的宽度交给
  **展开着的侧栏**——右栏优先（折叠中栏的动机就是"右栏读文件要地方"），右栏也收着就给左栏，两侧都收着则留空；
  承接侧按**父级给的真实宽度**布局、它的**分隔条同时收起**（那一侧的宽度此刻由窗口决定，拖它不会有任何位移；
  拖另一颗也不会偷偷改掉它的宽度状态）。中栏的**保底宽度随折叠状态变化**（展开 360 / 折叠 40），
  所以折叠后侧栏能一路拖到接近整窗宽、展开中栏后按同一份预算等比收敛；折叠**只裁剪不卸载**
  （`ClipRect` + `IgnorePointer` + `TickerMode(false)`，每栏外面那层 `Flexible` 是常驻的、只改 `flex`）——
  会话、消息滚动位置、输入框草稿都还在，且折叠时中栏内容仍按"折叠前的宽度"（**不低于 360**）布局，
  否则消息流会在 40px 宽的视口里重排、滚动位置被夹回去。

- **消息窗口半径 200 → 51**（修改 [lib/README.md](lib/README.md) 不变量 19 ⑤、
  `ui/services/message_window.dart` 的 `kMessageWindowRadius`（该文件已在 1.0.8 随反向列表重写删除）、
  [ui/widgets/message_panel.dart](lib/ui/widgets/message_panel.dart) 的 `_historyPageSize` / `_cacheMargin`，
  **用户要求 2026-10-04**：「现在中间页懒加载 +-200 条消息，有点卡，改 +-50 条」）：
  页大小 / 视口外多留 / 末尾常驻**三个口径收敛成同一个数**（补页量 > 保留半径会让"刚补回的一页
  立刻被淘汰、滑一点又重补"，同一段内容被网络与布局各空转两遍）；半径变小 ⇒ 每帧要维护的
  已加载槽位更少（懒构建列表的估算与"像素 ↔ 下标"换算的误差来源都跟着变少），代价是往回滑
  更早触发补页。取 **51** 是刻意的怪数（50 在这个仓库里到处都是），好让"窗口半径"被一次 grep 认出来。
- **中栏空态的欢迎标识换成主题色字标**（新增 [lib/README.md](lib/README.md) 不变量 26、
  [ui/widgets/welcome_mark.dart](lib/ui/widgets/welcome_mark.dart)、
  [ui/widgets/message_list.dart](lib/ui/widgets/message_list.dart)，
  **用户要求 2026-10-04**：「中间页的 hello 标识有点 out-of-date 且与本应用主题色不合」）：
  `TREE` 大写宽字距 w800 + **主色渐变** + **HUD 三段线**（中段更粗更亮、两侧短段带缺口，
  呼应应用图标那圈断口弧）+「你好，欢迎使用」；纯样式实现（`TextStyle`/`ShaderMask`/`Container`），
  **不加资源、不动 pubspec**，深浅主题各自成套。原来的 `👋` 不再出现——它是平台彩色字体
  （Windows 上是黄色），染不上主题色。「什么时候显示空态」的口径（只在确实加载完且真的没有
  消息时，加载中渲染骨架）**一个字没改**。
- **后台 hook 的「可见可关」在生产接线上真正成立**（修改
  packages/tree_core/lib/src/tool/README.md 不变量 8；
  修 workspace_tool_runner.dart 的接线；
  场景 [docs/known-issues.md](docs/known-issues.md) #25）：
  不变量 8 早就写着"后台任务要登记进 `ToolRunRegistry`、右栏可见可关"，但生产接线里
  `TerminalHooks(toolRuns: toolRuns)` 传的是**同名构造形参**（`tree_core_cli` 不传 ⇒ 恒 null），
  hook 因此**从不登记**——右栏「正在执行的 tool」与 agent 的 `tool_runs` 都看不到它、也关不掉。
  新口径：**该接线必须写 `this.toolRuns`**，且"可见可关"必须由**穿过生产接线**的用例钉住
  （直接构造 `TerminalHooks` 的用例钉不住它）。

- **`ask_user_question` 不再被其它消息打断：任何工具调用执行期间，插入消息排队等待**（新增
  [docs/known-issues.md](docs/known-issues.md) #26；修改 agent/README.md
  不变量 8 / 13、tool/README.md 不变量 10；
  **用户要求 2026-10-04**：「ask_user_question 会被其他消息（包括 terminal hook 等）打断」，
  断言原文：「任何工具调用执行期间不被插话打断，插入消息（包括 terminal/subagent hook 完成消息）
  在工具调用期间必须排队等待」）：取消信号拆成**软 / 硬**两条——`_RunToken.cancelled`
  （插话与 `stop` 都置：流式立刻停、工具之间收敛）与 `hardCancelled`（只有 `stop` /
  删除 agent / 关服置），后者经 `AgentRunContext.isHardCancelled` → `LlmTurnSession.run`
  只交给**工具执行体**（`ToolRunner.run` 与 `AskQuestionRequest.isCancelled`）⇒
  在途提问不再被 hook 完成提示 / 用户新消息掐掉（旧实现两处都掐：插话路径的 `cancelForSession`
  ＋ broker 轮询拿到的软信号），插进来的消息改为**排队等到作答或显式取消**；`stop` 仍立刻收尾。

- **`llm.call` 的返回形式可以显式选 `text`：复用对话前缀的调用这才真能吃到前缀缓存**（修改
  packages/tree_core/lib/src/llm/README.md 不变量 10、
  [docs/plugin-development.md](docs/plugin-development.md) 的「缓存」段与 `llm.call` 参数表；
  场景见 [docs/known-issues.md](docs/known-issues.md) #27；**用户要求 2026-10-04**：
  「`llm.call` 的格式是 json，怀疑这类请求即使复用原消息仍零上下文缓存」）：
  真机实测（`api.deepseek.com` 与 `token.ai-galaxy.com/v1` 结果一致）——同一 492 token 前缀
  plain 重发命中 **384/256**，**只加 `response_format={"type":"json_object"}` 就掉到 0**
  （端点会为 JSON 模式改写提示词：同一批 messages 恒定 **+22 token**，且改写落在 messages
  区域之前/其中）；`tools` **没有被丢弃**（+270 token 两种模式都在）、`max_tokens` 与显式
  `{"type":"text"}` 都不影响命中。于是 `llm.call` 新增**可选** `response_format`
  （`"text"` / `"json_object"`，也接受 `{"type": …}`；**缺省仍是 `json_object`**，语义与
  改动前逐字一致；非法值在进调用器之前就**可读失败**），`"text"` 的实现是**不发**该字段；
  压缩插件的总结调用显式传 `"text"`（输出形状改由追加指令写死），那条"逐字复用对话前缀"
  的总结输入因此才可能整段命中。**验证**：端到端效果**已由真机账本复核**（2026-10-04 22:21:11）：
  那条「逐字复用对话前缀」的压缩调用 342638 prompt / **342528 cached（99.97%）**（修前同日 21:39:51
  同类调用 242023/**0**）。

- **重启不再作废系统提示词（进而不再作废整条端点前缀缓存）：钉住值落库、跨重启逐字复用**（修改
  packages/tree_core/lib/src/agent/README.md 不变量 5；
  修 conversation_service.dart 的钉住 / 复用、
  [core_server.dart](packages/tree_core/lib/src/server/core_server.dart) 的预热接线与两处"改来源即重建"、
  [records.dart](packages/tree_core/lib/src/store/records.dart) 的 `system_prompt_pinned`；
  场景 [docs/known-issues.md](docs/known-issues.md) #28；**用户要求 2026-10-04**：
  「系统提示词的重建必须在初次对话或 compact 后，断言：若需启用新的工作空间提示词文件 + agent 提示词 +
  工作空间段 + Spec 索引 + 已选 Spec 全文 + 用户可编辑提示词，必须开新会话或 compact，否则**必用缓存
  复用旧版快照**」）：修前有两个洞叠在一次重启上——① `SystemPromptStore.snapshot()` 在**本进程第一次**
  调用时恒返回空串（后台才补读），而它（工作空间 `.self/system_prompt.md`）是提示词**最前面**那一段，
  `promptStatePrewarm` 只热了 ⑦/⑧、漏了这条通路；② 钉住值只活在进程内存 ⇒ 重启必重建。真机现场：
  重启后第一个请求正好是压缩，242023 prompt/**0 cached**（全价），而重启前同一会话的 turn 命中 99%。
  新口径：钉住值落在 `session.json`（`system_prompt_pinned` + `_at`），取用顺序 = 内存 → 会话记录
  （**逐字复用、不比对来源**）→ 兜底现拼（**不落库** + 一行日志）；**重建只在「初次对话」与「compact
  之后」**，来源变了也复用旧快照（要生效请开新会话或压缩一次）；拼装前把**所有冷热来源**（⑦/⑧ 快照 +
  工作空间提示词文件）热完，并且压缩的 wire 请求与这一轮实发共用同一串提示词。**真机已闭环复核**
  （2026-10-04）：重建核心 → 重启 → 触发一次压缩，那笔 `llm.call` = 342638 prompt / **342528 cached
  （99.97%）**（修前同日 21:39:51 同类请求是 242023/**0**）；核心日志里同一条刷新也从修前的
  `22129 字 → 1980 字`（反向、缺段）变成 `1980 字 → 22129 字`，新核心并把 22129 字的钉住值落库
  （`session.json` 的 `system_prompt_pinned`）。**遗留**：工具表仍是同类头部风险（外设预热窗口内会少几份
  工具声明），本次未动。

## [1.0.2+2] — 2026-10-04

### 断言变化（新增 / 修改的 README 不变量）

- **`ask_user_question` 一次可以问多道题（单问行为逐字不变）**（新增
  agent/README.md 不变量 8.1、
  tool/README.md 不变量 10、
  [lib/README.md](lib/README.md) 不变量 24，**用户要求 2026-10-04**：
  「ask_user_question 工具仅支持单个问题（改为支持多问题）」）：
  工具 schema 收 `questions:[{question, options}]`（1~10 道，`question`/`options` 是"只有一道题"的简写），
  超上限 / 题面为空 / 选项项不是对象 / 两者都缺 ⇒ **一律可读错误**；一次调用仍是**一条记录 / 一个 qid /
  一张卡片 / 一个在途等待**（`QuestionRecord.questions` ≥ 1），作答改收**逐题答案** `List<String>`
  （缺项按「未作答」落库与回传，`question_channel.dart` 的 `normalizeAnswers` / `formatAnswerLines` /
  `prefixFirstQuestion` 是唯一实现）——**单问的工具结果仍是 `用户回答：B`**（模型侧口径不变）；
  **作答兼容单值**：WS `user_answer` / REST `POST /api/questions/{qid}/answer` 同时接受 `answers`（数组）与
  `answer`（单值 = 第一问，其余如实「未作答」），老前端因此点了有反应而不是静默丢答案；
  **装载旧数据只读不改**：老 `data/questions.json` 记录（无 `questions` 键）按 `question`/`options` 合成单问，
  不追改用户数据；三件事的不变量（先落盘再推帧 / 作答幂等 / 取消能打断 / `createdAt` 严格递增）一个字没改。
- **`terminal` 的 `hook=true` 在本机与远端（SSH）是同一套语义，且远端任务跨重启接续**（新增
  [tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 16、
  tool/README.md 不变量 8，**用户要求 2026-10-04**：
  「`hook=true` 那条路看不到我远端工作空间的文件……你应该修好它」；现场事故见
  [docs/known-issues.md](docs/known-issues.md) #22）：
  后台执行由新的 `BackgroundExecHost` 原语承担（本机 = 脚本 + shell 重定向直写日志、进程句柄在手；
  远端 = `nohup` 起在**远端**、日志落**远端工作空间**、退出码写哨兵文件 + **3s** 轮询，含"进程消失没留哨兵"
  的可辨退出码），日志读写一律经它 ⇒ 远端的 `read` 与 `hook_action=status` 看到的是**同一份**；
  **远端任务落盘台账**（`<数据根>/hooks/<task_id>.json`，原子写）：核心/应用**重启后接续**——启动即探一次哨兵，
  已结束就立刻把完成提示**投递回原会话**（台账里的 agent + 会话），未结束就重挂轮询；agent / 会话已不存在
  则**如实记日志、台账保留**，不假装投递成功；关停语义两端不同且如实（本机杀进程树，**远端不杀**）。
- **远端 `hook=true` **立即返回**（不许退化成同步调用）**（修改
  [tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 16、
  tool/README.md 不变量 8、
  [docs/architecture.md](docs/architecture.md) §11；真机实测见
  [docs/known-issues.md](docs/known-issues.md) #23）：
  远端命令形状改为 `( setsid nohup sh -c '<cmd> ; printf %s $? > <哨兵>' > <日志> 2>&1 < /dev/null & echo $! )`
  ——**后台化与 `echo $!` 都放进子壳**：子壳立刻退出 ⇒ SSH 通道立刻 EOF ⇒ `startBackground` 立刻返回
  （pid 仍回到 stdout）；`setsid` 让命令自成进程组（pgid == pid），`cancel` 的 `kill -TERM -<pid>` 才落在
  正确进程组。旧形状 `{ … ; } & echo $!` 会把工具**阻塞到命令结束**（真机实测 `sleep 25` 阻塞 25.09s）。
- **`readFile` 的 `text` 保留结尾换行**（新增 [tree_local_exec/README.md](packages/tree_local_exec/README.md)
  不变量 17，[workspace_io.dart](packages/tree_local_exec/lib/src/workspace_io.dart) 的 `sliceFileLines`；
  **用户要求 2026-10-04**）：`text` 是**文件内容**而非"行拼接"——选区覆盖**末行**且原文以换行结尾时补回
  结尾换行（`write → read` 保真），只取中段不补；规则**只有一处**、本机与远端共用（`LineSplitter` 会吃掉
  结尾换行，直接 `join('\n')` 就丢了它）。文件面板 / 编辑器走**原始字节**，不受影响。详见
  [docs/known-issues.md](docs/known-issues.md) #24。
- **右栏「正在执行的 tool」每行标注来源（agent · 会话）且点得动**（新增 [lib/README.md](lib/README.md) 不变量 23、
  [lib/ui/widgets/tool_runs_panel.dart](lib/ui/widgets/tool_runs_panel.dart)、
  [lib/ui/pages/main_page.dart](lib/ui/pages/main_page.dart) 的 `_handleNavigateToToolRun`，**用户要求 2026-10-04**：
  「右侧面板上正在执行的工具要加上来源（定位到 agent/session）」）：点整行切中栏到该运行所属的 agent / 会话
  （**只切上下文、不滚动到某条消息**，与「问题回复」页的定位是同一范式）；agent 名与会话标题取不到时
  **回退显示 id**（`session_default` → 「默认会话」），名字接口挂了不影响列表与关闭；未接定位回调或该行没有
  agent id ⇒ **整行不可点**（不假装能跳）。后台 hook 与普通工具运行共用同一条来源字段。
- **后台 hook 出现在右栏「正在执行的 tool」，用户可关**（tool/README.md
  不变量 8、tool_run_registry.dart）：
  登记进运行中工具表（`watchdog: false` ⇒ 长任务**不判超时、不刷 warning**；`crossCall: true` ⇒ 跨工具调用存活），
  用户点关闭 = 取消该 hook（本机真杀进程树；远端尽力 `kill`，拿不到 pid **如实回原因**）——
  与右栏按钮 / 执行站 `tool.close` / agent 的 `tool_runs` 仍是**同一个实现**。**不做**"两个新站点 + leader 可杀"（暂缓）。
- **「本轮调用列表」展开后"最近一次在最上面"，且整块有界可滚**（修改 [lib/README.md](lib/README.md)
  不变量 20，新增 ⑤；[lib/ui/widgets/llm_calls_panel.dart](lib/ui/widgets/llm_calls_panel.dart)、
  [test/llm_calls_panel_test.dart](test/llm_calls_panel_test.dart)，**用户要求 2026-10-04**：
  「展开后应该把最近一次的放顶上，最早的放底下，并支持滚动（现在 20 条直接掉到页面外了，
  最近的调用反而看不到）」）：截断口径一个字没改（`maxRows` 仍只取**最近** N 次），
  但**渲染顺序翻成新→旧**（`calls` 仍是旧→新，翻转只在渲染那一层）；展开区改为**有界高度 +
  区内滚动**（`UsageCallsPanel.maxListHeight`，缺省 240px ≈ 6 行，行数不足时按内容高度收缩，
  用自己的 `ScrollController`、不吃外层 primary）——20 条因此只让这一块自己滚，
  **不再把中栏的消息流挤出页面**。

## [1.0.2] — 2026-10-03

### 断言变化（新增 / 修改的 README 不变量）

- **临时员工起的 `terminal hook` 完成之后：提示归到会话主人、唤醒的是它自己**（agent/README.md 不变量 17、
  test/subagent_hook_wake_test.dart 强制；用户 2026-10-03 现场：子 agent 的 hook 干完没人收尾）：
  `WorkspaceToolRunner._finished` 把 `tagOf(task.agentId)` 的标记透传给 `onHookFinished`；`ConversationService.wake` 用
  `subagents.handle(agentId)?.ownerAgentId` 解析**会话主人**再取会话（临时员工没有自己的会话；旧实现拿 `sub_…` 取到 `null`
  就 `return` ⇒ 完成提示不落库、子永远不被唤醒、父在 `wait_for` / 阻塞 `subagent` 上白等）。完成提示按 `kind='notice'`
  + 它的标记落在**会话主人的会话流**（不能用 `subagent_report`：会被它自己的历史排掉），那一轮仍以**它自己**的身份跑并带
  **它自己的历史**；**hook 日志与超长结果重定向仍落在会话主人那一份**（刻意口径不变）。
- **运行中的工具与 LLM 请求是"可观测 + 可显式干预"的**（新增
  tool/README.md 文件表 4 行与
  tool_run_registry.dart）：
  ① 所有工具调用走 `WorkspaceToolRunner` 的**同一登记入口**；
  ② 超过阈值（默认 **300 s**，与 `terminal` 缺省软超时同值）**每次运行只 warning 一次**——
  会话一条 `llm_hidden` + `core.log` 一行；
  ③ 广播站点位 **`system.tool.timeout`** 报"句柄 + 已执行时间 + 命令内容"；
  ④ `GET /api/tools/running` 只读快照 + `POST /api/tools/running/{handle}/close`；
  ⑤ 内置工具 **`tool_runs`**（`action=list` / `action=close`，作用域 = 自己 + 直属下级，越权拒绝）；
  ⑥ **不自动杀**：超时只 warning，关闭必须显式，且用户（右栏）/ 插件（执行站 `tool.close`）/
  agent（`tool_runs`）**走同一个实现**；句柄不跨进程重启存活（旧句柄回"已失效"）。
- **工具软超时与"转 hook"两端一致**（[tree_local_exec/README.md](packages/tree_local_exec/README.md)、
  tool/README.md）：
  `timeout_seconds` 在**本地与 SSH 都兑现**为软超时（到点**不杀进程**、交还句柄，
  `0`/负值 = 永不软超时）；`terminal` 到点**先返回工具结果（批收尾）+ 会话继续**，
  命令结束经回调唤醒注入；SSH 侧为第三形态 `RunningSshExec`（不杀不重跑、结束补写输出与退出码、
  链路失活如实失败）。
- **工具结果"永远拿不到"时在把关处自动修复**（agent/README.md、
  tool_result_repair.dart）：
  引擎组装工具批时发现结果永远拿不到的卡 ⇒ 写回一段**如实**的失败信息（幂等、不新增消息、
  **不编造**退出码/输出/耗时）；未接线时退回老占位 `(该工具调用未完成，没有结果)`。
- **批一定会收敛，但"不切开批"与"工具执行完前不接受新消息"两条语义保留**（
  llm/README.md）：工具 `await` 期间按间隔**对账**——
  存储里若已有这次调用（`callId` 命中）的**真实结果**就采用它让批收尾（**绝不注入合成结果**）；
  没有就**继续等显式取消**。"沉默/等待/关闭/对账"全部落 `core.log`（引擎侧生命周期留痕）。
- **运行中的 LLM 请求也可观测、可关闭**（tool/README.md
  `llm_request_guard.dart`）：**连续零事件**达到阈值才登记（正常长生成不进表、不 warning）；
  被显式关闭 ⇒ 这一跳以**取消**收尾并掐掉底层订阅（HTTP/SSH 连接释放、插件收到取消通知）——
  插件挂住 / socket 挂住这条**无界**路径因此可关（此前它零日志、且"停止键"管不着）。
- **`message` 的附件支持跨机投递**（team/README.md 不变量 15 重写、
  files/README.md 不变量 9 补充）：
  local↔local（本机 `File.copy`）、local↔SSH、SSH↔SSH（含跨主机，**经本机中转**）四种组合都支持；
  判据是**有效 SSH 接线**（`teamSshConfigFor`），不是 `agent.sshConfig`；单文件 ≤32 MB；
  越界路径拒绝、部分失败如实回 `files_failed`；local↔local 的行为与文案逐字不变。
- **插话只打断目标那一轮**（agent/README.md 不变量）：
  给主 agent 发消息**不再连带取消**它名下的临时员工（它们继续跑、完成报告照旧注入）；
  终止在途临时员工只有两条**显式**路径（用户 `stop` / 在它的视角里按停止）。

- **没有任何硬超时：限制只有两类（心跳丢失 / 软超时），且软超时之后只允许显式关闭**（
  llm/README.md 不变量 2 加强、
  [tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 2 加强、
  [plugin/README.md](packages/tree_core/lib/src/plugin/README.md) 不变量 8 加强，
  **用户断言 2026-10-03**：「仍旧无任何硬超时，所有超时限制仅限于心跳丢失或软超时（超时后仅允许显式关闭）」）：
  工具侧 `exec(timeout:)` 到点**不杀进程**（转后台 / 交还句柄）；**`llm.call` 的 `timeout` 到点不再中止**
  （只留痕 + 登记成"可关闭的运行"，回包照旧送达、**结果不丢**，`0` = 永不软超时）；
  会话请求悬挂（**零事件**，插件挂住 / socket 挂住那条无界路径）同样登记进同一张表；
  **显式关闭只有一个实现**——用户右栏「正在执行的 tool」/ 插件执行站 `tool.close` /
  agent 内置工具 `tool_runs action=close` / REST，四者等价，关闭即让在途调用收敛并释放连接。
  边界情形（建连握手、vision 上传 / 取响应、`file_service` 的 `archive`/`git` 超时、启动预热预算、
  进程关停宽限、单实例握手、插件启动探测、传输层 5 次重试上限）在文档里**逐条归名**，
  不与"运行的超时"混淆。

## [1.0.1] — 2026-10-03

### 断言变化（新增 / 修改的 README 不变量）

- **临时成员下拉里看得见「是否在工作中」**（[lib/README.md](lib/README.md) 不变量 22、
  [test/subagent_view_test.dart](test/subagent_view_test.dart)，**用户 2026-10-03**：「临时成员下拉里要看得见"是否在工作中"」）：
  在跑的条目多一个**克制**的状态指示（小圆点 + 「工作中」，跟随主题色），空闲态不加噪音，**主会话那条永不显示**；
  数据源是面板已有的 `_workingSubagents`（`agent_status` 带 `subagent_id` 的子级帧分流进去的那份），以**只读**参数
  传给切换器——**不**塞回 `SubagentTranscript`（那是"过程 / 入口"的分栏），主视角的发送键 / 停止键语义不变（只认 `own_running`）。
- **插话只打断目标那一轮：发给主 agent 不影响它名下的临时员工**（agent/README.md 不变量 13、
  [docs/team.md](docs/team.md) §4，**用户 2026-10-03 硬断言**：「发消息给主 agent，其子 agent 不受影响（和『发消息给子 agent，
  父 agent 及其他子 agent 不受影响』一致）」）：`_interruptForNewMessage` **只**标记目标 `(agentId, sessionId)` 那一轮，
  不再连带取消同一会话里它名下的临时员工——它们继续跑、完成报告照旧注入发起者；父那轮若正卡在 `subagent` / `wait_for`
  上，按"正在执行的工具跑完才收敛"把新消息排队等它返回。终止在途临时员工仍只有两条**显式**路径：用户 `stop`（按 agent，
  仍连带它名下的）与"在某个临时成员视角里按停止"（`sub_…` ⇒ 只停它自己）。
- **临时员工的入口列表落盘；运行态与停止只作用在「当前视角那个人」身上**（[lib/README.md](lib/README.md) 不变量 21/22、
  agent/README.md 不变量 16、
  [server/README.md](packages/tree_core/lib/src/server/README.md) 不变量 15，**用户断言 2026-10-03**：
  「进入某个临时成员的选项经常会无端变化」+「临时成员的运行情况不应影响主 agent 运行情况……只有切到对应视角后才改停止按钮，
  且仅停止对应临时成员」）：① 新增只读 `GET /api/agents/{agentId}/subagents?session_id=`（`ApiPaths.agentSubagents`）：
  数据源就是那份落盘名册（`data/<agentId>/<sessionId>/subagents.json`，[store/README.md](packages/tree_core/lib/src/store/README.md) 不变量 11），
  **不含** `agent` 运行配置快照；跨会话不保留照旧（只回该会话、删会话即随之消失，不新增任何跨会话存储）。
  前端 `SubagentTranscript` 多一层名册：入口 = 名册（权威、稳定）∪ 消息流观察到的，名字与「谁召来的」名册优先；
  拉取失败**不清空**（保留上一次）；切 agent / 换会话时名册层与消息层**一起**清。
  ② `agent_status` 的加法键 `own_running` / `subagent_running`：只有**主 agent 自己**的帧带 `own_running`，
  子级帧靠 `subagent_id` 区分（不冒充主 agent）；「自己收尾了、名下临时员工还在跑」时**照样发一条**
  （`own_running: false` + `subagent_running: true`）——以前这种时刻什么都不发，主视角的停止键就一直亮着。
  ③ `stop` 传 `sub_…` ⇒ `cascade: false`：只停它自己（父 / 兄弟 / 其他成员 / 团队都不受影响），
  停止回执与补推的 `idle` 都带它自己的帧标记（前端只收它那一份「工作中」）。
- **结果永远拿不到的工具卡：引擎在把关处自动修复**（agent/README.md 不变量 15、
  llm/README.md 不变量 6、[store/README.md](packages/tree_core/lib/src/store/README.md) 消息口径，
  **用户口径 2026-10-03**：「在引擎的把关处，失败时自动修复」）：历史里 `kind=tool` 且 `tool_result` 为空的卡
  = 那次调用被停止 / 异常 / 核心重启收尾（结果**永远拿不到**；正在跑的调用不在历史里，不会误伤）⇒
  引擎组装工具批时把失败信息**写回同一张卡**（幂等、不新增消息：`tool_call_id` 不能重复）并把这份失败信息
  用于本次请求；写回走注入的 `ToolResultRepair`（引擎不认识存储层），核心接到 `ConversationService.repairToolResult`：
  存储层写回 + 补一条 `tool_end` 帧（界面把那张一直"运行中"的卡填成失败）。未接线 = 老行为（只在送模型那份补一句占位）。
  顺带：`ToolRunRegistry` 的 warning / `stuck_tools` 阈值 **120 s → 300 s**（与 terminal 的缺省软超时同值——
  "warning / stuck_tools / 转后台 hook"三件事在同一秒数上一起发生）。
- **核心日志有唯一出口，且永不抛、永不阻塞**（新增
  [util/README.md](packages/tree_core/lib/src/util/README.md) 不变量 8、
  [tree_core_cli/README.md](packages/tree_core_cli/README.md) 不变量 1 补充）：
  所有 `[core:*]` 日志 = stderr（逐字不变）**加**落盘 `<数据根>/logs/core.log`
  （8 MiB × 5 轮转、行带 pid）；写文件失败只提示一次并降级为纯 stderr；关停 `flush()`。
  应用侧据此在「设置 → 核心日志」提供"查看最近 N 行 / 打开日志目录"（经握手 `data_root`）。
- **握手新增可选字段 `data_root`，且可选字段必须向后兼容**（
  [tree_protocol/README.md](packages/tree_protocol/README.md) 握手字段表 `data_root?`、不变量 4 补充）：
  为空时不写键 ⇒ 老前端零感知；缺失/脏值一律宽容读成空串、不抛。
- **逐调用用量账本（`usage.jsonl`）的契约与落账口**（新增
  [store/README.md](packages/tree_core/lib/src/store/README.md) 不变量 12）：
  一行一次 LLM 调用（`at` / `source` / `model` / `prompt_tokens` / `cached_tokens` /
  `completion_tokens` / `estimated` / `duration_ms`）；**每一跳都记**（端点不回 usage 时用本地估算并标
  `estimated`），插件接管跳记 `source=plugin`、内置压缩记 `source=compact`、执行站 `llm.call` 记
  `source=llm.call`；`cached_tokens` 缺失写 `null`（不编造 0）；**`messages.jsonl` 的 `usage` 键集逐键不变**（有断言钉住）。
  压缩的"来源 / 是否降级 / 插件为什么没接管"随一条**落库**的通知可见（刷新后仍在，手动压缩同样留痕）。
- **「本轮调用列表」必须覆盖"没有对话帧的用量"**（新增 [lib/README.md](lib/README.md) 不变量 20 ④）：
  压缩那两路（内置 `compact`、插件中转经执行站 `llm.call`）只写 `usage.jsonl`、**不发对话帧**
  ⇒ 面板除挂载读一次外，还必须在 `llm_hidden` 系统提示帧到达时（自动/手动压缩都会来）与
  离开 `compacting` 状态时**重读账本尾部**；读一次就"记牢"会让用户点了压缩却永远看到「0 次」
  （用户 2026-10-03 真机：账本里那笔 `llm.call` 360269/缓存 360192/7607/49511ms 明明在，面板显示 0）。
- **中栏消息流的补页补偿必须取"实测高度差"，不得取"滚动范围差"**（
  [lib/README.md](lib/README.md) 不变量 19 补充）：懒构建列表未到底时 `maxScrollExtent` 是外推值
  （误差 ∝ 剩余条数），用它做补偿会在补页帧产生上千像素跳变；补偿量取自视口内锚点的**实测顶边差**，
  并以"视口高 × 2"限幅兜底；补页与淘汰不同帧；视口内「占位槽 → 真消息」须预补偿。
- **插件面板的动作回传判据是 `params.event`，不是 `method`**（
  [docs/plugin-development.md](docs/plugin-development.md) §7.2 补线上形状）：
  核心发的是 `{"method":"event","params":{"event":"plugin_ui_action", …}}`；
  `activity` 槽位 = 活动栏图标 + 左栏整页；压缩中转 payload 另带**可选**键
  `usage_file` / `recent_usage`（最近 50 行逐调用用量，总线侧限幅、缺键 = "没有这条通路"、
  fail-open 绝不影响压缩）——compact 面板据此把"来源"列显示出 `builtin` / `llm.call` / `plugin`
  与每次调用的耗时、token（`cached_tokens` 缺失时留白、不编造 0）。

## [1.0.0] — 2026-10-03（首个开源版本）

### 断言变化（新增 / 修改的 README 不变量）

- **SSH 那条线怎么拿到完整记录：找本机那条线代查；`message` 的附件只在本机工作空间之间可用**
  （team/README.md 不变量 10 补充与 15、
  workspace_prompt.dart、[docs/team.md](docs/team.md) §6）：
  ① 系统提示词的工作空间软约束**按模式**写明：`activity.log` **不是完整记录**（只有
  `[start]/[done]/[error]/[blocked]/[stale]` 这类生命周期行，写回时还会截断——够判断"谁在动、卡在哪"，
  不够复盘"到底做了什么"）；**SSH 那条线**（工作空间在远端）看不到本机、日志也在远端，要完整查询就用
  `message send_message` 找**工作空间在本机**的团队代查，并可请它用**自己的终端**（`scp` / `rsync` 之类）
  把**原文件推到远端**；**本机那条线**照做，并把结论或落地的远端路径回给对方。
  ② `message` 的 `files` 附件**只在本机工作空间之间可用**（⇒ **1.0.1 起已扩展为跨机投递**，
  见上方 `## [1.0.2]` 与 team/README.md 不变量 15）：任一侧是 SSH 就不投递、
  明确回一句"未投递"，消息本身照常送达（工具描述里的 `files` 参数同步写清这条边界，免得模型以为跨机能带附件）。
- **Tree 在"带着 RedirectionGuard"启动时会自愈重启；安装器改经 shell 启动**
  （[docs/architecture.md](docs/architecture.md) §13 不变量 11、`docs/known-issues.md` #16，
  **用户断言 2026-10-03**：「这是 known-issue 好像，上一轮修复没修好吗」）：
  Windows 11 的 RedirectionGuard（`EnforceRedirectionTrust` = 0x1）让进程**拒绝跟随"非管理员创建的"重定向点**，
  而它**沿调用链传播**（实测：`Tree.exe` → `tree_core.exe` → 集成终端里的 shell → 用户在那个 shell 里跑的命令
  全是 0x1，而 `explorer.exe` 及其派生的一切是 0x0）；**安装器是提权进程**，它在安装末尾拉起 Tree ⇒
  整棵 Tree 进程树都拒绝跟随 `windows/flutter/ephemeral/.plugin_symlinks/*` ⇒ Tree 终端里的
  `flutter build windows` 必然失败（CMake `add_subdirectory … is not an existing directory`），
  而同一个命令在用户自己开的终端里能成功——**这就是 #16 的真相**（旧结论"环境侧、代码改不了"只对了一半：
  链接是"不受信任的装入点"这半改不了，但"谁被这条策略约束"这半是我们自己的）。这条策略**清不掉**
  （`SetProcessMitigationPolicy(id, 0)` → `ERROR_ACCESS_DENIED`）、**也没有创建期开关**，所以：
  runner 启动时读一次 `GetProcessMitigationPolicy(ProcessRedirectionTrustPolicy)`，非零就**经 explorer
  重新拉起自己**（explorer 那条链实测 0x0）后退出；`--tree-rt-selfcheck` 只报状态与决定（打包自检 / 用例用，
  不起 Flutter）；重启失败或重启后仍非零 ⇒ 往 **stderr** 留一句可读的话再照常启动（不静默、不把用户挡在门外）。
  安装器里"启动 Tree"改成经 `explorer.exe`（`Filename: "explorer.exe"; Parameters: """{app}\{#AppExe}"""`），
  否则新装的实例一出生就带着这条缓解。
  终端侧的防呆也**补全并改正**了：除原来的系统措辞（`不受信任的装入点` / `untrusted mount point` /
  `无法遍历该路径`）外，**CMake 措辞**（`add_subdirectory given source … which is not an existing
  directory` **且**同时出现 `.plugin_symlinks`——单看是通用措辞，故判据是"两半同时命中"）也认；
  指引文案从"先去管理员终端 `flutter pub get`"改成"**退出 Tree 从开始菜单重开一次**（新版本启动时会自愈）
  ／先在系统终端里跑这条命令"——用户实际踩到的正是 CMake 那种措辞，而上一轮的关键字里没有它。
- **`subagent`（临时员工）的使用策略写进三处提示词资产：工具描述 / 系统提示词 / 内置 Spec**
  （tool/README.md 不变量 12、[docs/architecture.md](docs/architecture.md) §8.1）：
  口径统一为——**什么时候用**（边界清晰、可独立完成的子任务：多份文件的同类改动、独立检索与调研、各自可验收的
  验证；要同时推进就用 `background` 一次开几个）、**什么时候不用**（单文件小改、顺手就能干完的活、验收标准
  还说不清的事、为绕开工具/权限/上下文限制的套娃、原样转包）、**`task` 必须自包含**、**只有职责/范围一致才复用**
  `subagent_id`、**并行按文件/目录划分**（共享同一工作空间）、**套娃只用于把同一个大任务拆细**（层级有上限）、
  **与 `team` 的边界**（跨会话长期协作 / 需要正式团队流程才用 team）。落点：`SubagentTool.spec()` 的
  `description`；`defaultSystemPromptSeed` 新增「临时员工（subagent）使用策略」章
  （system_prompt_file.dart）；内置规范 general-task（v8）/ hard-task（v8）
  新增「成员 vs 临时员工（轻量并行）」判据、team-meeting（v6）把临时员工纳入"会议不许开工"的禁止面
  （builtin_specs.dart）。注意：已有工作空间的 `.self/system_prompt.md`
  是用户文件，要拿到新种子需「重置」（[known-issues.md](docs/known-issues.md) #5）。
- **中栏的窗口坐标实时化：拇指跟手、落点到位、只缓存坐标附近**（[lib/README.md](lib/README.md) 不变量 19②③、
  `docs/known-issues.md` #19，**用户断言 2026-10-03**：「页面上滚，拇指不动」「可以拖动拇指上滑，但很怪，
  且有些部分未渲染」「松开后拇指回落到底部或顶部，但中间页面不会随其回落」与「计算当前窗口在整个历史中的坐标，
  右侧拇指位置按坐标计算，保持仅缓存该坐标附近的历史，其余均丢弃，接近再加载，注意保证用户鼠标滚动丝滑流畅」）：
  窗口坐标（`MessageWindowCoordinate`：本帧构建到的下标区间 + 全局条数）**每帧**刷新——由滚动通知与
  构建两侧驱动（滚动**不重建父组件**，早先只在 `build` 里注册一次帧后回调 ⇒ 滚动期间零上报），权威区间取自
  渲染树里 SliverList **这一趟真的布局过**的子项（`childScrollOffset != null`；被 `AutomaticKeepAlive`
  留在树里的屏外子项不算），itemBuilder 收集的区间只作兜底；**拇指直接监听坐标**（滚动只重绘拇指、
  不重建列表）；落点按坐标算（以视口第一条为锚点、占位区 88px/条）并在松手/点击后用实测落点
  **反馈校正 ≤3 次**（用户一动即放弃）；补页的缺口**在视口顶切开**（先补视口及以下、再补"整段在视口上方"
  那份走高度补偿，避免上方由占位变实把正在读的一段推走）；补页 + 淘汰**同一时刻只跑一趟**、
  视口附近已加载好时零网络零 `setState`；淘汰口径 400 → **200 条**（"仅缓存坐标附近的历史，其余均丢弃"）。
- **终端：拼音不再漏进 shell（输入法通道不许回推 `setEditingState`）；清屏键真的清屏**
  （[lib/README.md](lib/README.md) 不变量 14、`docs/known-issues.md` #20/#21，
  **用户断言 2026-10-03**：「模拟终端又出问题，且清屏键无效」）：
  ① 输入法通道**绝不回推** `setEditingState`（唯一一次是 `attach` 时把模型清空）——回推会走引擎
  `TextInputModel::SetText(text)` 的**默认参数**（`composing_range = TextRange(0)` 折叠 ⇒ `composing_ = false`），
  紧接着的 `SetComposingRange` 开头就是 `if (!composing_) return false;`，救不回来；组字态一没，
  `AddText`（只有 `composing_` 为真才"删掉组字文本再插入"）就从"替换组字区"退化成"追加" ⇒
  拼音累积后被"只补差额"当成新定字转发给 PTY（引擎源码 `af7e796e…` 坐实；同一天同一条链路的第二次踩坑）；
  ② 清屏 = **本地立刻清**（往 `VtScreen` 喂 `ESC[2J` + `ESC[3J` + `ESC[H`：清屏 + 清历史 + 游标归位，
  并复位回滚视图）**＋ 仍然把 `Ctrl+L`(`0x0c`) 送给 shell**——只发 `0x0c` 是"交给 shell 办"，
  而本机默认 shell 是 `cmd.exe`（没有 `Ctrl+L` 绑定）⇒ 按下去什么都不发生。
- **关闭按钮默认不是退出**（[lib/README.md](lib/README.md) 不变量 7、[docs/architecture.md](docs/architecture.md) §1）：
  关闭窗口改为隐藏到系统托盘，核心与在跑的任务继续；真退出只有托盘菜单与设置页两条明确路径，
  都先让核心优雅退出再销毁窗口。安全底线：托盘装不上就绝不隐藏、核心启动失败的错误页不拦关闭。
- **同一数据根只允许一个实例**（[lib/README.md](lib/README.md) 不变量 8、[docs/architecture.md](docs/architecture.md) §1）：
  UI 在拉起核心前先抢一把回环端口锁（锁键 = 数据根），第二个实例握手确认后立刻退出、并把已有实例的
  窗口叫到前面，绝不拉起第二个核心；端口被别的程序占用时照常启动（不因为撞端口把用户挡在门外）。

- **LLM 传输层有限重试**（llm/README.md 不变量 11）：最多 5 次重试、
  退避 `5/10/20/40/80s`（累计 155s），且**只在这一次尝试一个事件都还没交给上层时**重试——半路断流（已有增量）不重试，
  4xx / 流中 error 帧 / 取消 / 传输层已关闭不重试，退避等待可取消；**每次重试前先产出 `LlmRetryNotice`**
  （落成 `llm_hidden` 的进度消息），用户不会对着两分多钟的空白猜是不是卡死了；**总结器走同一条传输层**，
  它的进度经 `CompactionService.noticeSink` 落成同一种消息。
- **`llm_hidden`：用户看得见、模型看不见**（llm/README.md 不变量 12、
  agent/README.md 不变量 3、
  [store/README.md](packages/tree_core/lib/src/store/README.md) 不变量 10）：失败 / 停止提示与**重试进度**照常落库、
  照常下发（前端当普通气泡），但引擎重建请求时**整条跳过**（压缩重试进度同理）；`kind` 保持 `text`——
  不做新 kind 的理由：`system` 会被读成 system prompt，「进不进提示词」与消息类别是两件正交的事。
- **工具批是原子的：批中途的注入不切开它**（llm/README.md 不变量 6）：
  一条 assistant 的 `tool_calls` 与它的**全部** tool 结果必须相邻；落在批中途的 hook 提示 / 用户插话
  一律推迟到该批结果之后——工具结果逐条落库（远端 SSH 上的慢工具尤其容易让注入卡在两条之间），
  就地发会把批切成"后半批没有 `reasoning_content`"，请求随即变成"以 tool 结果收尾、前面那条
  `tool_calls` 没有 reasoning"⇒ 端点 400。**判据是"这一轮还在飞"**：不止"批已有结果"，
  **这一跳的思考已落库、工具卡还没回来**（插话落在工具执行期间）时也要推迟——就地 flush 在
  "还没东西可发"时会清空待回传的思考，那段 CoT 丢失、紧接着的批以"没有 reasoning"收尾，同样 400。
- **会话历史懒加载 + 直达底部**（[lib/README.md](lib/README.md) 不变量 14）：历史接口加 `limit`（末尾 N 条）/
  `before`（更早的一页，游标 = 当前最老那条 id）与 `has_more`/`total`；面板一次只拉 200 条并给
  「加载更早」入口（滚到顶自动拉、前插补偿滚动位置）。**直达底部**同时修硬：懒构建列表的
  `maxScrollExtent` 是估算值，跟随模式下改为**粘底**（贴住就跟着长高走，用户一上滚立刻停手），
  且程序化跳底期间不再把滚动通知误判成"用户上滚"（长会话导入"划不到底"的真根因）。
- **用户可以直接给临时员工发消息、停它，且"停"与"错"在发起者那边区别对待**
  （packages/tree_core/lib/src/agent/README.md 不变量 12、
  [lib/README.md](lib/README.md) 不变量 18）：界面复用 `user_message` 帧（收件人是 `sub_…`）→
  会话层 `sendToSubagent`：消息按 `role='user'` + **它的标记**落库（它自己的历史按标记取，发起者的模型
  上下文看不到它）、它正在跑就先**打断**（与主 agent 插话同一口径）、跑完把报告注入发起者会话；
  **人为中止（用户停止 / 插话）不注入结束提示**（用户自己说原因，且他往往马上又发一条让它接着干），
  **出错导致的中止照旧注入**（否则发起者以为活还在干）；
- **右下角那个圆键两态：生成中且输入为空 = 停止键**（[lib/README.md](lib/README.md) 不变量 14、
  [lib/ui/widgets/stop_button.dart](lib/ui/widgets/stop_button.dart)）：一开始打字就换回发送键（发送本身就意味着
  "中止在途那一轮并另起一轮"），标题栏不再重复放一颗停止键；成员面板输入行同一口径（可顺手暂停 teammates）。
- **Ctrl+J 终端：回滚缓冲 + 在终端里给会话发消息**（[lib/README.md](lib/README.md) 不变量 14）：
  主屏整屏滚动出去的行进历史（上限 2000 行，备用屏与滚动区域内部不进——xterm 口径），鼠标滚轮翻回去、
  滚到底自动恢复跟随，翻上去时工具条给「已回滚 N 行」胶囊；**`#TSend "一段话"` / `#TSend @<文件路径>`**
  直接在终端里给当前会话发消息（走 composer 同一个发送口），实现是**按键层拦截**：以 `#` 开头且仍是
  `#TSend` 前缀的那一行只在本地缓存，一旦不是它就把缓存**原样补发**——对 shell 与用户而言等于没拦过。
- **进临时员工视角不新开窗口**（[lib/README.md](lib/README.md) 不变量 18 ③④）：借父 agent 的窗口，只把
  **对话数据**与**上下文长度条**换成它的（`ui/services/conversation_view.dart` 的 `viewMessages` / `viewContext`
  是唯一口径），输入框锁成只读；**切换的 UI 在输入框右下、发送键左侧**（与会话切换同族的胶囊 + 下拉）；
  **进入视角后锁定会话切换**（`SessionPicker.locked`：图标变锁、点它只说原因、右键重命名/删除一并关掉）。
- **终端支持中文输入（输入法通道）**（[lib/ui/services/terminal_ime_input.dart](lib/ui/services/terminal_ime_input.dart)）：
  终端没有输入行 ⇒ 必须挂一个活着的 `TextInputClient` 才收得到 IME 组字（真机现象：终端里打不出中文）；
  组字中只交**已定字**（拼音敲到一半的 "ni" 绝不进 shell），可打印字符只从这条路来（键盘事件再取一次
  会发两遍），控制键仍走 `Focus.onKeyEvent`。
- **打包不许让图标字形静默缺失**（[tool/package_windows.dart](tool/package_windows.dart)）：构建改用
  `--no-tree-shake-icons`，并在打包后逐个人 `lib/` 里用到的 `Icons.*` 对字体 cmap，缺一个就失败并点名
  （真机现场：临时员工入口那颗按钮**画不出字形**，看着像"黑的"——发布版子集里没有 `badge_outlined`）。
- **思考模型的每条 assistant 都带 `reasoning_content` 键**（llm/README.md 不变量 13）：
  真端点实测（`deepseek-flash` @ `api.deepseek.com`，请求带 `tools`）：末尾 assistant（或末尾 tool 结果所属的
  那条 assistant）带 `reasoning_content: ""` 是 **200**，**整个键不给**才是 **400**
  `The reasoning_content in the thinking mode must be passed back to the API.`——端点只查**键在不在**，
  不查内容。于是"这一跳没有思考可回传"的正确表达是**空串**：模型某一跳没产出思考时（真机现场
  2026-10-03 10:10:41 契门会话，收尾正文没有思考卡、队友插话正好落在它前面）省略键会把整个会话打成 400。
  历史翻译（`LlmMessage.thinkingTurn`）与工具循环在途那一跳（`LlmSession.thinkingTurn`）**同口径**，
  字节一致才不丢前缀缓存；非思考模型（`thinking: false`）**一个键都不发**（OpenAI 系端点拒绝不认识的字段）。
- **提问的 `createdAt` 严格递增**（agent/README.md 不变量 8）：
  `QuestionStore.add` 把提问时间抬成"全库严格递增"（与消息时间戳同一条规则，共用 `monotonicStamp`）——
  否则同一毫秒的两条在 `GET /api/questions` 的"最新的排前面"里顺序漂移（`List.sort` 不保证稳定）；
  装载旧文件只读不改，不追改用户数据。
- **grep 的三个数字各管一件事**（[tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 7）：
  `scannedFileCount` 是计数、`scannedFilePaths` 只留 20 条抽样、`GrepQuery.maxResults`（默认 200）是命中行数上限。
- **成员与 leader 共享工作目录与 SSH、私有状态按 agent 分栏**（team/README.md 不变量 2/3/4）：
  成员 yaml 里的 `workspace_dir` **不生效**、`ssh:` 缺省取 TOP 的、`.self` 落在 `.tree/<agent_id>/`。
- **删 agent 有两道闸门，且删除路径与 team 工具同规则**（[server/README.md](packages/tree_core/lib/src/server/README.md) 不变量 12、
  team/README.md 不变量 12、[lib/README.md](lib/README.md) 不变量 9）：
  有下级成员必须显式 `?cascade=1`（否则 409 + `cascade_required`，避免留下"删不掉、停不了、广播够不着却还能干活"
  的孤儿成员），**任一相关会话正在运行也拒绝**（409 + `running`，先停止并等它空闲——`stop` 抢不动正在执行的工具，
  核心不替用户等待）；通过后按「停 → 排水 → 清提问 → 叶→根删 → 回填 `team_member_count`」执行，删完不留 `data/<id>`。
- **悬空团队指针启动自愈**（team/README.md 不变量 12：
  `team_repair.dart`）：上级被删的成员重挂到 TOP 且整棵子树的 `team_id`/`level` 一起平移；团队也没了就把最上层孤儿
  升为独立顶层 agent；`team_id` 悬空但父链完好按父链修正。每个被改的 `agents/<id>.yaml` 先备份 `.bak.<n>`（n 递增、
  绝不覆盖），幂等。
- **伪终端（PTY）交付原始字节、缺口如实报、句柄不留孤儿**（[tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 8/9/10）：
  `PtySession`（`startPtySession`）提供交互式伪终端：输出是**原始字节**（不解码、不清洗 ANSI）、键盘输入、改尺寸、
  退出码，`close()` 幂等且收掉进程；Windows 走 **ConPTY**（`dart:ffi` 直调 kernel32，阻塞读放独立 isolate），
  POSIX 走系统 `script`，后端或 API 缺失一律**显式抛可读错误**（`PtyUnsupportedException`），
  **绝不静默降级**成无 TTY 的一次性 `exec`；改尺寸做不到时只记日志不抛。
- **Ctrl+J 打开集成终端（真 PTY），且与焦点无关**（[lib/README.md](lib/README.md) 不变量 14、
  terminal/README.md）：输入框那块整体换成终端面板并**主动展开**
  （面板高 40%，可拖），再按一次回到输入框；终端**没有输入行**——按键逐键译成终端字节（回车 / 退格 / 方向键 /
  Ctrl+字母 / UTF-8 可打印字符），Ctrl+J 留给切换。快捷键绑在 MainPage 顶层的 `CallbackShortcuts` + 全局
  `TerminalToggleRequest` 上：**焦点在文件树 / 代码编辑器 / 详情页 / 终端自身时照样唤起**，连「没有任何主焦点」
  那种情况也冒泡得到——此前挂在输入框上的局部快捷键只在输入框有焦点时才收得到。核心开**真伪终端**
  （Windows ConPTY / POSIX `script`），输出按 **base64 原始字节**走已有的那条 WS（`terminal_open/input/resize/close` 上行，
  `terminal_ready/output/exit/error` 下行），前端用自制 VT 解析器还原成屏幕（光标定位 / SGR / 备用屏 / 宽字符）。
  **两个后端都是真 PTY**：远端（SSH）agent 走 SSH 会话通道 + `pty-req`（dartssh2），并**复用那条已建好的 SSH 连接**
  （不为终端再连一次），远端的 `terminal_ready.cwd` 是空串——远端工作目录由 `SshWorkspaceIO` 自己解决，界面显示「工作区」；
  判据是**有效 SSH**（成员跟随团队 TOP，见不变量 15）。没接线时回可读错误，**绝不**悄悄在本机给远端 agent 起一个终端；
  连接断开 / 换 agent / 关面板都会收掉 shell，不留孤儿进程。协议完备性门禁要求核心逐一显式处理四种上行帧。
- **源码模式按语言着色，且只能编辑纯文本**（[lib/README.md](lib/README.md) 不变量 12）：**不引第三方高亮包**，
  一张规则表 + 单遍扫描（关键字 / 类型 / 字符串 / 注释 / 数字 / 注解 / 函数名）；只在 ≤ 128 KB 时着色（超过退回单色，
  保证输入不卡），记号按「文本 + 配色」缓存；是否文本**看字节**（前 4 KB 有 NUL 就当二进制）。只读闸门：图片 / PDF / Office、
  **被截断的大文件**（写回等于截短文件）、含 NUL 的二进制、外部显式传入的 `readOnly`。保存一律走核心并带 `if_size` 做外部改动检测
  （不符 → 409 → 覆盖保存 / 放弃并刷新 / 取消）；自动保存只做**失焦与离开**，没有定时器（可在设置里关）。
- **分屏只做二分**（[lib/README.md](lib/README.md) 不变量 13）：左右 / 上下可切、分隔可拖、
  每格独立打开与保存、太窄降级成单窗格；换文件 / 关窗格前先 `confirmLeave()`（开着失焦保存就静默写回，关着就问一次）。
- **同一个文件的两个窗格共享一份编辑缓冲**（[lib/README.md](lib/README.md) 不变量 13、
  [known-issues #11](docs/known-issues.md)、[editor_buffer.dart](lib/ui/services/editor_buffer.dart)）：两侧共用**同一个**
  `CodeEditingController` 与同一份 `dirty` / `saving` / `loadedSize`——一边打字另一边立刻可见，任一窗格保存成功两边一起
  变成已保存、`if_size` 冲突流程不变；控制器归缓冲所有，两个窗格都关掉之后才释放。
  **这推翻了旧口径"同文件双开 ⇒ 非活动窗格强制只读"**：旧理由（两份缓冲互相覆盖）在共享一份缓冲之后不成立。
- **新增 `PUT /api/files/{workspaceId}/content`**（files/README.md 不变量 7/8）：
  源码编辑器按完整文本保存，本机与 SSH 都走已有的工作空间 IO 抽象（UTF-8 写入、原样保留换行；既有非 UTF-8 文件沿用原代码页，
  编不回去就**显式拒绝**而不是静默转码）；`if_size` 与当前字节数不符回 409（文件已不存在也算冲突、不带 `size`），
  越界路径 / 图片 / PDF / Office / 压缩包 / 含 NUL 的二进制 / 超 `maxWriteBytes`（4 MB）一律可读 400，
  远端取不到可用工作空间 IO 时不假装成功。
- **消息流改一行式：模型消息高亮，工具 / 思考各占一行，完整内容去右栏「详情」页**
  （[lib/README.md](lib/README.md) 不变量 11）：模型消息去掉整圈边框，改成左侧主色竖条 + 极淡同色底的**高亮块**；
  工具调用压成一行「中文标签 + 关键参数（等宽）」并在行尾给增量（编辑 / 写入按行数 `+N -M`）、转圈或箭头；
  增量**只从这次调用的参数算**（`edit` 取 `old_text` / `new_text`、`write` 取 `content`，即**核心 schema 的键名**；
  对错了键就是恒 `+0 -0`），编辑工具的**结果**只有「已替换 N 处」这类话、**不带 diff**，不许解析结果文本；
  参数不全 / 不是编辑写入类工具 ⇒ 行尾**不给数字**（`+0 -0` 是假信息，宁缺勿假），行数与核心 `LineSplitter` 同口径。
  思考压成一行「思考 · 首行摘要」；悬停图标提亮 + 底色，点击在中栏选中并自动切到右栏第 5 个内置页签「详情」
  （右栏收着就先展开），在那里摊开**完整**参数与结果。选中项用 `DetailSelection` 保存快照并按 id 帧后刷新——
  跑着的工具 / 思考内容是原地变更的；切 agent 或整表重拉时清空。中栏**不再就地展开**：一轮里工具几十条，
  卡片会把时间线切散。
- **输入框改成卡片式、附件在发送前就能预览**（[lib/README.md](lib/README.md) 不变量 10）：
  附件预览在上、文本域在中，底部一行左边「+」（添加文件 / 展开输入框）、右边只有圆形发送键；
  「展开」只把文本域原位变高（Esc 收起）且不动草稿与附件；附件一律可预览——图片给缩略图、
  其它给「图标+名称+大小」卡片，点开读**本机**文件（是不是图片看扩展名、是不是文本一律看字节：
  前 4 KB 有 NUL 就当二进制），文件不在或读不到时直说原因，不显示 0 B。
- **提问 `cancel` 与"记录是否还在"解耦**（agent/README.md 不变量 8）：
  删除 agent 会摘掉提问记录，此时 `cancel` 也必须完成在途等待的 completer——否则等答案的工具永远拿不到结果，
  那一轮不收敛、`isRunning` 永远为真、连 `stop` 都救不回来。
- **左栏列出全部 agent（含团队成员）**（[lib/README.md](lib/README.md) 不变量 6、[docs/team.md](docs/team.md) §7）：
  成员也是独立 agent 文件，点开就是它自己的会话；顺序 = 顶层在前（保持接口顺序）＋ 成员紧跟各自的
  TOP，`team_id` 指向的 TOP 不在列表里时兜底列在末尾。**成员其余口径不变**：工具根 / 系统提示词 /
  文件面板仍解析到 leader 的工作目录与 SSH，插件作用域仍按 `teamScopeId` 回指团队。

- **核心启动不被外设预热拖住**（[server/README.md](packages/tree_core/lib/src/server/README.md) 不变量 13、
  [known-issues #13](docs/known-issues.md)）：MCP 首次连接（**没有超时参数**）与插件启动（**逐家串行**、每家 20s）
  **只在握手之后**预热——并行、有界（预算 3s，超预算不再等）、绝不抛（单家失败只记日志）；
  模型那一轮由 `LlmAgentEngine.awaitReady` 有界等一次预热，不会"悄悄少掉插件/MCP 工具"；
  每段往 stderr 打 `[core:boot]` 分段耗时。此前两段都排在握手**之前**，任何一家外设卡住都会让界面
  看到「核心进程未能启动（等待核心进程握手超时 25s）」。
- **成员 yaml 里的 `workspace_dir` 是"共享目录的镜像"**（team/README.md
  不变量 13）：写进去的是**有效目录**——TOP 显式配置的，或 TOP 未配置时的默认目录；在建成员时、核心启动自愈时、
  TOP 改目录的 PATCH 之后维护（写前备份 `.bak.<n>`、幂等；TOP 自己的配置**绝不改写**）。
  它**不参与运行期解析**（仍只看 TOP 那份），只为两件事：界面显示成员实际在用的目录；
  **TOP 被删后成员升为 TOP 的无损交接**（用户断言 2026-10-03：升级后**不可以**重新选择工作目录，
  配置不能留空、按 TOP 填写）。
- **消息输入框的文本域自己不画边框**（[lib/README.md](lib/README.md) 不变量 10）：装饰必须把
  `enabledBorder` / `focusedBorder` / `disabledBorder` / `errorBorder` / `focusedErrorBorder` 一并置空
  （统一常量 [input_style.dart](lib/ui/widgets/input_style.dart)）——只写 `border: InputBorder.none` 压不住全局
  `inputDecorationTheme`（解析顺序 focusedBorder → enabledBorder → border），表现是卡片里多出主题那圈绿框；
  代码编辑器（源码视图）同一条口径。
- **「这是远端吗」的唯一判据是「有效 SSH」**（files/README.md 不变量 9、
  team/README.md 不变量 3）：`teamSshConfigFor`（成员自己没有 `ssh:` 时跟随团队 TOP）
  贯穿工具层、文件面板、Git 面板与集成终端；此前文件面板只看 `agent.sshConfig`，把 SSH leader 的成员判成本机
  ——面板会拿一个远端路径去本机找目录（轻则"目录不存在"，重则读到本机同名路径），集成终端更会在本机起一个 shell。
- **运行模式与工作目录是团队级的**（[lib/README.md](lib/README.md) 不变量 15）：中栏左上角按**团队 TOP** 合成
  ——成员自己显式配的 SSH 优先、否则跟随 TOP；目录只认 TOP 那份（TOP 未配置时退回成员自己的镜像，
  因此永远显示真实目录而不是「选择目录」）；选目录**写入 TOP** 并提示"团队成员共用"；
  TOP 是 SSH 时成员**切不回本地**（核心没有"成员覆盖成 local"这个概念），界面如实拒绝并说明去哪改。
- **源码视图左侧有行号槽，且软换行感知**（[lib/README.md](lib/README.md) 不变量 12、
  [code_gutter_layout.dart](lib/ui/services/code_gutter_layout.dart)、[file_viewer.dart](lib/ui/widgets/file_viewer.dart)、
  [file_editor_test.dart](test/file_editor_test.dart)）：源码模式的**可编辑与只读两条分支**都画行号
  （图片 / PDF / Office 与 Markdown / SVG **预览**没有）；一条逻辑行软换行成多个视觉行时**只给首行编号**
  （续行不画数字），行号与正文必须用**同一套度量**——同一 TextStyle、同一 textScaler、同一内容宽度
  （窗格宽 − 槽宽 − 正文 contentPadding 左右 − 光标留白），否则折行点不同、从折行处开始数字整体错位；
  行号槽跟着正文**同一条滚动控制器**平移（不挂第二个 Scrollable）、把正文顶部 contentPadding 算进偏移；
  布局只在文本 / 可用宽度变化时重算，数字不参与命中与选择。
- **右栏文件面板是 VS Code 型资源管理器**（[lib/README.md](lib/README.md) 不变量 16，用户 2026-10-03：
  「现在太简陋了，对标 VS Code」）：① **口径变化（不是漏改）**：旧的「单层列表 + 面包屑进子目录」换成
  **惰性加载的嵌套树**（展开时才拉那一层）——面包屑取消，头部显示「根目录 + 同步作用域」，**同步作用域改由选中项推导**
  （选中目录 = 它自己，选中文件 = 其父目录），**展开状态跨刷新保持**（工具写文件、上传、切执行模式重拉之后不塌）；
  ② **行只有名字 + 类型图标**（行高 22 / 字号 13，行内左右 padding 6）：大小与修改时间两列**下到悬停 tooltip**
  （目录给「N 项 · 时间」，没加载过子项时只给时间、**不编数字**），超长名 `ellipsis`、tooltip 第一行永远是全名；
  ③ 图标与颜色是纯函数 `fileTreeVisualFor`（路径 / 是否目录 / 是否展开），**色板写死不跟主题色**（跟主色走整棵树会变成
  一坨同色），源码家族取自 `code_highlight` 的 `languageForPath`（不抄第二张扩展名表）；④ 箭头只在目录上（另有等宽空槽
  保证同级对齐）+ 每层 1px 缩进引导线 + 整行悬停 / 选中（左侧 2px 主色条）+ ↑/↓/←/→/Enter/F2/Delete 键盘导航；
  ⑤ **git 状态染色**：`GET .../git-status` **只拉一次**缓存在面板状态，整行名字染色 + 行尾 M/U/A/D/R/I
  （VS Code gitDecoration 口径，被忽略更淡），**目录聚合子项状态**（删除 > 修改 > 未跟踪 > 新增 > 重命名 > 忽略）；
  `is_repo=false` / 端点还没有 / 断网**一律静默不着色**（状态色是锦上添花，不能把它变成错误页），增删改后失效重拉；
  ⑥ **新建 / 重命名 / 删除**：名字校验（空 / 路径分隔符 / 非法字符 / Windows 保留名 / 同名）**前端先挡一道**，
  且创建前**重新列一次目录**复查——核心的写文本端点**没有「仅新建」语义**，重名会被静默覆盖；重名给**行内红字**，
  删除要确认（目录**显式** `recursive=1` 并在确认框里写明「里面的内容会一起删除」），**工作空间根永远不许删**（前后端各一道）；
  超大目录被核心截断时给一行「仅显示前 N 项」（`getFilesWithMeta` 保留 `truncated`，旧的 `getFiles` 会丢掉它）；
  ⑦ **树与查看器同屏（上下分栏）**：覆盖层口径**已被推翻**——它会让「打开文件后新建 / 改名 / 删除」根本点不到，
  `onPathRenamed` / `onPathDeleted` 接线也永远点不到；改成上下分栏（比例默认 0.4 且**记在面板状态**里），
  **没打开文件时树独占**（不留空分栏）；可用高度 < 200px 降级成**只显示查看器**；开 / 关查看器时文件子 Tab 区用
  `GlobalKey` **搬**进 / 搬出分栏而不是重建（展开状态、选中项、已加载的目录都不丢）。
- **文件面板的增删改与 git 状态端点**（files/README.md 不变量 10/11、
  [tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 12/13）：新增 `POST .../mkdir`、`POST .../rename`、
  `DELETE ...?path=[&recursive=1]`、`GET .../git-status`（路径常量取自协议包 `ApiPaths`，不写字面量）。结构改动
  **只走工作空间 IO 抽象**（本机 `LocalWorkspaceIO`、远端 SFTP 的 `mkdir` / `rename` / `remove`，**不起 shell**，
  因此没有引号 / 转义 / 远端有没有 coreutils 这些问题），三条硬口径：**绝不覆盖**（重命名目标已存在 → 409；SFTP 的
  `posix-rename@openssh.com` 本身就是覆盖语义，所以两端都先自检）、**绝不自动建父目录**（父目录不存在 → 400，
  静默建目录会把写错的路径变成「成功」）、**永远拒绝删工作空间根**（`path` 空 / `.` / `a/..` 归一化成根 → 400）；
  非空目录默认拒绝（409 + 可读原因里说明要带 `recursive=1`），远端后端没接线 → 可读 400，**绝不落到本机**。
  git 状态与 git 日志**共用** `GitOutput.statusArgs` / `parseStatus`（`--porcelain=v1 -z`，空格 / 中文 / 引号路径、
  重命名、暂存与工作区混合、未跟踪、被忽略、非法输入都有单测；条目上限 2000，超出即 `truncated: true`）；
  两侧都**不抛异常**：不是仓库 ⇒ `is_repo: false` + 空列表（面板空态，**不是** 400）。
- **成员面板列的是「自己的下属」，且根卡片如实标注**（team/README.md
  不变量 14、[lib/ui/services/teammates_view.dart](lib/ui/services/teammates_view.dart)，**用户断言 2026-10-03**：
  「凌川的成员里有凌川」）：`GET /api/agents/{id}/teammates` 的名单改成**以该 agent 为根的下属子树**——
  TOP 仍是整队（取值与顺序照旧），成员的子树通常为空；**绝不把自己 / 自己的兄弟 / 自己的上级列成「它的成员」**，
  `pending_member_count` 只数这份名单。以前一律取 `members(teamIdOf(id))`，而成员 `team_id` 回指团队 ⇒
  整队（含它自己）都成了「它的成员」，根卡片还硬写着「Level 0 · 团队负责人」。响应体新增 `self` 描述符
  （`level` / `is_member` / `top_agent_name`……），界面据此显示「Level N 成员 · 隶属「TOP」」；前端再
  **滤掉自己**一道（旧核心 / 中间态兜底），拿不到描述符时用 `agent.teamId` 兜底，**不编「我是负责人」**。

- **临时员工（`subagent`）工具：会话内的「临时员工」**（[store/README.md](packages/tree_core/lib/src/store/README.md) 不变量 11、
  tool/README.md 不变量 11、
  agent/README.md 不变量 10/11/12、
  [tree_core_cli/README.md](packages/tree_core_cli/README.md) 不变量 6、[tree_core/README.md](packages/tree_core/README.md)「临时员工给前端用的字段」；
  **用户断言 2026-10-04**）：模型可以现场召一个**临时员工**干活——召之即来、干完还在（同一会话内可复用）、可再派发
  （层级上限 3，超限给可读错误）。与 `team` 的本质区别是**它只活在会话里**：记录落在
  `data/<agentId>/<sessionId>/subagents.json`，不写 `agents/<id>.yaml`、不进 `agents()` / `teams()` / `members()`、
  不可被 `message` 寻址、不计 `team_member_count`；**删会话或删 agent 即随之消失**，且**跨会话一律不保留**
  （换会话查不到、拿别的会话的 id 复用给可读错误——不静默新建、也不错误命中同名条目）。它**继承发起者**：
  同一份工作空间根（私有状态归会话主人，工作空间里不留 `sub_*` 目录）、同一个**有效 SSH**、同一个模型与成员级覆盖；
  工具集继承读写/命令/搜索/待办/提问/规范/MCP/插件，但**没有** `team` / `message`（不能被派活、不能建队），
  而**保留 `subagent`**（允许把同一个大任务拆细）。
  它与其它工具**同权、同三站**，不开后门：走 `WorkspaceToolRunner._execute → BuiltinTools.run` 这条唯一入口，
  中转站 `system.relay.tool.pre/post` 能改它的参数与结果、广播站 `system.broadcast.tool.pre/post` 各发一条、
  执行站命令 `tool.call` 能调它（与模型调用同一路径、同一权限），`needsWorkspace('subagent')` 显式为 false。
  消息与帧都带 `subagent_id / subagent_name / subagent_parent_id / subagent_level`（`agent_id` 仍是会话主人，
  既有过滤口径不变），而父 agent 的**模型上下文**刻意排掉带标记的消息（工具批必须原子，否则带 tools 的思考模式
  端点 400）——只有后台完成报告（`kind = subagent_report`）既带标记、又进发起者上下文（否则「干完了却没人知道」）。
  运行键 = `(subagentId, sessionId)`：与「正阻塞等它的父那一轮」绝不撞键（撞了就是死锁），N 个后台临时员工各占各的槽位
  并行跑、逐个完成逐个注入（**不做**「只留最后一个」的单槽位）；`stop` 与新消息插话会连带停掉同一会话里正在跑的
  临时员工，否则父那轮会一直卡在等一个没人管的子任务上。
- **临时员工的消息与工具行在中栏打标，不冒充主 agent**（[lib/README.md](lib/README.md) 不变量 11）：核心把临时员工
  的一切都写进**会话主人**的消息流（`agent_id` 仍是主人，既有帧过滤口径不动），前端按 `subagent_id` /
  `subagent_name` / `subagent_level` 在**这一段开头**画一条「临时员工「名」 · 层级 N」标记（同一个人的连续消息与
  工具只在第一行顶一次，换人重新标）；`subagent` 工具卡片是普通工具卡片（中文标签「临时员工」，行正文给 `task`，
  复用与后台在行里带出来）。按 `subagent_id` 分组 / 按 `subagent_parent_id` 树形展示是后续渲染——字段已经全在
  帧与历史接口里。
- **待处理成员红点接上真实计数**（team/README.md 不变量 14、
  [docs/team.md](docs/team.md) §7）：`GET /api/agents` 的 `pending_member_count` 此前**从不被赋值**（恒 0），
  而 `docs/team.md` 写着「未就绪成员会在 leader 上显示红点」——左栏那排红点与角标因此**永远不亮**。
  现在按**与成员面板同一个名册口径**数：TOP 数整队、成员只数自己那棵子树里未分配模型 / 待审核的成员
  （成员不把整队的待办算在自己头上）；面板与徽章由同一个 `_rosterOf` 决定，不会出现「面板空、红点亮」。
- **文件面板三改：目录在左（可收起）+ 图标改成中性跟主题走**（[lib/README.md](lib/README.md) 不变量 16③/⑧，
  **用户断言 2026-10-04**：「文件查看器塞在目录下限制了大小，把目录放左边（允许折叠）」「文件为什么是这种橙色，
  改成图二的样式」）：① **布局从上下改回左右，上次的理由一并推翻**——上下分栏把查看器压扁（代码是按行看的，
  高度比宽度更吃紧），改成**左栏目录 / 右栏查看器**（比例默认 0.3、可拖、记在面板状态）；查看器工具条新增箭头键
  切换「目录收起 / 显示」，收起后查看器占满整格；**意愿与"这一刻能不能显示"分开**——可用宽度 < 400px 时降级成
  **只显示查看器**并在工具条上如实写出原因，拖宽右栏目录自己回来。② **图标改成中性单色**
  （`fileTreeIconColor(scheme) = onSurfaceVariant`）：目录收起 / 展开都是描边文件夹（状态交给左侧箭头），各类型靠
  **形状**区分——**推翻旧的「写死色板、不跟主题色」**（那正是用户看到的"这种橙色"），颜色只留给 git 状态
  （名字染色 + 行尾字母，口径不变）。③ 顺手修掉两处窄栏位溢出：目录头部标题走 `Flexible` + 省略号，查看器头部按
  宽度把预览切换 / 复制 / 下载收进「更多」菜单（动作键统一 28px 紧凑尺寸）。
- **首次使用的八步新手引导（处处可跳过）**（[lib/README.md](lib/README.md) 不变量 17，**用户断言 2026-10-04**）：
  顺序 = 用户定稿的 模型配置（设置页）→ 创建 agent → 配置模型信息 → 配置工作目录 → 启用插件 → 文件浏览 →
  Ctrl+J → demo 输入（「创建一名成员，负责插件开发」）。浮层**非模态**（每一步的「带我过去」要打开真实界面，
  模态会挡住它们）：设置页模型一节 / 建 agent 对话框 / 右栏「模型信息」·「文件」页 / 插件面板 / 集成终端 /
  工作目录选择器；除最后一步外只做导航，最后一步把 demo 那句话**填进输入框、不自动发送**。
  「下一步（跳过这步）」与「跳过引导」都能收工，都记进 SharedPreferences（UI 级偏好 `tree.onboarding.v1`）⇒
  之后不再自动弹；设置页新增「新手引导」卡片可**重新显示**。跨面板动作走全局广播（`ComposerPrefillRequest` /
  `WorkspacePickRequest`，与 `TerminalToggleRequest` 同一范式），右栏页签用「索引 + 请求序号」表达。

- **「全部折叠」不再「点了没反应」**（[lib/README.md](lib/README.md) 不变量 16⑤，**用户 2026-10-04**：
  「这个全部折叠点击为啥没反应」）：那一刻树本来就是全收着的，于是点了个"合法但看不见效果"的按钮。
  现在**没有展开项时这颗键置灰**（tooltip 明说「没有展开的目录（都收着呢）」，右键菜单里同一口径），
  真收了就**滚回顶部**（VS Code 同款）——每次点击都有可见反馈；顺带补一条回归测试：展开两层嵌套目录后
  点它，子行全部消失、箭头回到收起方向。

- **详情页的「变更」一段：写入给内容、编辑给带上下文的 diff**（[lib/README.md](lib/README.md) 不变量 11，
  **用户断言 2026-10-04**：「写入的具体内容呢？编辑做成 diff 的输出格式（最好带少量几行上下文方便用户阅读）」）：
  `write` 摊开写进去的**内容本身**（不再只有「内容长度 15720 字符」；超 2000 行 / 128 KB 才截断并如实标注），
  `edit` 给**带上下文的变更块**——`-` 旧行 / `+` 新行 / 无前缀是上下文，上下文取自**磁盘当前内容**（按这次调用的
  `new_text` 定位后上下各 3 行），行中间的替换按**整行**标出来（不是并列贴两段碎片）；定位不到（文件之后又被改过）
  或读不到就**如实说明**并退回「查找 / 替换」参数视图——绝不把原文伪装成 diff。纯函数在
  [tool_change_view.dart](lib/ui/services/tool_change_view.dart)（可单测），读文件要工作空间 id：`DetailPanel` 从
  FilePanel 拿到 `workspaceId` / `teamId` 后透传给 `ToolDetail`。

- **详情页变更按源码渲染 + 翻历史也给 -/+ + 临时员工独立视角 + 上下文用量隔离**（[lib/README.md](lib/README.md)
  不变量 11 / 18，**用户断言 2026-10-04**）：① `write` 的内容与 `edit` 的变更块**按源码着色**（整段词法结果按行切片：
  块注释 / 多行字符串跨行不断色，见 [code_highlight_lines.dart](lib/ui/services/code_highlight_lines.dart)）；
  ② `edit` 定位不到（文件之后又被改过）时**不再什么都不给**：退回「只用调用参数」的 `-` / `+` 变更块，并如实标注
  「上下文不可得」（那份上下文当时没存下来——要带上下文地翻历史需要核心在编辑时就把它记下来，见下条待办）；
  ③ 临时员工的输出**不进中栏主消息流**，在「调用它的那次 `subagent` 工具调用的详情页」与「它自己的工作进度页」里看，
  两处共用同一份过程渲染；④ 语义对齐：它与**发出这次调用的那个 agent** 同级（**不是**与 teammates 同级），入口挂在那个
  agent 的会话头上，措辞「由「X」召来 · 第 N 层」，不复用团队的「层级」一词；⑤ **它的上下文长度不计入主 agent 的读数**
  （实时帧带 `subagent_id` 不记账、历史恢复跳过带标记消息），只在它自己的视图里显示。

- **详情页的选中可以「再点一次取消」**（[lib/README.md](lib/README.md) 不变量 11，**用户断言 2026-10-04**）：
  点工具行 / 思考行 → 右栏「详情」摊开完整内容；**再点同一条 → 取消选中**（详情页回空态）——
  省得把鼠标移到详情页去点「关闭详情」。实现是一条 `DetailSelection.toggle()`，工具行与思考行共用
  （一边能取消、一边不能会很别扭）。

- **中栏消息流是"按全局下标寻址的窗口"**（[lib/README.md](lib/README.md) 不变量 19、
  [server/README.md](packages/tree_core/lib/src/server/README.md) 不变量 14，**用户断言 2026-10-04**：
  「右侧滑块位置按全局长度算，滑到哪加载哪，限制缓存长度，仅缓存窗口附近的消息」「回到底部按钮直接重载入历史」）：
  整份会话流当**槽位表**（下标 0 = 最旧那条，`null` = 还没取回来，列表里画成等高占位槽）⇒ 表长**只随新消息增长**
  （加载 / 淘汰都不改变它），右侧滑块改成**按全局下标算几何**（原生 `Scrollbar` 跟着"已构建内容的估算范围"走，
  窗口化列表里必然乱跳）；列表把本帧构建到的下标区间帧后报给面板，面板只补那一段
  （历史接口新增 **`from=<下标>`** 与 **`at=<id>`**，任何路径都回 **`offset`** = 这一页第一条的全局下标）、
  并淘汰离视口 400 条以外的槽位（**正在流式 / 正在跑工具的消息永不淘汰**，末尾 200 条常驻）；
  **「回到底部」= 重载末尾一段**（窗口换成"末尾页 + 比它新的实时尾巴"）再直达底部，不再在几千条估算高度里做滚动动画；
  视口**上方**补页按高度差补偿滚动位置；定位目标那一页额外钉住不被淘汰；临时员工的消息按槽位渲染成**零高度**
  （不变量 18① 的口径不变：临时员工的产出仍不进主消息流）。
- **中栏右侧只有一条滑块，且拖拽"抓哪儿是哪儿"**（[lib/README.md](lib/README.md) 不变量 19③，
  **用户断言 2026-10-03**：「这个滑块乱跳（主对话框）」）：中栏消息流**必须显式关掉**桌面自动挂上的原生
  `Scrollbar`（`ScrollConfiguration.copyWith(scrollbars: false)`）——它与自绘的 `MessageScrollbar` 会落在同一条
  14px 窄带里，原生那条按"已构建内容的估算范围"画拇指，窗口化列表里必然乱跳；
  `MessageScrollbar` 的按位置反解必须是绘制几何的**严格逆**（`messageScrollbarIndexAt`），且**拖拽期间几何输入与
  拇指位置都钉住**（指针为准、松手再对齐真实下标），滑块能指到的最靠后下标是 `total - 看得见的条数`（贴底同义），
  拖到最底下 = 直达底部。
- **集成终端：输入法只补差额 + 原样回显；能选、能复制粘贴**（[lib/README.md](lib/README.md) 不变量 14，
  `docs/known-issues.md` #15，**用户断言 2026-10-03**：「中文输入下模拟终端出 bug。还有没法选中文字，没法复制粘贴」）：
  输入法通道**只补差额**（平台送来的永远是 `TextInputModel` 的整段文本；组字尾巴一个字都不发，尾巴被引擎连在
  提交结果前一起送回来也要剥掉）且**原样回显**（一个字都不改 `setEditingState`）——旧实现截断模型 + 强制折叠
  选区，会让引擎的 `AddText` 从"替换组字区"退化成"追加"，拼音原文于是漏进 shell（真机截图已实证）；
  同一链路报一次**光标那一格**（`setEditableSizeAndTransform` + `setMarkedTextRect`）供 IME 候选窗定位。
  终端新增**选中 / 复制 / 粘贴**：左键拖拽取选区（坐标是"历史 + 屏幕"拼成的绝对行号，输出与回滚都不丢锚点，
  resize 清选区）；`Ctrl+Shift+C` / `Ctrl+Insert` / **有选中时的 `Ctrl+C`**（没选中时仍是 `0x03` = SIGINT）复制；
  `Ctrl+V` / `Shift+Insert` / 右键菜单粘贴（`\n` → `\r`，应用开了 `?2004` 时包 `ESC[200~ … ESC[201~`）；
  粘贴**不过** `#TSend` 拦截层。
- **本地/远端执行环境对齐"用户自己的终端"；终端会翻译"不受信任的装入点"**
  （[tree_local_exec/README.md](packages/tree_local_exec/README.md) 不变量 14/15、[lib/README.md](lib/README.md) 不变量 14、
  `docs/known-issues.md` #16/#17/#18，**用户断言 2026-10-03**：「Tree 的 terminal 和我（用户）直接在本机使用的 terminal
  在行为上有分歧」「SSH 下也有类似情况（上次我有 nvcc，另一个 agent 没有）」）：① **本地**执行 / 本地 PTY / 后台 hook
  的环境按**登录口径重建**（机器级 `HKLM\…\Session Manager\Environment` + 用户级 `HKCU\Environment`；`Path` 机器级在前，
  其余同名用户级覆盖；`REG_EXPAND_SZ` 按合成后的表展开；**注册表没有的继承变量原样保留**；任一步失败**整体退回继承**）
  ——纯继承会让 agent 少用户配的 PATH 项、多启动方注入的项（实测连带把 shell 选成 MSIX 打包版 pwsh）；② **SSH 远端命令
  默认套登录外壳**（`bash -lc '<cmd>'` → `sh -lc` → 原样发的三级回退，一次连接只探测一次，`ssh.login_shell` 可换模板 / 写空串关掉，
  命令走 POSIX 单引号转义），因为 exec 通道是非登录 shell ⇒ agent 看不到 `nvcc` 这类 profile PATH；`resolveRemoteRoot`
  随之改用**带标记**取远端 HOME（profile 欢迎语不再污染解析）；③ 终端把操作系统那句没法照做的话翻成指引
  （`不受信任的装入点` / `untrusted mount point` ⇒ "先去管理员终端跑一次 flutter pub get，见 #16"），跨帧稳健、每会话一次。
- **终端文字输入必须带视图 id**（[lib/README.md](lib/README.md) 不变量 14、
  [docs/known-issues.md](docs/known-issues.md) #12，**用户断言 2026-10-04**：「模拟终端现在中英文都无法输入」）：
  可打印字符**只**从平台的文本输入通道来——键事件那条路对它们一律判 `ignored`（引擎在键事件被判 `handled` 时
  **就不再派发文字**，两条路天然互斥、不会重复输入），而这条连接**必须带 `viewId`**（`View.of(context).viewId`，
  与 `EditableText` 同口径）：缺了 Windows 端 `TextInput.setClient` 直接报错、平台侧 `active_model_` 一直是空的，
  键盘交出来的文字被 `TextHook` **静默丢掉** ⇒ 一个字都打不出来；`test/terminal_panel_test.dart` 钉住发给平台的配置。

### Added（首个版本总览）

- **单进程桌面形态**：Flutter 界面 + 纯 Dart 核心 `tree_core`（可编译成单文件，约 10 MB）；
  核心只监听 `127.0.0.1` 随机端口，一次性 token 经 stdout 握手下发；关窗时优雅退出，不留孤儿进程。
- **agent 团队**：leader 用 `team` 工具建成员、审核闸门（无模型 + 待审核不接活），
  `message` 工具派活 / 广播 / `wait_for` 等交付；成员与 leader **共享同一个工作目录**（同一个项目）。
- **Spec（规范）体系**：内置 general-task / hard-task / team-meeting / plugin-creator，自定义规范落工作空间；
  索引与"已选全文"进系统提示词，`spec select` 直接返回全文。
- **MCP**：stdio 与 Streamable HTTP 两种传输、懒连接、心跳判活、工具命名空间化（`mcp__<服务>__<工具>`）。
- **插件与站点体系**：进程外插件（行分隔 JSON-RPC 2.0）+ 四类站点 / 17 个点位——广播、执行（fs / terminal /
  agent / ui / llm / tool / session）、中转（工具前 / 工具后 / LLM 接管 / 请求改写 / 压缩 / 系统提示词）、收集（工具申报）；
  插件可申报 UI 槽位与自己的工具。指南见 [docs/plugin-development.md](docs/plugin-development.md)，
  示例住在插件仓（raditree/tree-plugins，本地 clone 在桌面仓的 `plugins/`；2026-10-17 前的
  `examples/plugins/` 已随五个插件迁完而删除）。
- **SSH 运行模式**：工具、文件面板、Git 面板同一套语义；**成员跟随 leader 的 SSH**（同一台远端主机、同一个根）。
- **私有状态按 agent 分栏**：`.self/…` 真实落在 `.tree/<agent_id>/.self/…`（提示词 / 规范 / 长结果 / 活动日志）；
  团队共享项目文件、各自保留私有状态；核心启动时一次性迁移旧 `.self`。
- **会话并行**：同一 agent 的不同会话**并行**运行；同一会话内串行、新消息插话打断。
- **提问回路**：`ask_user_question` 落盘 + 卡片作答 / 取消 / 重启补答；右栏「问题回复」跨会话查看。
- **可复现的打包**：一条命令出便携 zip（构建 + 编译核心 + 拷 `pdfium.dll` + 写使用说明 + **自检** + 压缩），
  可选 Inno Setup 安装包（每用户安装、卸载不动用户数据）。

- **提示词资产索引**：模型看到的每一段文字（默认系统提示词 / 拼装顺序 / 内置 Spec 模板 / 插件指南副本 / 附件片段 /
  工具描述 / 会话状态 / 压缩摘要）在 [docs/architecture.md §8.1](docs/architecture.md) 有一张「源码 ↔ 运行期落点」对照表，
  改提示词不必再 grep 全仓；同时把「**侦察从文档开始**」（README → docs 索引 → 模块 README 的不变量 →
  development / known-issues → 再进代码核对）写进系统提示词与 general-task / hard-task 的 Recon 阶段。

### Changed

- **派活与回信归集到发起会话**：`message` 默认把接收方归集到"发起这一跳的会话"，
  teammates 窗口因此能看到成员进度与回信（此前会落到成员/leader 的默认会话，界面上什么都看不到）。
- **移除「消息切入设置」**：行为固定为"同会话插话打断 / 跨会话并行"，不再有死开关。
- 超长工具结果改为**重定向到工作空间**并只给模型预览（省 token、保全文）。

### Fixed

- **前缀缓存**：重建历史改为逐字复用"实发那一份"、系统提示词按会话钉住、Spec 快照冷热形态统一
  ⇒ 长会话不再每轮 0 命中（[known-issues #6](docs/known-issues.md) / [#8](docs/known-issues.md)）。
- **本地执行不再被"等输入"挂死**：子进程禁用交互（`-NonInteractive` + 关闭 stdin）+ 裸 `echo` 兼容翻译
  （[known-issues #7](docs/known-issues.md)）。
- **团队不再"发消息后无回复"**：跨会话消息不再掐掉另一个会话在途的轮次；
  `wait_for` 之后 leader 一定能继续发言（[known-issues #9](docs/known-issues.md)）。
- **取消一切静态任务超时**：判活只认心跳 / 进程存活；远端成员失联以"显式错误 + 部分结果"收口，不静默丢消息。

### Docs

- 文档收口（面向开源）：精简入口 [README.md](README.md)；新增
  [docs/architecture.md](docs/architecture.md)（架构 + 跨模块不变量）、[docs/development.md](docs/development.md)（构建 / 测试 / 打包 / 发布）、
  [docs/team.md](docs/team.md)（团队语义）、[CONTRIBUTING.md](CONTRIBUTING.md)（开发规则约束）与
  [docs/README.md](docs/README.md)（索引）；每个模块 README 写清职责 / 入口 / **不变量** / 测试；
  服务端线时代的历史文档移入 [docs/archive/](docs/archive/README.md)。
- 新增**文档契约门禁**（`packages/tree_protocol/test/docs_contract_test.dart`）：模块 README 的不变量节、
  入口文档、docs 索引完整性都会被测试检查。
