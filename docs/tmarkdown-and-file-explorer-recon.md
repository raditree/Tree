# 侦查与计划：TMarkDown 自研渲染轮子 + 右侧文件浏览器 + 右键工具栏

> 状态：**侦查 + 计划已定稿；D1~D12 已拍板（2026-12-07）**。
> **落地进度（2026-12-14）**：P1 / P2 / P3 / P4 / **P5** / P6b（HTML + 流程图 + 块渲染注册表）
> / **P6a（拆表收尾 + 懒渲染 + 折叠，2026-12-14）** 均已落地；每期的实测偏差与踩到的坑
> 记在 [分册 F](tmarkdown/F-phasing.md) 各期末尾的「落地记录」。
> 日期：2026-12-07。适用版本：UI 插件 `plugins/tree.ui.default`（1.0.38+1）、files 插件 `plugins/files`、
> tree.agent 插件 `plugins/tree.agent`（只有附件持久化一处需要它配合，已拍板允许改）。
> 执行要求（用户原话）：「**少打补丁，任务拆分细化，多做完整的可拓展的接线**」——落地方式见 §1 与 §3。

---

## 分册索引（本册只放"全貌与决定"，细节按主题分册）

| 分册 | 讲什么 | 什么时候读它 |
| --- | --- | --- |
| [A 需求 → 现状对照](tmarkdown/A-requirements-vs-status.md) | 用户原话逐条 → 今天是什么样 → 差在哪（每条带 file:line 证据） | 想知道"这条要求现在到底缺什么" |
| [B 侦查详情](tmarkdown/B-recon-details.md) | 五个关键机制与坑：搬运式布局 / 二进制三套口径 / 大文件规模 / 引擎缺口 / 附件证据链 | 动手前想弄清"为什么要这么设计" |
| [C 右侧文件浏览器方案](tmarkdown/C-file-explorer.md) | tab 右键三条、树 reveal、大文件分块、二进制卡、快捷键（挂插座的具体做法） | 做文件面板相关任务 |
| [D 右键工具栏方案](tmarkdown/D-context-menu.md) | 全站菜单统一入口、行高/动画/内边距定值、13 处改造点位、文本选区工具栏 | 做菜单相关任务 |
| [E TMarkDown 能力方案](tmarkdown/E-tmarkdown-capabilities.md) | 内嵌文件卡与媒体、懒渲染、折叠标记、HTML/流程图、渲染态编辑、交互按钮、附件持久化 | 做 Markdown / 对话页相关任务 |
| [F 分期与每期规模](tmarkdown/F-phasing.md) | **7 期划分**、每期改动文件清单与行数（实测基线 + 估算口径）、期与期的依赖、每期 5 分钟真机验收点 | 排期 / 评估某一期能不能单独出包 |

---

## 0. 结论速览（每条给判据；细节指到分册）

| # | 结论 | 判据 / 证据 | 细节 |
| --- | --- | --- | --- |
| 1 | tab 右键只差三条，且**能力已在代码里**（锁在 `FileTree._reveal` / `_copyPath` 两个私有方法） | [file_panel.dart:888](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L888)、[file_tree.dart:1518](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1518) / [:1548](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1548) | [C §1](tmarkdown/C-file-explorer.md) |
| 2 | 树自动展开**今天做不到**：树状态全私有，且树与查看器靠 `GlobalKey` 搬运、不能重建 | [file_tree.dart:141](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L141)、[file_panel.dart:147](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L147) | [C §2](tmarkdown/C-file-explorer.md) |
| 3 | 大文件的阻断**在协议层不在渲染层**：`content` 只认 `path`，一次最多 8 MB | [service.dart:143](../../plugins/files/lib/src/service.dart#L143)、[local_files.dart:21](../../plugins/files/lib/src/local_files.dart#L21) | [C §3](tmarkdown/C-file-explorer.md) |
| 4 | 二进制**连判据都没有**：列目录无 binary 字段，`content()` 对非图像一律 `_decodeText`（UTF-8 失败退 latin1）⇒ 点开 `.exe` 出乱码且不报错 | [local_files.dart:104](../../plugins/files/lib/src/local_files.dart#L104) / [:543](../../plugins/files/lib/src/local_files.dart#L543) | [B §2](tmarkdown/B-recon-details.md) |
| 5 | 菜单"又大又丑又慢" = 三个 M2 默认值：行高 **48px**、进场 **300ms 且逐项错峰**、左右内边距 **16**；`PopupMenuThemeData` **无动画字段** ⇒ 必须每次传 `popUpAnimationStyle` | SDK `popup_menu.dart:279` / `:42` / `:755-757` / `:1182`；[app_theme.dart:150](../../plugins/tree.ui.default/lib/ui/app_theme.dart#L150) | [D](tmarkdown/D-context-menu.md) |
| 6 | 自研引擎已有 5 文件（ast/block/inline/render/styles+metrics），覆盖 9 类块；**缺**图片、HTML、流程图、折叠、渲染态编辑、块级懒渲染 | `lib/ui/text/markdown/` | [E](tmarkdown/E-tmarkdown-capabilities.md) |
| 7 | **AST 没有源码区间** ⇒ "渲染态编辑"与"块级懒渲染"都缺前置；这是 T7 的硬依赖 | [ast.dart](../../plugins/tree.ui.default/lib/ui/text/markdown/ast.dart) 全为结构字段 | [E §6](tmarkdown/E-tmarkdown-capabilities.md) |
| 8 | 用户消息附件不持久**是真 bug**，根因在 tree.agent：显示行把 `attachments` 硬写成 `null` | [conversation_db.dart:543](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L543)、[:594](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L594) | [E §1](tmarkdown/E-tmarkdown-capabilities.md) |
| 9 | "所有文本都换 TMarkDown"**按字面不可行**：全 UI `Text(` 1137 处、`SelectableText` 42 处，绝大多数是按钮标签 | 全仓统计（2026-12-07） | [E §6](tmarkdown/E-tmarkdown-capabilities.md) |
| 10 | 媒体按拍板拆两半：**不做内嵌播放**，但**封面缩略图要做**（同目录同名图 → 容器内嵌封面），且**零新依赖**（纯 Dart 读头部） | mp4 `covr` / mkv attachment / 同名 `a.jpg` | [E §2](tmarkdown/E-tmarkdown-capabilities.md) |
| 11 | **三套扩展名表已经漂了**（查看器 / 树图标 / files 插件各一份）⇒ 本轮先建 `FileKind` 收口，否则每加一个能力就多一份判断 | 见 §1 插座①的三处现状 | [A](tmarkdown/A-requirements-vs-status.md) |

---

## 1. 接线总图（**先定插座，再填功能**）

用户 2026-12-07 的执行要求：**「少打补丁，任务拆分细化，多做完整的可拓展的接线」**。
落到设计上就是：**每个能力只有一个家，新需求接进那个家，而不是在调用点各写一份判断。**

本批要建/收口的六个插座（后面所有切片都只"接"它们，不再另起炉灶）：

| 插座 | 今天散在哪（补丁现状） | 收口后 | 谁接进来 |
| --- | --- | --- | --- |
| **① `FileKind`（文件种类唯一判定）** | 三套扩展名表各说各话：查看器 `_FileType` + 5 张 `const List`（[file_viewer.dart:28-88](../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L28)）、树图标 3 个 `Set`（[file_tree_icon.dart](../../plugins/tree.ui.default/lib/ui/widgets/file_tree_icon.dart) 的 `_imageExtensions` / `_archiveExtensions` / `_textExtensions`）、files 插件 `nonTextExtensions` / `imageExtensions`（[local_files.dart:29-66](../../plugins/files/lib/src/local_files.dart#L29)） | `lib/ui/services/file_kind.dart`：`FileKind` 枚举 + `fileKindOf()` 纯函数 + 能力谓词（`canPreview` / `canEdit` / `hasThumbnail` / `isBinaryKind`）；插件侧保留自己的表，但用**契约测试**钉住两边同口径 | 查看器分支、树图标、tab 图标、内嵌卡、Markdown 预览、上传/附件卡、打印可用性 |
| **② `WorkspacePathService`（相对↔绝对 + 系统动作）** | 只有 `FileTree._reveal` 私有实现（[file_tree.dart:1518](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1518)）；`_copyPath` 只给相对（[:1548](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1548)）；`FileReveal` 只管"调 explorer" | `lib/ui/services/workspace_reveal.dart`：`absolutePath()` / `revealInExplorer()` / `copyPath()` / `copyRelativePath()` / `openWithSystem()`，全部返回 `String?`（null=成功，否则可读原因） | tab 右键三条、树右键两条、`Ctrl+O`、下载面板定位、内嵌卡"打开所在文件夹" |
| **③ `ContextMenuHost`（全站菜单唯一入口）** | 13 处各调 `showMenu` / `PopupMenuButton`，主题层只给 shape（[app_theme.dart:150](../../plugins/tree.ui.default/lib/ui/app_theme.dart#L150)），动画/行高全靠 M2 默认 | `lib/ui/widgets/context_menu.dart`：`showContextMenu()` + `TreeMenuItem`（行高 28 / 字号 13 / 图标 14 / 左右 10）+ `popUpAnimationStyle: 90ms`；`PopupMenuButton` 用同款常量 | 文件树、文件 tab、会话、Agent、终端、输入框「+」、窗口菜单、**文本选区右键** |
| **④ `MediaProbe`（媒体元信息端口）** | 没有；PDF 有半套（`pdfInfo`） | `lib/ui/services/media_probe.dart`：`Future<MediaInfo?> probe({workspaceId, teamId, path, kind})`，`MediaInfo{durationMs, coverBytes?}`；实现按 kind 分派（音频容器头 / 视频封面三级来源，见分册 E §2） | 内嵌卡（时长 + 封面）、未来播放器/图库，**调用点不因实现替换而改** |
| **⑤ `MdBlockRenderer`（块渲染注册表）** | `render.dart` 的 `_buildBlock` 是一个 8 分支 `switch`；加一种块就要改 `render.dart` + `metrics.dart` 两个大文件 | `lib/ui/text/markdown/registry.dart`：`Map<Type, MdBlockRenderer>` + 注册；`_buildBlock` 退化成"查表 + 兜底"；`metrics` 同步查表。新增 embed / fold / html / graph **只加文件 + 注册一行** | `[]()` 内嵌卡、`![]()`、折叠块、HTML、流程图、交互按钮 |
| **⑥ `FileTreeReveal`（树定位通道）** | 无（树状态全私有） | `lib/ui/services/file_tree_reveal.dart`：`request()` / `claim()`（同 `FileOpenRequest` 口径） | 打开文件后自动展开、tab 菜单「在树中定位」、中栏点路径进树 |

**反补丁纪律（写进评审口径）**：任何新能力必须回答两个问题——
(a) 它的**第二处调用方**是谁（只有一处的判定不许抽层，两处以上必须进插座）；
(b) 它出错时**降级成什么**（拿不到信息就退化成今天已有的形态，绝不画"看着能点却没反应"的东西）。
`FileKind` / `MediaProbe` / `MdBlockRenderer` 三个插座都带**降级契约**：解析不出 = 返回 null = 调用方走既有分支。

> 为什么先做插座：本轮要加的东西（二进制判定、时长/封面、内嵌卡、折叠、HTML、流程图）
> **每一种都要被至少两处消费**（查看器 + 内嵌卡 + 图标；树 + tab + 菜单）。
> 先补一个调用点，等第二个调用点出现时必然出现"第二份判断"——那就是下一次漂移的种子。


---

## 2. 拍板记录（用户 2026-12-07 定稿）

| # | 结论（**已拍板，按此实施**） | 落地切片 |
| --- | --- | --- |
| **D1** | **树里不隐藏**二进制文件；点开后文件页显示「**二进制文件不支持查看**」 | T2-1（判据来自 T2-2 的 `binary` 字段） |
| **D2** | 「从文件资源管理器打开」= **打开所在文件夹并选中该文件**（reveal）；复制口径按 VS Code：**Copy Path = 绝对路径 / Copy Relative Path = 相对路径** | T1-3（tab 三条）+ T1-4（树两条） |
| **D3** | **允许**改 `tree.agent` 的显示行 JSON（`attachments` 摘要），老库回填 | T5-1 |
| **D8** | **不做内嵌播放**；**封面缩略图要做**（同目录同名图 → 容器内嵌封面 → v2 才考虑抽帧） | T3-3 |
| **D9** | **改 files 插件**：`content` 端点加 `start_line` / `line_count` / `max_bytes`（全部可选） | T2-2 |
| **B10** | `<\|TreeFoldStart\|>` **后面同行带标题** | T4-1（解析）+ T4-2（渲染） |

其余按本文档推荐默认执行（已在上文各节写死具体口径，不再单列）：

| # | 默认口径 |
| --- | --- |
| D4 | 附件卡进引擎（T3-4 同批）；提问题面下一批 |
| D5 | 打开文件时**不**自动把树叫回来；tab 菜单加「在树中定位」 |
| D6 | 只替换内容面 6 处，UI 标签不进引擎 |
| D7 | ~~HTML 白名单子集 + 流程图 `graph TD/LR` 子集，非白名单/超限一律退化成代码块，都不引三方~~ **已被 2026-12-13 拍板推翻，见 D7′** |
| **D7′** | **HTML 改走 webview**（`webview_flutter_windows` 1.3.2，Edge WebView2 合成到 Flutter `Texture`，是 `webview_windows` 的维护分支），**正文裸 HTML 与 ```` ```html ```` 围栏两者都要**；白名单外的标签 / 危险标签 / 初始化失败一律退化成代码块（原文可见）。流程图**仍不引三方**（纯 Dart 自绘），语法收窄为 ```` ```mermaid ```` 围栏里的 `graph`/`flowchart` TD/TB/LR/RL 子集，其余 mermaid 语法整块退化。**理由**：用户要看的是"整份小页面的样子"（内联布局 / 表格宽度 / 富文本嵌套），自绘白名单保不住这些；WebView2 是系统自带运行时，不额外分发引擎。**代价与约束**：该包 **没有** JavaScript 开关、**没有**导航拦截 API，所以"关 JS"只能靠四层——白名单净化 + CSP 注入 + 权限全 deny + 弹窗全 deny（见 `html_block_view.dart` 文件头）；构建需 **VS2022（C++23）**——VS2019 的 MSVC 19.29 过不了 `target_compile_features(cxx_std_23)` |
| D10 | `Ctrl+P` 打印 v1 不做（不占键位） |
| D11 | 文本选区右键统一成 TREE 风格（共享 `TreeSelectionToolbar`） |
| D12 | 折叠块默认展开；块数 > 20 默认收起 |

---

## 3. 分期（先看这个排期，再进 §4 的任务明细）

用户 2026-12-12 要求「**先分期，然后量好每期的改动文件规模**」。完整的每期文件清单、
实测基线（现有行数 / 块体积）、估算口径与风险评级在
[分册 F](tmarkdown/F-phasing.md)；这里只放总表。

| 期 | 名字 | 出包能看到什么 | 实现文件 | 测试文件 | 净增行 | 跨仓 | 风险 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **P1** | 菜单换代 + tab 三条 | 右键菜单变矮变快（48→28px、300ms→90ms）；tab 多三条 | 16（3新+13改） | 4 | **+470** | — | 低 |
| **P2** | 文件树跟随 + 分类收口 | 打开文件时树自动展开选中；三套扩展名表合一（行为不变） | 5（2新+3改） | 4 | **+380** | — | 中 |
| **P3** | 二进制 + 快捷键 | `.exe` 出「二进制文件不支持查看」；Ctrl+F/H/O/W 可用 | 4（2新+2改） | 3 | **+855** | — | 中 |
| **P4** | 大文件不卡 | 3 MB 文件秒开、可滚全篇、编辑才拉全文 | 5（1新+4改） | 2 | **+1100** | **files** | 中高 |
| **P5** | 内嵌文件卡 + 附件持久化 | 附件卡切会话/重启后仍在；`[](路径)` 出卡片、`![]()` 出图 | 8（1新+7改） | 5 | **+1050** | **tree.agent** | 中高 |
| **P6** | 文档能力（折叠/懒渲染/HTML/图） | 折叠块可展开；大 md 不卡；HTML 与流程图能画 | 14（10新+4改） | 6 | **+2110** | — | 高 |
| **P7** | 渲染态编辑 + 交互按钮 | 双击渲染块就地改；`{{button:…}}` 可点 | 5（5改） | 3 | **+990** | — | 高 |
| **合计** | | | **57** | **27** | **+6955** | 2 个仓 | — |

**校准参照**：本仓一次大型 UI 改造（插件仓 `3c1147f`：顶栏三栏菜单 + 左栏两级树 + 读数搬家）
是 14 文件 **+1129/−676**。整批 ≈ **7 次大型改造**的体量 —— 这就是必须分期的理由。

**为什么 P6 最重、建议再拆**：它要把 `render.dart` 的 8 分支 `switch` 拆成注册表
（**搬移 520 行**，动了会影响所有已有 markdown 渲染），同时加 HTML（420 行）与流程图（480 行）
两个自研渲染器。建议拆成 **P6a**（注册表 + 懒渲染 + 折叠，≈+1200）与
**P6b**（HTML + 流程图，≈+900），风险面完全不同。

**执行顺序**：P1 → P2 → P3 → P4 → P5 → P6(a/b) → P7。
**可并行**：P4 全部落在 `plugins/files` + 一个 UI 新文件，与其余各期**零文件重叠**，
可另开一个时间片/另一个人同时推进。

---

## 4. 任务明细（细到"一次提交一件事"）

组织原则：**先插座（W 组）后功能（T 组）**；每个 T 任务都写明它**接的是哪个插座**，
以及"不接插座会退化成什么补丁"（后者是评审时挡回补丁的判据）。
任务与期的映射见 [分册 F §1](tmarkdown/F-phasing.md)。

### 4.1 W 组：插座层（先做，做完之后功能只接线）

| 任务 | 内容 | 文件 | 验收 | 依赖 |
| --- | --- | --- | --- | --- |
| **W-1 `FileKind`** | 枚举 + `fileKindOf()` + 能力谓词（`canPreview/canEdit/hasThumbnail`）；**先只建新文件 + 单测，不改调用方** | `ui/services/file_kind.dart`(新) | `test/file_kind_test.dart`：每个 kind 至少 3 个扩展名样本 + 无扩展名/大写扩展名/`.` 开头文件；`canEdit` 与今天查看器的四类只读闸门逐条对齐 | — |
| **W-2 `FileKind` 收口** | 查看器 `_FileType` / 5 张 `const List`、树图标 3 个 `Set` 全改成读 W-1；行为必须**逐字节不变** | `file_viewer.dart`、`file_tree_icon.dart` | 既有 `file_editor_test` / `file_tree_icon_test` / `file_tree_explorer_test` 全绿且**不用改一行**；新增一条"两边 kind 一致"的对照用例 | W-1 |
| **W-3 `WorkspacePathService`** | 相对↔绝对、reveal、copyPath、copyRelativePath、openWithSystem；三段判定从 `FileTree` 搬入 | `ui/services/workspace_reveal.dart`(新)、`file_tree.dart`（删私有实现） | `test/workspace_reveal_test.dart`：移动端 / SSH / 未配工作目录 / 正常四分支各一；**`file_tree.dart` 里不再有 `Process.run`** | — |
| **W-4 `ContextMenuHost`** | `showContextMenu` + `TreeMenuEntry` + 常量（行高 28 / 字号 13 / 90ms / elevation 4 / menuPadding 4） | `ui/widgets/context_menu.dart`(新) | `test/context_menu_test.dart`：行高 28、转场 ≤120ms（泵 8 帧内可见）、快捷键提示位、disabled 项不响应 | — |
| **W-5 `ContextMenuHost` 接线** | **13 处**全部换成 W-4（含 `PopupMenuButton` 同款常量） | 分册 A §4 列的 12 个文件 | 既有涉及菜单的用例全绿；新增一条"全仓不再直接 `showMenu(` "的静态断言（`test/context_menu_usage_test.dart` 读源码扫） | W-4 |
| **W-6 `TreeSelectionToolbar`** | 文本选区右键共用一套（`SelectionArea.contextMenuBuilder`） | `ui/widgets/context_menu.dart` | `test/markdown_selection_test` 增：右键出 4 项（复制/全选/…）、样式与 W-4 一致 | W-4 |
| **W-7 `EditorCommands`** | 命令枚举 + 注册/派发/可用性；键位表集中一处 | `ui/services/editor_commands.dart`(新) | `test/editor_commands_test.dart`：注册/注销/可用性/无处理器时不报错；键位表与菜单项文案同源 | — |
| **W-8 `MediaProbe`** | 端口 + 音频时长 + 视频封面（三级来源） | `ui/services/media_probe.dart`(新) | `test/media_probe_test.dart`：mp3/wav/flac/m4a 各一 fixture 的时长（±100ms）；同目录同名图命中；全失败返回 null | — |
| **W-9 `MdBlockRenderer` 注册表** | `render.dart` 的 `_buildBlock` 改成查表 + 兜底；`metrics.dart` 同步 | `ui/text/markdown/registry.dart`(新)、`render.dart`、`metrics.dart` | 既有 `markdown_*` 全绿（**不改测试**）；新增"每种块类型都有注册项"的完备性用例 | — |
| **W-10 `MdLayout`** | `ColumnLayout`（今天行为）+ `WindowedLayout`（块级窗口） | `ui/text/markdown/lazy.dart`(新) | `test/markdown_lazy_test.dart`：200KB 文档首帧建 widget 数 ≤ N；滚到底内容完整；两种 layout 出来的纯文本一致 | W-9 |

### 4.2 T 组：功能（每片 = 一次提交 + 一个真机验收点）

| 任务 | 接哪个插座 | 内容 | 主要文件 | 验收（可执行） |
| --- | --- | --- | --- | --- |
| **T1-1** | ⑥ | `FileTreeReveal` 通道（request/claim）+ `FileTree` 消费（逐级展开/选中/滚入视口） | `ui/services/file_tree_reveal.dart`(新)、`file_tree.dart` | `test/file_tree_reveal_test.dart`：`a/b/c.txt` 后 `_expanded ⊇ {a,a/b}`、选中、行在视口内、`_loadDir` 不重复、workspaceId 不匹配忽略 |
| **T1-2** | ⑥ | `FilePanel._openFile` / `FileOpenRequest` 落地后发 reveal；tab 菜单加「在树中定位」 | `file_panel.dart` | 打开文件后树自动展开（面板足够宽时）；窄面板时不叫回树但菜单项仍在 |
| **T1-3** | ②③ | tab 右键菜单加 3 条并按**四组**重排（编辑 / 内容 / 磁盘 / 其它），条目条件与顺序见分册 C §1.1 的表 | `file_panel.dart` | `file_editor_test` 增：干净文件右键 = 10 条且按组顺序（**「保存」不出现**）；有改动时「保存」出现在第一组首位；三项新条目各自调 `WorkspacePathService`；SSH 模式下 reveal 置灰 + tooltip 说原因（不是整条消失） |
| **T1-4** | ②③ | 树右键菜单拆成 Copy Path / Copy Relative Path（**行为修正**），reveal 走插座；顺序与分组与 tab 同源（`TreeMenuEntry.group`） | `file_tree.dart` | `file_tree_explorer_test` 改断言（文案 + 剪贴板内容：一条绝对、一条相对）；新增一条"树与 tab 的条目顺序由同一份清单产生"的对照用例；CHANGELOG 记行为变更 |
| **T1-5** | ⑦ | 查找/替换条：`Ctrl+F` 开、`Ctrl+H` 替换模式、`Esc` 关；高亮全部命中 + 当前项；替换单个/全部 | 新增 `ui/widgets/find_bar.dart`、`file_viewer.dart` | `test/find_bar_test.dart`：命中计数、跳下一个循环、替换只改选区、只读文件里替换键置灰且给原因、分块浏览态下按钮置灰 |
| **T1-6** | ⑦ | `Ctrl+O` / `Ctrl+W` 接线；键位表与菜单文案同源 | `file_panel.dart`、`file_viewer.dart` | `test/editor_shortcuts_test.dart`：三键各自触发一次命令；无 tab 时 `Ctrl+W` 不报错 |
| **T2-1** | ① | `FileKind` 消费方接二进制判定：查看器加"二进制文件不支持查看"卡（含三颗动作） | `file_viewer.dart` | 打开 `.exe` fixture：显示该文案、三颗键可用、正文区不出现乱码；打开无扩展名文本仍可编辑 |
| **T2-2** | — | **files 插件**：`content` 加 `start_line`/`line_count`/`max_bytes` + 响应 `total_lines`/`binary`；本机转调 `readFile`，远端按行读 | `plugins/files/lib/src/{service,local_files,remote_files}.dart` | 插件用例：不带参数行为**逐字节不变**（老用例全绿）；带参数取中间 100 行正确；`total_lines` 正确；`binary` 对 `.exe` 为 true、对 `.txt` 为 false |
| **T2-3** | — | `TextSource` 抽象 + `ChunkedTextSource`；查看器浏览态接它（只读、按需拉块、行号偏移） | 新增 `ui/services/chunked_text_source.dart`、`file_viewer.dart` | `test/chunked_text_source_test.dart`：3 MB fixture 首屏只拉 1 块、滚到底拉后续、总行数一致；`test/file_editor_test` 增：大文件首帧进"只读浏览"态并给提示 |
| **T2-4** | — | 编辑闸门：大文件点编辑 → 先拉全文 → 校验未截断 → 再放开；截断文件保持只读 | `file_viewer.dart` | 3 MB 文件点编辑：先出"正在加载全文…"、成功后可变可存、`if_size` 正确；>8 MB 文件点编辑：给"文件太大，请下载后编辑"且不进编辑态 |
| **T3-1** | ⑤① | `MdEmbed` AST + 解析：`[](path)` 产 embed、`![]()` 产 embed(image: true)；路径解析失败退化成文本 | `ast.dart`、`inline_parser.dart`、`block_parser.dart` | `test/markdown_embed_test.dart` 解析侧：两类语法产对应节点、外部 URL 不产节点、相对路径按 `baseDir` 解析 |
| **T3-2** | ⑤①② | `MdEmbedCard` 渲染：三档高度（2/3/4~5 倍）、类型图标、文件名、大小；点击 → `FileOpenRequest` | `render.dart`、`styles.dart`、`metrics.dart` | 渲染侧用例：三档高度实测与 `MdMetrics` 预排 ≤2px；点击发请求；拿不到 size 时不显示假大小 |
| **T3-3** | ④ | 媒体：`![]()` 图片出缩略图；视频出封面 + 播放角标（点击交系统）；音频出时长 | `render.dart`、`media_probe.dart` | 图片 fixture 出 `Image.memory`；视频 fixture 用同目录同名图作封面；音频 fixture 显示 `mm:ss`；全部失败退化到文件卡 |
| **T3-4** | ⑤① | 对话页 `_buildAttachments` 换成同一个 `MdEmbedCard`（附件元数据 → embed） | `message_cards.dart` | `message_render_test` 增：附件卡三要素、点击发 `FileOpenRequest`；用户消息底色规则不变 |
| **T4-1** | ⑤ | `MdFold` AST + 解析（同行标题、嵌套、未配对退化、End 后残留内容保留） | `block_parser.dart`、`ast.dart` | `test/markdown_fold_test.dart`：标题取同行、空标题默认文案、3 层嵌套、未配对整段退化、End 行尾内容不丢 |
| **T4-2** | ⑤ | 折叠渲染：箭头 + 标题 + 块数；展开态进 `RowExpandStore`；默认展开 | `render.dart`、`row_metrics.dart` | 展开/收起零位移；>20 块默认收起；标尺与实测 ≤2px |
| **T5-1** | — | `tree.agent` 显示行带 `attachments` 摘要（name/size/type/path）+ 老库回填 | `plugins/tree.agent/lib/src/store/conversation_db.dart` | `conversation_db_test`：显示行 JSON 带 4 键、详细 payload 不变、老库回填后带上；全量该包绿 |
| **T5-2** | — | UI 侧确认：切会话 / 重启后附件卡仍在（消费显示行） | `message.dart`、`message_cards.dart` | `test/attachment_persist_test.dart`：只给显示行 JSON（attachments 有值）也能出卡；只给 null 时不出卡不报错 |
| **T6-1** | ⑤ | HTML 白名单渲染 | 新增 `ui/text/markdown/html_subset.dart` | `test/markdown_html_test.dart`：白名单标签、非白名单退化代码块、`<script>` 不执行且原样可见、远程 `img` 不加载 |
| **T6-2** | ⑤ | 流程图 `graph TD/LR` 子集 | 新增 `ui/text/markdown/graph_view.dart` | `test/markdown_graph_test.dart`：2 层/3 层节点数与边数、标签边、超 60 节点退化、未知语法退化 |
| **T7-1** | ⑤ + 源码区间 | 渲染态编辑（双击块 → 就地编辑 → 只替换该区间 → `saveFileContent(if_size)`） | `ast.dart`(span)、`render.dart`、`file_viewer.dart` | `test/markdown_edit_test.dart`：改一个段落 → 请求体里只有该区间变化；409 冲突走既有三段式；不可编辑块给原因 |
| **T7-2** | ⑤ | 交互按钮 `{{button:…}}` + 三个动作白名单 | `inline_parser.dart`、`render.dart` | 按钮渲染、`send` 填输入框、`open` 发 `FileOpenRequest`、`copy` 写剪贴板、未知动作置灰并给原因 |

### 4.3 执行序与并行边界

```
第 1 波（插座，可并行三路）：
  W-1 → W-2                     （FileKind，改查看器/图标）
  W-3                           （WorkspacePath）
  W-4 → W-5 → W-6               （ContextMenu，13 处）
  W-7 / W-8 / W-9 → W-10        （命令 / 媒体 / 渲染注册表）

第 2 波（功能，按插座就绪情况）：
  T1-1 → T1-2 （树 reveal）      T1-3 → T1-4 （tab/树菜单）
  T1-5 → T1-6 （快捷键）         T2-1 （二进制卡）
  T2-2（插件）→ T2-3 → T2-4（大文件）
  T3-1 → T3-2 → T3-3 → T3-4（内嵌卡 + 对话页）
  T4-1 → T4-2（折叠）
  T5-1 → T5-2（附件持久化，可与上面任意一路并行：只碰 tree.agent + 一处 UI）
  T6-1 / T6-2（HTML / 图）      T7-1 / T7-2（编辑 / 按钮）

出包节奏：第 1 波结尾出一次（菜单手感 + 分类收口，可单独验收），
第 2 波每 2~3 个 T 出一次（真机看）：T1 组 → T2 组 → T3+T5 组 → T4 → T6 → T7。
```

**为什么这个顺序**：W 组全部是"行为不变的重构"，风险最低且后面前置依赖最多；
T1/T2 是用户最直接感知到的（右键、树、大文件、二进制卡），先出；
T3/T5 一起出（内嵌卡与附件持久化是同一张卡）；T4/T6/T7 是纯增量能力，最后。

**并行边界（两个仓）**：`plugins/files` 与 `plugins/tree.agent` 是**独立 git 仓**，
T2-2 / T5-1 必须单独在这些仓提交，桌面仓只改 UI 与文档。同一时刻只允许一个 agent 改同一个包。

## 5. 测试与门禁

- UI 插件：`cd plugins/tree.ui.default && flutter test`；本批新增用例见 §4 每行的「验收」列；
- 文档门禁：`packages/tree_protocol/test/docs_contract_test.dart`（本文档必须进 [docs/README.md](README.md) 索引，已加）；
- files 插件（若 D9 走 B）：`plugins/files` 自己的用例 + 核心侧 `ui_contract_blackbox_test` 不能红；
- tree.agent（D3）：`plugins/tree.agent` 的 `conversation_db_test` + 全量（该包历史上 700+ 项）；
- 真机验收清单（每片出包必看）：
  1. 右键菜单出现的"手感"（不卡、不飘、行高不肥）；
  2. 打开 `a/b/c.txt` 后树是否已展开并选中该行；
  3. 打开 3 MB 代码文件 / 2 MB Markdown：首帧是否卡（录屏逐帧）；
  4. 带附件的用户消息切会话往返；
  5. `Ctrl+F` 查找条在只读文件里也能用、`Ctrl+S` 保存仍生效。

---

## 6. 风险与已知限制

| 风险 | 处置 |
| --- | --- |
| 渲染态编辑改坏文件 | 只替换块区间 + 必带 `if_size`（409 冲突走既有覆盖/刷新三段式）；块区间不合法就禁用编辑 |
| 图片/媒体内嵌把内存打爆 | 只在块**进入可见窗口**时才解码；单张上限（建议 8 MB，与 `maxContentBytes` 同口径）；超限退化成卡片 |
| 大文件分块读与"编辑"语义冲突 | 浏览只读分块 + 编辑前拉全文（D9）；绝不把分块内容写回 |
| 流程图布局自研出歪图 | 只支持 `graph TD/LR` 两层以上直线分层；超过 60 个节点自动退化成代码块（宁可不画，不画错） |
| 全站替换 TMarkDown 拖慢 UI | D6 限定内容面；标签类文本不进引擎 |
| 右键菜单统一后与既有用例冲突 | 现有断言多用 `key` 与文案（见 `file_tree_explorer_test` / `file_editor_test`），S1 先把 13 处换完再跑全量 |
| `tree.agent` 显示行加字段导致老库不一致 | 只加字段不改语义；`attachments` 缺失时按空处理（前端已容忍） |

---

## 7. 本轮不做（范围克制）

- 不做"任意 HTML"：HTML **渲染**走 webview（D7′），但页面能力被四层掐死——不执行脚本、
  不加载远程资源、权限与弹窗全 deny；白名单外的标签整块退化成代码块。
- 不做"完整 mermaid"（无 Dart 实现，引 JS 引擎等于引一个新运行时）：只自绘
  `graph`/`flowchart` 的 TD/TB/LR/RL 子集，其余语法整块退化成代码块。
- 不做内嵌视频播放器（需第三方依赖，D8）；
- 不做远程（http/https）资源加载与外部浏览器打开（本仓没有外部打开器，也不该悄悄联网）；
- 不改文件的保存 / 冲突 / 只读三套语义（S7 只做"块区间替换"，其余一字不动）；
- 不动中栏滚动模型（S3 的懒渲染只替换 Markdown 内部的铺块方式，不改 `MessageFeed` / 补页 / 锚点）。
