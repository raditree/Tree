# 分册 A：需求 → 现状对照

> 分册：主索引见 [tmarkdown-and-file-explorer-recon.md](../tmarkdown-and-file-explorer-recon.md)
> （需求总览 / 接线总图 / 拍板记录 / 任务拆分 / 门禁与范围都在主索引）。
> 日期：2026-12-07。本册只讲一件事；跨册引用写「主索引 §x」。

> 对应主索引 §0 的结论与 §3 的任务来源。用户原话逐条对照现状与证据（file:line）。

---

## 需求 → 现状对照

### 1. 右侧文件浏览器

| # | 需求（用户原话） | 现状 | 证据 | 差距 |
| --- | --- | --- | --- | --- |
| A1 | 「打开某个文件的时候 右键那个文件的 tab，弹出的工具应该还包括从文件资源管理器打开、复制路径、复制相对路径」 | tab 右键菜单 6 条，**无**这三条 | `_showTabMenu` [file_panel.dart:888](../../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L888)；树菜单里已有 `reveal` / `copy_path`（[file_tree.dart:1127](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1127)） | 抽服务 + 加 3 条菜单项 |
| A2 | 「打开某个文件的时候 左侧的文件树应该自动展开到对应文件」 | 树**没有**任何"展开到某路径"的入口；打开文件只走 `_openFile`→查看器 | `FileTree` 私有态 [file_tree.dart:141-186](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L141)；`_openFile` [file_panel.dart:347](../../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L347) | 新增 reveal 通道（分册 C §3.2） |
| A3 | 「大文件懒加载，懒渲染（确保加载大文件的时候主页不卡）」 | 一次读整份（上限 8 MB）+ 一次性 `TextField` 全文；行号槽**已**增量测量 | 上限 [local_files.dart:21](../../../plugins/files/lib/src/local_files.dart#L21)；行号懒量见 [lib/README.md 不变量 12](../../../plugins/tree.ui.default/lib/README.md)；着色上限 128 KB（[code_highlight.dart:15](../../../plugins/tree.ui.default/lib/ui/services/code_highlight.dart#L15)） | 协议层加按块读（分册 C §3.3） |
| A4 | 「剔除二进制文件」 | 列举不区分二进制；读内容不拒绝二进制（图像除外走 base64） | [local_files.dart:104](../../../plugins/files/lib/src/local_files.dart#L104)、[:543](../../../plugins/files/lib/src/local_files.dart#L543)；`writeContent` 反而拒非文本扩展名（[:170](../../../plugins/files/lib/src/local_files.dart#L170)） | 口径待拍板（D1） |
| A5 | 「Ctrl + F 查找文本、查找并替换文本、Ctrl P 打印、Ctrl O 从系统默认资源管理器打开、Ctrl S 保存」 | 只有 Ctrl+S（查看器局部）与 Ctrl+J（全局） | `_handleEditorKey` [file_viewer.dart:804](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L804)；`CallbackShortcuts` [main_page.dart:777](../../../plugins/tree.ui.default/lib/ui/pages/main_page.dart#L777) | 新增 4 组键位 + 查找条 UI |
| A6 | 「接入自研的 Markdown 渲染」 | 文件预览**仍**走 `MarkdownView`（flutter_markdown_plus） | [file_viewer.dart:1424](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L1424)；`MarkdownView` 顶部注释明确写着"M1 仍走旧实现" | RENDER 计划留的 M4 尾巴（[message-render-plan.md](../message-render-plan.md) §11 曾以为已删，实际预留在文件预览） |

### 2. Markdown 渲染（TMarkDown）

| # | 需求 | 现状 | 证据 |
| --- | --- | --- | --- |
| B1 | `[]()` 渲染成矩形卡：左类型标识 / 右文件名 / 下文件大小；点击右栏打开；音频给时长、图片给缩略图、视频给封面；行高 2~5 倍 | `[](href)` 是可点文本（工作区路径 → 右栏）；**没有**卡片形态 | `MdLink` 分支 [render.dart:446-470](../../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L446)，点击落点 `_linkPath` + `FileOpenRequest` |
| B2 | `![]()` 渲染（图片、媒体） | 只显示 alt 文本，**不加载图片** | [render.dart:448-453](../../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L448)；解析侧已产出 `image: true`（[inline_parser.dart:116](../../../plugins/tree.ui.default/lib/ui/text/markdown/inline_parser.dart#L116)） |
| B3 | 自研懒渲染 | 全文一次解析（记忆化 48 条）+ 一次铺全部块 | `parseMarkdownMemo` [block_parser.dart:74](../../../plugins/tree.ui.default/lib/ui/text/markdown/block_parser.dart#L74)；`buildMdBlocks` 一次返回全部 widget（[render.dart:246](../../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L246)） |
| B4 | 流程图渲染 | 无 | — |
| B5 | 内嵌媒体文件渲染 | 无（连图片都没有） | — |
| B6 | HTML 代码渲染 | 无 | — |
| B7 | 更新定位：TMarkDown 做成轮子，UI 所有文本渲染都改成 TMarkdown（**待评估**） | 见主索引 §0 第 9 条 | — |
| B8 | 渲染状态下编辑（无需切源码模式） | 只能预览↔源码两态 | `_showPreview` + `togglePreview`（[file_viewer.dart:677](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L677)）；AST 无源码区间 |
| B9 | 交互按钮支持（如输入框） | 无 | — |
| B10 | 可折叠内容 `行首<\|TreeFoldStart\|>` / `行首<\|/TreeFoldEnd\|>`，多级 | 无（`<\|…\|>` 这类标记现在会被当普通文本） | — |

### 3. 对话页

| # | 需求 | 现状 | 证据 |
| --- | --- | --- | --- |
| C1 | 用户消息中带的文件持久化显示（用自研内嵌文件） | 临时卡片；刷新/切会话即消失 | 卡片 [message_cards.dart:430-470](../../../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L430)；显示行 `'attachments': null`（[conversation_db.dart:543](../../../plugins/tree.agent/lib/src/store/conversation_db.dart#L543)） |
| C2 | 进一步用自研 TMarkdown 渲染替代 | 消息正文**已经**是 `MarkdownText` | [message_cards.dart:401](../../../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L401) |

> C2 的实际含义要澄清：对话页正文**已换**，剩下的是「附件卡」与「提问题面」两处还没进引擎（D4）。

### 4. 右键工具栏

| # | 需求 | 现状（量化） | 证据 |
| --- | --- | --- | --- |
| D-UI | 「现在又大又丑，出来的时候还很怪（平滑出现，太慢了）」 | 行高 48px；进场 300ms + 逐项错峰淡入；左右各 16 内边距；菜单竖向 padding 8 | SDK `<flutter>/packages/flutter/lib/src/material/popup_menu.dart`：`:279`（`height = kMinInteractiveDimension`=48）、`:42`（`_kMenuDuration`=300ms）、`:755-757`（逐项 `Interval` 错峰）、`_PopupMenuDefaultsM2.menuItemPadding`（左右 16）；主题只配了 shape（[app_theme.dart:150](../../../plugins/tree.ui.default/lib/ui/app_theme.dart#L150)） |
| 附 | 文本选区右键（`SelectionArea`）是**另一套** | 150ms 淡入 + Material 桌面按钮（左右各 20 内边距、最小 48×48） | SDK `material/text_selection.dart:1588`（`fadeDuration`=150ms）、`desktop_text_selection_toolbar_button.dart`（`_kToolbarButtonPadding` 左右 20） |

现有点位**13 处**（右键菜单 5 + `PopupMenuButton` 8）：
`showMenu`：`agent_list.dart:92` / `file_panel.dart:891` / `file_tree.dart:1131` / `session_list_panel.dart:123` / `terminal_panel.dart:375`；
`PopupMenuButton`：`file_sync_button.dart:273` / `message_input.dart:852` / `mode_switch.dart:48` /
`production_line_panel.dart:265` / `production_line_workbench.dart:1279,2136` / `subagent_view_switcher.dart:70` / `window_chrome.dart:382`。

---

