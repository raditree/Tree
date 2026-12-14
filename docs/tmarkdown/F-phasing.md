# 分册 F：分期与每期规模（实测基线）

> 分册：主索引见 [tmarkdown-and-file-explorer-recon.md](../tmarkdown-and-file-explorer-recon.md)
> （需求总览 / 接线总图 / 拍板记录 / 任务拆分 / 门禁与范围都在主索引）。
> 日期：2026-12-12。用户要求：「**先分期，然后量好每期的改动文件规模**」。

---

## 0. 怎么读这份数字（口径先声明）

每个数字标了来源，**不要混用**：

| 标记 | 含义 | 可信度 |
| --- | --- | --- |
| **实测** | 2026-12-12 在 `plugins/tree.ui.default` / `plugins/files` / `plugins/tree.agent` 工作副本上数出来的**当前**行数 | 准确（可复算） |
| **≈ 新增** | 新文件的**落地后行数**估计（按本仓同类文件的注释密度：**代码 1 行 ≈ 注释 1.2 行**） | 估算，误差 ±30% |
| **≈ 改写** | 改动落在既有文件里的**净变化**（`+add −del` 的和） | 估算，误差 ±40% |

估算方法：拿本仓最近三次同类改动的实际 diff 做校准——
插件仓 `3c1147f`（顶栏三栏菜单 + 左栏两级树 + 读数搬家）14 文件 **+1129/−676**、`f208763`（圆角化，39 文件）**+740/−362**、
`d169bd1`（顶栏三栏菜单）单文件 ≈ +400。本仓的注释密度高（为什么这么做要写清），
所以"净新增行数"通常落在"实际改动行数"的 0.6~0.7 之间。

**一条硬口径**：每期的"改动文件数"只数**必须改**的；测试文件单列（它们与实现同批提交，但不计入风险面）。

---

## 1. 分期总表

分 7 期，每期**独立出包真机验收**。期与期的划分依据是「用户能感知的形态变化」，
不是「代码分层」——这样每期出包都有可看的东西。

| 期 | 名字 | 用户出包能看到什么 | 任务 | 跨仓 |
| --- | --- | --- | --- | --- |
| **P1** | 菜单换代 + tab 三条 | 右键菜单变矮变快（48→28px、300ms→90ms）；tab 多三条（资源管理器显示 / 复制路径 / 复制相对路径） | W-4 W-5 W-6 T1-3 T1-4 | 否 |
| **P2** | 文件树跟随 + 分类收口 | 打开文件时左边树自动展开并选中；三套扩展名表合成一套（行为不变） | W-1 W-2 T1-1 T1-2 | 否 |
| **P3** | 二进制与快捷键 | 点开 `.exe` 出「二进制文件不支持查看」；Ctrl+F 查找、Ctrl+H 替换、Ctrl+O、Ctrl+W 可用 | T2-1 W-7 T1-5 T1-6 | 否 |
| **P4** | 大文件不卡 | 3 MB 文件打开秒开、可滚全篇；点编辑才拉全文 | T2-2 T2-3 T2-4 | **是（files）** |
| **P5** | 内嵌文件卡 + 对话页附件 | 消息里的附件卡持久（切会话/重启后还在）；Markdown 里 `[](路径)` 出卡片、`![]()` 出图 | T3-1 T3-2 T3-3 T3-4 T5-1 T5-2 | **是（tree.agent）** |
| **P6** | 文档能力（折叠 / 懒渲染 / HTML / 流程图） | 嵌套折叠块可展开；大 Markdown 不卡；HTML 与流程图能画 | W-9 W-10 T4-1 T4-2 T6-1 T6-2 | 否 |
| **P7** | 渲染态编辑 + 交互按钮 | 双击渲染块就地改；`{{button:…}}` 可点 | T7-1 T7-2 | 否 |

> P6 是唯一"功能密度高但用户感知弱"的一期（折叠/HTML/流程图都是"有就用、没有也不影响主流程"），
> 可以按需砍成 P6a（折叠 + 懒渲染）/ P6b（HTML + 流程图）分两次出包。

---

## 2. 每期规模（实测基线 + 估算）

### P1｜菜单换代 + tab 三条

**实测现状**（要被改写的既有代码）：

| 文件 | 现有行数 | 要动的地方（行号实测） | 块体积（实测） |
| --- | --- | --- | --- |
| `lib/ui/widgets/subagent_view_switcher.dart` | **246** | `PopupMenuButton` @70 | **82 行** |
| `lib/ui/widgets/file_tree.dart` | **1645** | `_showContextMenu` @1131 | **67 行** |
| `lib/ui/widgets/file_sync_button.dart` | **412** | `PopupMenuButton` @273 | **49 行** |
| `lib/ui/widgets/session_list_panel.dart` | **794** | `showMenu` @123 | **45 行** |
| `lib/ui/widgets/window_chrome.dart` | **660** | `PopupMenuButton` @382 | **42 行** |
| `lib/ui/widgets/production_line_workbench.dart` | —— | `@2136` / `@1279` | **42 + 24 行** |
| `lib/ui/widgets/file_panel.dart` | **1091** | `_showTabMenu` @891 | **39 行** |
| `lib/ui/widgets/agent_list.dart` | **264** | `showMenu` @92 | **34 行** |
| `lib/ui/widgets/mode_switch.dart` | **79** | `PopupMenuButton` @48 | **29 行** |
| `lib/ui/widgets/production_line_panel.dart` | —— | `PopupMenuButton` @265 | **21 行** |
| `lib/ui/widgets/message_input.dart` | **1123** | `PopupMenuButton` @852 | **19 行** |
| `lib/ui/widgets/terminal_panel.dart` | **1229** | `showMenu` @375 | **15 行** |
| **13 处合计** | —— | —— | **508 行** |

**改动清单与体量**：

| 动作 | 文件 | 规模 |
| --- | --- | --- |
| **新增** `ui/widgets/context_menu.dart`（`showContextMenu` + `TreeMenuEntry` + 常量 + `TreeSelectionToolbar`） | 1 新文件 | ≈ 320 行 |
| **新增** `ui/services/workspace_reveal.dart`（相对↔绝对 / reveal / copy×2 / openWithSystem） | 1 新文件 | ≈ 150 行 |
| **改写** 13 处菜单调用（508 行 → 按 `TreeMenuEntry` 重写，每处平均 508/13 ≈ 39 行降到 ≈ 14 行） | 12 个既有文件 | ≈ 净 **−300** 行（−508 +190） |
| **删除** `file_tree.dart` 的 `_reveal`(25 行) + `_copyPath`(4 行)，改调插座 | 1 文件 | ≈ 净 −29 行 |
| **改写** tab 菜单（39 行 → 4 组 8~10 条，含条件项） | `file_panel.dart` | ≈ +35 行 |
| **新增** 测试 `test/context_menu_test.dart`（行高 / 转场 / 禁用项 / 快捷键提示位） | 1 新文件 | ≈ 180 行 |
| **新增** 测试 `test/workspace_reveal_test.dart`（四分支） | 1 新文件 | ≈ 110 行 |
| **新增** 测试 `test/context_menu_usage_test.dart`（扫源码禁用裸 `showMenu(`） | 1 新文件 | ≈ 50 行 |
| **改** `test/file_tree_explorer_test.dart`（**817 行**）里菜单相关断言 | 既有测试 | ≈ 改 40 行 |

**P1 总量**：实现 **16 个文件**（3 新 + 13 改）/ 测试 **4 个文件**（3 新 + 1 改）
≈ **新增 810 行 / 删除 340 行 / 净 +470 行**。
风险：**低**（无协议改动、无跨仓、13 处行为等价替换）。

---

### P2｜文件树跟随 + 分类收口

**实测现状**：

| 文件 | 现有行数 | 关键块 |
| --- | --- | --- |
| `lib/ui/widgets/file_tree.dart` | **1645** | `_expanded`/`_listings`/`_scrollIntoView` 私有态；`_loadDir` @277 |
| `lib/ui/widgets/file_viewer.dart` | **1810** | 类型常量区 **61 行**（`_FileType` + 5 张 `const List`）+ `_fileType` getter **10 行** |
| `lib/ui/widgets/file_tree_icon.dart` | **227** | 3 张 `Set` @90/@95/@100 + 3 处判定 @127/@141/@155 |

**改动清单**：

| 动作 | 文件 | 规模 |
| --- | --- | --- |
| **新增** `ui/services/file_kind.dart`（枚举 + `fileKindOf()` + 能力谓词） | 1 新文件 | ≈ 260 行（含注释；纯逻辑 ≈ 120 行） |
| **改写** 查看器类型判定：61 行常量区 + 10 行 getter → 调 `FileKind` | `file_viewer.dart` | ≈ 净 **−55** 行 |
| **改写** 树图标：3 张 Set + 3 处判定 → 读 `FileKind` | `file_tree_icon.dart` | ≈ 净 **−45** 行 |
| **新增** `ui/services/file_tree_reveal.dart`（通道 + claim） | 1 新文件 | ≈ 90 行 |
| **改写** `FileTree`：挂监听 + 逐级展开 + 选中 + 滚入视口 | `file_tree.dart` | ≈ +90 行 |
| **改写** `FilePanel`：`_openFile` 后发请求；tab 菜单加「在树中定位」 | `file_panel.dart` | ≈ +20 行 |
| **新增** 测试 `test/file_kind_test.dart` | 1 新文件 | ≈ 150 行 |
| **新增** 测试 `test/file_tree_reveal_test.dart` | 1 新文件 | ≈ 170 行 |
| **改** `test/file_tree_icon_test.dart`（**165 行**）/ `file_editor_test.dart`（**1042 行**）：**断言不许改**，只允许增 | 既有测试 | ≈ +60 行 |

**P2 总量**：实现 **5 个文件**（2 新 + 3 改）/ 测试 **4 个**（2 新 + 2 改）
≈ **新增 480 行 / 删除 100 行 / 净 +380 行**。
风险：**中**——W-2 是"行为必须逐字节不变"的重构，判据是**既有测试一条都不改**。

> **P2 落地记录（2026-12-13，已出包验收）**——估算与实际的偏差逐条记在下面，供 P3 起校准：
>
> | 项 | 估算 | 实际 | 偏差原因 |
> | --- | --- | --- | --- |
> | 实现文件 | 5（2 新 + 3 改） | **5（2 新 + 3 改）** | 一致 |
> | 测试文件 | 4（2 新 + 2 改） | **4（** 3 **新 + 1 改）** | 多出一个 `test/file_panel_reveal_test.dart`：T1-2 的接线（`_openFile` / `FileOpenRequest` / tab 菜单三处"谁在什么时机发请求"）与 T1-1 的通道+树落地是两件事，塞进同一个文件会让失败原因互相盖住；**既有测试仍是一行未改**（`file_tree_icon_test` / `file_editor_test` / `file_tree_explorer_test` 全部原样通过，所以"改既有测试 +60 行"这一项实际为 **0**） |
> | `file_kind.dart` | ≈260 | **≈290** | 每种 kind 都写了"为什么单列这一类"与降级契约；`imageOther` 这个取值是实测逼出来的（树认 `.psd` 是图片、查看器按文本兜底，两个事实都得表达） |
> | 查看器净变化 | ≈ −55 | **≈ −55** | 与估算一致（删 71 行常量+getter，换成 1 个 getter + 三处 switch 分支） |
> | 树图标净变化 | ≈ −45 | **≈ −30** | 合并后 `fileTreeVisualFor` 变成一个 13 分支的 `switch`（比原来的 6 段 `if` + 内层 `switch` 更啰嗦但更完备），源码家族抽成 `_codeVisualFor` |
> | `file_tree.dart` | ≈ +90 | **≈ +120** | 多出来的是"某一级打不开就停在那一级"的错误分支、`_generation` 世代校验（请求在途时切工作空间）、以及逐级展开的循环去重 |
> | `file_panel.dart` | ≈ +20 | **≈ +30** | 多出 `_revealInTree` 的注释（为什么从树里点开也发、为什么不在这里判可见性） |
> | 新测试体量 | ≈320 | **≈430** | 两个测试文件各带一套"假核心 + settleIo/pumpUntil"辅助；`file_tree_reveal_test` 的 10 条里有 3 条是失败路径（打不开 / workspaceId 不匹配 / 后挂载） |
>
> **落地时发现并写进代码注释的两个坑**（P3 起同类问题直接照抄结论）：
> ① **假核心的根目录列举不带 `path` 参数**、子目录带且**百分号编码**（`a/b` → `a%2Fb`）——
> 用原始查询串 `contains('path=a/b')` 数请求次数会永远数到 0，必须 `Uri.splitQueryString` 解码后再比；
> ② **`find.text('<basename>')` 会把 tab 条上的同名文本一起命中**——树里有 `c.txt`、tab 上也有 `c.txt`，
> 断言"树里那一行在不在"必须用 `FileTree.rowKey(path)`，否则第一版就是假绿。
>
> **一条行为变更**（三表合一的副产物）：`.mdx` 在树里一直是 Markdown、在查看器里一直是未知文本，
> 合并取事实口径统一成 Markdown ⇒ 查看器里多出"预览 / 源码"切换。已记进 `CHANGELOG.md` 与本插件的
> `lib/README.md` 不变量 40⑤。

---

### P3｜二进制与快捷键

**实测现状**：

| 文件 | 现有行数 | 关键块 |
| --- | --- | --- |
| `lib/ui/widgets/file_viewer.dart` | **1810** | `_buildBody` @697、`_buildUnsupportedView` @1527、`_handleEditorKey` @804 |
| `lib/ui/widgets/file_panel.dart` | **1091** | `_showTabMenu` / tab 条 |
| `lib/ui/pages/main_page.dart` | **2720** | `CallbackShortcuts` @777（**只挂 Ctrl+J**） |

**改动清单**：

| 动作 | 文件 | 规模 |
| --- | --- | --- |
| **改写** 查看器：二进制分支 → 「二进制文件不支持查看」卡（复用 `_buildUnsupportedView` 加一颗"用默认程序打开"） | `file_viewer.dart` | ≈ +45 行 |
| **新增** `ui/services/editor_commands.dart`（枚举 + 注册/派发/可用性 + 键位表） | 1 新文件 | ≈ 150 行 |
| **新增** `ui/widgets/find_bar.dart`（查找/替换条：命中计数、上下跳、单/全替换） | 1 新文件 | ≈ 380 行 |
| **改写** `file_viewer.dart` 接 `EditorCommands`（注册 save/find/replace/reveal/closeTab） | 同上 | ≈ +60 行 |
| **改写** `file_panel.dart` 挂 `CallbackShortcuts` 派发 | 同上 | ≈ +30 行 |
| **新增** 测试 `test/editor_commands_test.dart` | 1 新文件 | ≈ 120 行 |
| **新增** 测试 `test/find_bar_test.dart` | 1 新文件 | ≈ 220 行 |
| **改** `test/file_editor_test.dart`（1042 行）：二进制卡断言 + 不加破坏既有 | 既有测试 | ≈ +50 行 |

**P3 总量**：实现 **4 个文件**（2 新 + 2 改）/ 测试 **3 个**（2 新 + 1 改）
≈ **新增 875 行 / 删除 20 行 / 净 +855 行**。
风险：**中**——查找替换条是本批**新增 UI 体量最大**的一块（≈380 行），
且要处理"只读 / 分块浏览态下禁用替换"两个条件。

> **P3 落地记录（2026-12-13，已出包验收）**——估算与实际的偏差：
>
> | 项 | 估算 | 实际 | 偏差原因 |
> | --- | --- | --- | --- |
> | 实现文件 | 4（2 新 + 2 改） | **4（2 新 + 2 改）** | 一致（`editor_commands.dart` / `find_bar.dart` 新；`file_viewer.dart` / `file_panel.dart` 改） |
> | 测试文件 | 3（2 新 + 1 改） | **4（** 3 **新 + 1 改）** | 多出 `test/file_editor_commands_test.dart`（真点击/真按键的端到端 10 条）——键位表单测与"按键之后真的发生了什么"是两件事，混在一个文件里失败原因会互相盖住 |
> | `find_bar.dart` | ≈380 | **≈330** | 用 `TextButton` / `InkWell` 手写而不是搭 `Toolbar`，比估算省；`EscapeFindBarIntent` 在改用 `onSubmitted` 后删掉了 |
> | `file_viewer.dart` | ≈+60 | **≈+220** | 估算只算了"接命令"，没算**匹配 / 替换引擎**（`_recomputeMatches` / `_gotoMatch` / `_replaceCurrent` / `_replaceAll` / 可用性判据，约 160 行）——按分册 C 的分工它归查看器（条子是纯受控控件） |
> | `file_panel.dart` | ≈+30 | **≈+45** | 多了两条面板级命令的注册/注销与 `_onPanelCommand` |
> | **既有测试改动** | ≈+50 | **改了 3 条**（`file_editor_test.dart`） | 含 NUL 的文件从"只读正文 + 提示条"变成「二进制文件不支持查看」卡，3 条断言必须跟着改（**行为变更**，不是回归）；`file_kind_test.dart` 里 `canEdit` 一条同样翻了 |
>
> **落地时发现并写进代码注释的三个坑**（P4 起直接照抄结论）：
> ① **查找条控件类型必须恒定**：`if (open) FindBar() else SizedBox()` 会让列的子节点类型
> 在开 / 关之间变、Element 无法复用 ⇒ 每次输入 `setState` 都重建 State，焦点与已输入词全丢
> （现象是 Enter 永远不触发"下一条"）。正确写法是 `FindBar(visible: open)`；
> ② **Enter 走 `onSubmitted`，不是 `onKeyEvent`**：`TextField` 没有 `onKeyEvent` 参数；
> 外层另包 `Focus` 要么拿不到 primary（`canRequestFocus:false` 时按键根本不派发给它），
> 要么把焦点带出输入框。再配 `maxLines:1 + textInputAction` 才收得到；
> ③ **跳转不许抢焦点**：`_gotoMatch` 只设选区、不 `requestFocus`，否则下一次 Enter 就到正文去了。
> 测试侧同类教训：`enterText` **不建立平台输入连接**，`receiveAction` 需要在发送前先点一下
> 输入框；触发一次之后连接会被收掉，所以每次发动作前都要重新点（第一版就是"第一条过、第二条不动"）。

---

### P4｜大文件不卡（跨仓）

**实测现状**：

| 文件 | 现有行数 | 关键点 |
| --- | --- | --- |
| `plugins/files/lib/src/service.dart` | **671** | `content` 只认 `path`（@143-147） |
| `plugins/files/lib/src/local_files.dart` | **700** | `maxContentBytes` = 8 MB（@21）；`content()` @131 |
| `plugins/files/lib/src/remote_files.dart` | **889** | `maxReadBytes` 8 MB（@78）；`readChunkBytes` 已有（@84） |
| `lib/ui/widgets/file_viewer.dart` | **1810** | 一次性整份读 + `TextField` 全文 |

**改动清单**：

| 动作 | 仓 / 文件 | 规模 |
| --- | --- | --- |
| **改写** `content` 路由：解析 `start_line`/`line_count`/`max_bytes`，回 `total_lines`/`binary` | files · `service.dart` | ≈ +55 行 |
| **改写** 本机实现：带参数转调既有 `readFile(startLine, lineCount, maxBytes)` | files · `local_files.dart` | ≈ +60 行 |
| **改写** 远端实现：按行读（`readChunkBytes` 已有）+ `wc -l` 取总行数 | files · `remote_files.dart` | ≈ +95 行 |
| **新增** files 插件测试（三分支：无参数=逐字节不变 / 取中间 100 行 / binary 判定） | files · 测试 | ≈ 220 行 |
| **新增** `ui/services/chunked_text_source.dart`（`TextSource` 抽象 + `WholeTextSource` + `ChunkedTextSource`） | 1 新文件 | ≈ 320 行 |
| **改写** 查看器：浏览态接分块、编辑前拉全文 + 闸门 | `file_viewer.dart` | ≈ +180 行 |
| **新增** 测试 `test/chunked_text_source_test.dart`（3 MB fixture） | 1 新文件 | ≈ 200 行 |

**P4 总量**：实现 **5 个文件**（4 改 + 1 新）/ 测试 **2 处**
≈ **新增 1130 行 / 删除 30 行 / 净 +1100 行**（其中 files 插件 210 行、UI 880 行）。
风险：**中高**——唯一的**协议面增量**（虽全部可选、缺省行为不变），
且 `file_viewer.dart` 要同时容纳"整份 / 分块 / 编辑"三态。

> **P4 落地记录（2026-12-13，已出包验收）**——估算与实际的偏差：
>
> | 项 | 估算 | 实际 | 偏差原因 |
> | --- | --- | --- | --- |
> | files 插件 | 3 改 + 测试 | **3 改 + 1 条新用例** | 与估算一致；差异是**远端不用新写按行读**——执行站的 `ssh.file.read` 本来就支持 `start_line`/`line_count` 与 `raw` 分块，这里只把参数透下去（估算里那 ≈95 行的"远端按行读 + `wc -l`"实际是 **0 行**） |
> | `chunked_text_source.dart` | ≈320 | **≈360** | 多了 `TextWindow`（带 `startLine`/`atEnd`）与降级退回整份的分支 |
> | `file_viewer.dart` | ≈+180 | **≈+230** | 多出浏览态提示条（含"正在加载全文…"与进度）、滚动补拉的通知监听、编辑闸门的失败路径 |
> | 测试 | 2 处 | **3 个文件**（`chunked_text_source_test` 10 / `file_viewer_chunked_test` 7 / `file_editor_test` 改 1 条） | 插座单测与"查看器看到什么"分开——混在一个文件里失败原因会互相盖住 |
>
> **落地时才发现的坑**（P5 起照抄结论）：
> ① **远端不用新写按行读**：先查执行站契约再动手，`ssh.file.read` 早就有窗口参数与 `raw` 分块，
> 插件侧"再实现一遍"是纯浪费（也容易两处口径不一致）；
> ② **"不带参数逐字节不变"要连字段一起守**：第一版在老路径也塞了 `binary` 字段，
> 虽然没人读它，但判据是"多一个字段都不行"——测试直接红（这是好事，口径写进断言才守得住）；
> ③ **既有用例会被新分支"正确地"撞红**：`file_editor_test` 里 50 MB 的用例原来断言
> "说明原因（截断只读）"，P4 起它走浏览态、提示语变了。**这不是回归**，要按新口径改断言
> 并在 CHANGELOG 的行为变更节记一笔，别为了让测试变绿去迁就旧文案。

---

### P5｜内嵌文件卡 + 对话页附件（跨仓）

**实测现状**：

| 文件 | 现有行数 | 关键点 |
| --- | --- | --- |
| `lib/ui/text/markdown/ast.dart` | **198** | 无 `MdEmbed` 节点 |
| `lib/ui/text/markdown/inline_parser.dart` | **330** | `image: true` 已产出（@116） |
| `lib/ui/text/markdown/render.dart` | **747** | 图片分支只出 alt 文本（@446-453） |
| `lib/ui/text/markdown/styles.dart` | **340** | 要加内嵌卡三档高度常量 |
| `lib/ui/text/markdown/metrics.dart` | **331** | 要覆盖新块的高度预排 |
| `lib/ui/widgets/message_cards.dart` | **943** | `_buildAttachments` @430（临时卡片） |
| `plugins/tree.agent/lib/src/store/conversation_db.dart` | **797** | `'attachments': null` @543 |
| `plugins/tree.agent/test/conversation_db_test.dart` | **753** | 要补显示行断言 |

**改动清单**：

| 动作 | 仓 / 文件 | 规模 |
| --- | --- | --- |
| **新增** `ui/services/media_probe.dart`（时长 + 封面三级来源） | 1 新文件 | ≈ 420 行（mp3/wav/flac/m4a 时长 ≈180，封面 ≈140，缓存 ≈60） |
| **改写** AST：加 `MdEmbed`（path / image / size / kind / title） | `ast.dart` | ≈ +45 行 |
| **改写** 行内解析：`[](p)` 与 `![](p)` 产 embed（保留退化路径） | `inline_parser.dart` | ≈ +70 行 |
| **改写** 渲染：`MdEmbedCard` 三档高度 + 图片/封面/时长 | `render.dart` | ≈ +260 行 |
| **改写** 样式与标尺：三档高度常量 + `measureHeight` 覆盖 embed | `styles.dart`、`metrics.dart` | ≈ +90 行 |
| **改写** 对话页附件卡 → 复用 `MdEmbedCard` | `message_cards.dart` | ≈ 净 **−40** 行（930→去掉临时卡片，改调渲染层） |
| **改写** tree.agent 显示行：`attachments` 摘要 + 老库回填 | tree.agent · `conversation_db.dart` | ≈ +55 行 |
| **新增/改** 测试：`markdown_embed_test`(≈240) / `media_probe_test`(≈180) / `attachment_persist_test`(≈120)；改 `message_render_test`(329 行)、`conversation_db_test`(753 行) | 5 个测试 | ≈ +560 行 |

**P5 总量**：实现 **8 个文件**（6 UI + 1 新 + 1 tree.agent）/ 测试 **5 个**
≈ **新增 1130 行 / 删除 80 行 / 净 +1050 行**。
风险：**中高**——`media_probe` 是自研二进制解析（时长/封面），fixture 不好造假；
且要保证"拿不到媒体信息就退化成文件卡"的三级降级真的走得通。

> **P5 落地记录（2026-12-13，已出包验收）**——估算与实际的偏差：
>
> | 项 | 估算 | 实际 | 偏差原因 |
> | --- | --- | --- | --- |
> | 实现文件 | 8（6 UI + 1 新 + 1 tree.agent） | **11（6 新 + 5 改）** | 多出 `embed_path.dart`（"这个 href 是不是工作区文件"的判据有三个消费者，见主索引 §1 反补丁纪律）与 `file_meta_cache.dart`（目录列举缓存：5 张附件卡各发一次 `content` 只为取 size 是纯浪费） |
> | 测试文件 | 5 | **3 新 + 3 改** | 新增 `markdown_embed_test`(23) / `media_probe_test`(16) / `attachment_persist_test`(8)；改的 3 个是**行为变更的连带**（见下） |
> | `media_probe.dart` | ≈420 | **≈600** | 多出**字节还原**（`mediaBytesOf`）与 wav/flac 的小端/位字段分支；mp3 的 ID3 跳过与 Xing/VBRI 双路也比估的多 |
> | `embed_card.dart` | 并入 `render.dart` 的 ≈260 | **≈400（独立文件）** | 独立成文件是为了让 `metrics.dart` 能 import 同一个拆分函数（`splitEmbedRuns`）；塞进 `render.dart` 会形成 metrics↔render 的环 |
> | `render.dart` | ≈+260 | **≈+150** | 只加"拆分 + 铺列 + 卡/文本降级"，卡本身在独立文件里 |
> | `message_cards.dart` | ≈净 −40 | **≈净 −55** | 临时卡片（含 `_formatSize`）整个删掉，改为把附件元数据投影成 `MdEmbedCard` |
> | tree.agent | ≈+55 | **+98** | 多出"脏形状容错"（sembast 读回 `Object?`，一条脏行抛出去就是整个分页端点 500）与回填的"缺"判据 |
>
> **落地时发现并写进代码注释的四个坑**（P6 起照抄结论）：
> ① **结构指纹必须带档位**：段落原本只记字符数，`[](docs/a.md)`（3 行卡）与
> `[](docs/README)`（2 行紧凑卡）指纹同为 `p0.` ⇒ 高度缓存碰撞、第二条拿到第一条的高度
> （实测 43.4 vs 65.1）。这是 `markdown_embed_test` 的标尺一致性用例抓出来的；
> ② **卡不能塞进 `WidgetSpan`**：它比一行高，会让行高、基线、跨行框选一起错。
> 正确做法是把段落拆成"文字段 / 卡"交替铺进 `Column`（`SelectionArea` 仍认整棵子树，
> 所以选区照样连续）；
> ③ **`content` 端点对非图片回的是文本**（utf8 成功就文本、失败退 latin1），
> 所以媒体探测要先把它**逐字节还原**：`base64` 直接解，否则 `latin1.encode`
> （字符码点 ≤0xFF 时是精确逆运算）；含多字节字符会抛 ⇒ 明确放弃，不做"差不多"；
> ④ **字节序别混用**：RIFF/WAV 是小端，mp4 box 与 FLAC 位字段是大端。
> 第一版 wav 用大端读 `byteRate` ⇒ 一律返回 null（`media_probe_test` 直接抓到）。
>
> **两条行为变更**（不是回归，按新口径改了断言）：
> - `![alt](工作区路径)` 从"只显示 alt 文本"变成**内嵌预览**（图片出缩略图 / 视频出封面）。
>   外部 URL 仍是老形态。`markdown_parse_test` 与 `render_syntax_test` 的写法表随之更新；
> - 渲染能力清单（`render_syntax.dart`，模型照着它写）新增两条 `[](docs/a.md)` /
>   `![](a.png)`，并删掉旧的"图片只显示 alt 文本"。

---

### P6｜文档能力（折叠 / 懒渲染 / HTML / 流程图）

**实测现状**：

| 文件 | 现有行数 | 关键点 |
| --- | --- | --- |
| `lib/ui/text/markdown/block_parser.dart` | **513** | 无 fold；块扫描单遍 |
| `lib/ui/text/markdown/render.dart` | **747** | `_buildBlock` @239 是 **8 分支 switch** |
| `lib/ui/metrics/row_metrics.dart` | **431** | `RowExpandStore` 可复用 |
| `lib/ui/text/markdown/metrics.dart` | **331** | 要覆盖 fold / html / graph 高度 |

**改动清单**：

| 动作 | 文件 | 规模 |
| --- | --- | --- |
| **新增** `ui/text/markdown/registry.dart`（`MdBlockRenderer` 注册表 + 兜底） | 1 新文件 | ≈ 170 行 |
| **改写** `render.dart`：`_buildBlock` 8 分支 switch → 查表 + 兜底 | `render.dart` | ≈ 净 **−90** 行（switch 拆成独立 renderer） |
| **新增** 6 个 block renderer 文件（paragraph/heading/code/quote/list/table 各一，从 switch 搬出） | 6 新文件 | ≈ 520 行（搬移，非新增逻辑） |
| **改写** `metrics.dart` 同步查表 | `metrics.dart` | ≈ +60 行 |
| **新增** `ui/text/markdown/lazy.dart`（`ColumnLayout` + `WindowedLayout`） | 1 新文件 | ≈ 260 行 |
| **改写** AST + 解析：`MdFold`（同行标题、嵌套、未配对退化） | `ast.dart`、`block_parser.dart` | ≈ +180 行 |
| **改写** 渲染：折叠块（箭头 + 标题 + 块数 + `RowExpandStore`） | `render.dart`（新 renderer） | ≈ +140 行 |
| **新增** `ui/text/markdown/html_subset.dart`（白名单解析 + 渲染） | 1 新文件 | ≈ 420 行 |
| **新增** `ui/text/markdown/graph_view.dart`（`graph TD/LR` 分层布局 + CustomPaint） | 1 新文件 | ≈ 480 行 |
| **新增/改** 测试：`markdown_lazy_test`(≈200) / `markdown_fold_test`(≈180) / `markdown_html_test`(≈170) / `markdown_graph_test`(≈160)；改 `markdown_parse_test`(182)、`markdown_metrics_test`(114) | 6 个测试 | ≈ +830 行 |

**P6 总量**：实现 **14 个文件**（10 新 + 4 改）/ 测试 **6 个**
≈ **新增 2230 行 / 删除 120 行 / 净 +2110 行**（含 ≈520 行是**搬移**而非新逻辑）。
风险：**高**——这是全批**最大一期**，且 `MdBlockRenderer` 注册表要拆 `render.dart`
（747 行里最核心的 508~747 段），拆错会影响**所有已有 markdown 渲染**。

> 因此 P6 建议**再拆两刀**：
> **P6a** = 注册表 + 懒渲染 + 折叠（3 新 + 6 搬移 + 3 测试 ≈ 净 +1200 行）；
> **P6b** = HTML + 流程图（2 新 + 2 测试 ≈ 净 +900 行）。
> P6a 是"重构 + 折叠"，P6b 是"纯增量能力"，风险面完全不同。

> **P6b 已落地（2026-12-13，插件仓 `6617c68`）**，实际与上表的估算有四处偏差，记在这里
> 免得后来人拿上表对账时以为漏做了：
> 1. **HTML 走 webview**（用户 2026-12-13 拍板，推翻原 D7「不引 webview」）。因此多出
>    一项**工具链前提**：`webview_flutter_windows` 要求 C++23，**VS2019 的 MSVC 19.29
>    编不过**（`target_compile_features(cxx_std_23) is not known`），构建机必须装
>    VS2022（实测 17.14 / MSVC 19.44 可用）。这条不是代码改动，但不写进文档就会在
>    换机器时撞墙。
> 2. **流程图语法收窄到 ```` ```mermaid ```` 围栏**（只认 `graph`/`flowchart` 的
>    TD/TB/LR/RL 子集），不是"裸 `graph TD` 文本块"。
> 3. **不新增 AST 节点**：HTML 与流程图在 AST 里仍是 `MdCodeBlock`，靠围栏 info 由
>    `registry.dart` 的 `MdFenceSpecializer` 分派 ⇒ **解析层零改动**，`MdHtml`/`MdGraph`
>    两个设想的节点类型没做（也就不需要动 `ast.dart` / `block_parser.dart`）。
> 4. **注册表落点是"先查表、查不到落到内建 switch"**，不是把 8 分支整体拆成 8 个文件。
>    搬移那 520 行仍是 P6a 的活——本期只保证"加新能力不用碰那两个大文件"。
>
> 实际产物（8 个新文件 / +2483 行 / 3 个测试 51 用例）：`registry.dart`、`html_sanitize.dart`、
> `html_block_view.dart`、`graph_parse.dart`、`graph_view.dart` + 三个测试；
> `render.dart` / `metrics.dart` 只有少量接线（那两个文件当时正被 P5 改动交织，
> 未随本提交）。

> **P6a 已落地（2026-12-14）**——三块（W-9 拆表收尾 / W-10 懒渲染 / T4-1+T4-2 折叠）。
> 实际与上表估算的偏差，以及**一条口径翻案**，记在这里：
>
> | 项 | 估算 | 实际 | 偏差原因 |
> | --- | --- | --- | --- |
> | 实现文件 | 3 新 + 6 搬移 + 4 改 | **12 新 + 3 改** | 多出来的是**为解环而不得不有的叶子文件**（见下），不是功能膨胀 |
> | 测试文件 | 3 新 | **2 新 + 1 改**（`markdown_fold_test` 24 用例 / `markdown_lazy_test` 14 用例 / 改 `render_syntax_test` 一处） | 折叠与懒渲染各自独立成文件；`render_syntax_test` 加一条"清单说支持折叠 ⇒ 解析器真能产 `MdFold`" |
> | 净增行 | ≈ +1200 | **≈ +2100（含 ≈700 行是搬移，逻辑未变）** | 拆表把 8 分支 switch 拆成 6 个 renderer 文件，每个都带"为什么这么画 + 画不出来时什么样"的注释；本仓注释密度就是这样 |
> | `lazy.dart` | —— | **≈ 400 行** | 估算里只写了"`ColumnLayout` + `WindowedLayout`"；实际把**窗口计算做成纯函数**（`MdBlockWindow.compute`，可脱离 widget 单测）+ 三条自动门槛 + 视口就绪的补帧 |
> | `block_fold.dart` | 折叠渲染 ≈ +140 | **≈ 290 行** | 多了"键不带正文"的设计说明、默认收起、嵌套缩进、`MdFoldNote` 提示渲染器 |
>
> **一条口径翻案（用户 2026-12-14 拍板）**：折叠块**默认收起**，推翻分册 E 的 D12
> 「默认展开；>20 块默认收起」。理由（用户原话大意）：折叠的意义就是"先别摊开"，
> 一屏就摊开等于没折叠。实现上 `foldDefaultExpanded(blockCount) => false`，
> 参数保留不参与判断 —— 将来若要恢复按块数分档，只改这一行，所有调用点
> （renderer / 标尺 / 高度缓存键）都不用动。
>
> **落地时发现并写进代码注释的五个坑**（P7 起直接照抄结论）：
> ① **围栏分派的优先级必须高于按类型查表**：`MdCodeBlockRenderer` 一旦登记进注册表，
>    先查表就会让 ```` ```mermaid ```` 永远被当普通代码块画出来（`markdown_registry_test`
>    立刻红）。围栏是"同一 AST 类型、按 info 换画法"，必须在查表之前。
> ② **`RowExpandStore` 必须提成叶子文件**：折叠块的标尺（`markdown/metrics.dart`）
>    要读展开态，而它原住在 `row_metrics.dart` 里、那个文件又 import 了
>    `markdown/metrics.dart` ⇒ 直接环。提到 `ui/metrics/expand_store.dart` 后
>    `row_metrics.dart` 用 `export` 兜住，**既有调用点一行未改**。
> ③ **`Text` 的实际高度不许"推算"**：头行按"字号 × 行距"算得 16.9，`Text` 实占 19.5；
>    两个折叠块叠加就把"标尺 vs 实测"顶到 2.3px（测试直接抓到）。改成让 `MdStyles`
>    派生一个**定值**、渲染用 `SizedBox` 服从它 —— **渲染服从标尺**，两边永远相等。
>    同理，展开区的 `top` 间距与左侧缩进也必须一起进算式与可用宽度（少一个就漂）。
> ④ **视口尺寸是布局产物，首帧拿不到**：`position.hasViewportDimension` 首帧为 false
>    （而且直接读 `viewportDimension` 会抛 `_TypeError`），那一刻只能铺全部；
>    布局完成后**没有任何东西会触发重建** ⇒ 必须自己排一次 post-frame 回调补判。
>    漏了这一脚表现为"窗口化看似生效、其实永远停在铺全部"（实测 built=200/200）。
> ⑤ **嵌套折叠必须数层数配对**：第一版"遇到第一个 End 就收"，外层把内层的 End 当成
>    自己的结束，整个嵌套塌成一层。内层漏写 End 时会被这个计数吃掉本层的 End，
>    于是本层也判未配对、整段退回原文 —— 这是**刻意的**：宁可显示原文、给一行灰字，
>    也不靠猜去补一个结束位置（那会静默重排用户内容）。


---

### P7｜渲染态编辑 + 交互按钮

**实测现状**：

| 文件 | 现有行数 | 关键点 |
| --- | --- | --- |
| `lib/ui/text/markdown/ast.dart` | **198** | 无 `sourceSpan`（**这是硬前置**） |
| `lib/ui/text/markdown/render.dart` | 见 P6 | 块渲染 |
| `lib/ui/widgets/file_viewer.dart` | **1810** | `saveFileContent(if_size)` 已有 |

**改动清单**：

| 动作 | 文件 | 规模 |
| --- | --- | --- |
| **改写** AST：每块加 `MdSourceSpan(offset, length, lineStart, lineEnd)` | `ast.dart` | ≈ +70 行 |
| **改写** 解析：块扫描时记录区间（含 fold 嵌套区间） | `block_parser.dart` | ≈ +120 行 |
| **改写** 渲染：块包裹"可双击进入编辑"（段落/标题/列表项/代码块） | `render.dart` | ≈ +200 行 |
| **改写** 查看器：块区间替换 → `saveFileContent(if_size)` | `file_viewer.dart` | ≈ +130 行 |
| **改写** 行内解析：`{{button:…}}` + 动作白名单 | `inline_parser.dart` | ≈ +90 行 |
| **改写** 渲染：按钮渲染 + 三个动作 | `render.dart` | ≈ +80 行 |
| **新增** 测试 `test/markdown_edit_test.dart` / `test/markdown_button_test.dart` | 2 新文件 | ≈ 340 行 |
| **改** `markdown_parse_test`（区间断言） | 既有 | ≈ +40 行 |

**P7 总量**：实现 **5 个文件**（5 改）/ 测试 **3 个**
≈ **新增 1030 行 / 删除 40 行 / 净 +990 行**。
风险：**高**——直接碰**保存语义**（写错会损坏用户文件），必须靠 `if_size` + 块区间双重校验。

---

## 3. 七期汇总（实测基线）

| 期 | 实现文件（新+改） | 测试文件 | 新增 | 删除 | 净 | 跨仓 | 风险 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **P1** | 16（3+13） | 4（3+1） | 810 | 340 | **+470** | — | 低 |
| **P2** | 5（2+3） | 4（2+2） | 480 | 100 | **+380** | — | 中 |
| **P3** | 4（2+2） | 3（2+1） | 875 | 20 | **+855** | — | 中 |
| **P4** | 5（1+4） | 2 | 1130 | 30 | **+1100** | **files** | 中高 |
| **P5** | 8（1+7） | 5 | 1130 | 80 | **+1050** | **files? 否 / tree.agent 是** | 中高 |
| **P6** | 14（10+4） | 6 | 2230 | 120 | **+2110** | — | 高 |
| **P7** | 5（0+5） | 3 | 1030 | 40 | **+990** | — | 高 |
| **合计** | **57**（含搬移拆分的 6 个） | **27** | **7685** | **730** | **+6955** | 2 个仓 | — |

> 合计 ≈ **7.7k 新增行 / 0.7k 删除行**，参照物：本仓一次大型 UI 改造（`3c1147f`）是 **+1129/−676**。
> 所以这整批相当于**约 7 次大型改造**的体量——这也是必须分期的原因，不能一次做完。

**若 P6 再拆两刀**：P6a ≈ +1200（14→9 文件）、P6b ≈ +900（14→7 文件），
七期变八期，单期最大体量从 2110 降到 1200 附近（与 P4/P5 持平）。

---

## 4. 期与期的依赖（不能乱序）

```
P1（菜单插座 W-4/5/6 + 三条）
 └─ P2 依赖 W-4？否。P2 只依赖"没有"，可并行。
 └─ P3 依赖 P1？（独立）查找条不需要菜单插座 ⇒ 可并行。
 └─ P4 独立（files 插件 + TextSource），与 UI 各期不冲突。
 └─ P5 依赖 P2 的 FileKind（内嵌卡要 kinds）+ P4？否（P5 不读分块）。
 └─ P6 独立（markdown 内部），但 W-9 注册表建议在 P5 之前做？
        ✗ 反过来：P5 加 MdEmbed 是在现有 switch 里加一个分支（1 处），
          P6 再把 switch 拆注册表。若先 P6 后 P5，P5 只需"注册一行"。
          权衡：先 P5 省事（+1 分支），后 P6 整体搬家一次到位。**推荐 P5 → P6**。
 └─ P7 硬依赖 P6 的注册表与 AST 区间能力（sourceSpan 在 P7 内做，但块渲染要已拆表）。
```

**推荐顺序**：P1 → P2 → P3 → P4 → P5 → P6(a/b) → P7。
**可并行**：P4 与 UI 各期完全独立（不同仓、不同文件），可由另一个人/另一个时间片并行推进。

---

## 5. 每期的"出包验收点"（真机，5 分钟能看完）

| 期 | 最小验收动作 | 通过判据 |
| --- | --- | --- |
| P1 | 文件树右键一次、tab 右键一次、消息面板空白处右键一次 | 菜单**立刻**出现（≤120ms）、行高明显变矮、13 处观感一致、tab 有 10 条且分组 |
| P2 | 树里点开 `a/b/c.txt` | 左边树自动展开到该文件并选中、滚到可见区；三套图标行为无变化 |
| P3 | 点开一个 `.exe`；在 md 里按 Ctrl+F 搜一段 | 显示「二进制文件不支持查看」+ 三颗键；查找条命中计数正确、Esc 关闭 |
| P4 | 打开一个 3 MB 的 `.log` / `.json` | 首帧 ≤300ms、滚动到底能看全篇、点编辑才拉全文 |
| P5 | 发一条带 2 个附件的消息 → 切会话 → 切回；打开一个含 `[](docs/a.md)` 的 md | 附件卡仍在、点开能右栏打开；md 里出文件卡（图标/文件名/大小） |
| P6 | 打开含 `<\|TreeFoldStart\|> 标题` 与 ```` ```mermaid ```` 的 md | 折叠块可展开收起；流程图画出方框箭头；HTML 标签渲染、`<script>` 不执行 |
| P7 | 双击 md 预览里的一段文字改几个字 → 点别处 | 文件已保存（`if_size` 一致）、源码里只变那一处、不可编辑块给原因 |
