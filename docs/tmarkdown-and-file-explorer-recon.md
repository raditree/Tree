# 侦查与计划：TMarkDown 自研渲染轮子 + 右侧文件浏览器 + 右键工具栏

> 状态：**只落档（侦查 + 计划），未改任何实现代码**。用户 2026-12-07 要求「先给侦查与计划文档」。
> 日期：2026-12-07。适用版本：UI 插件 `plugins/tree.ui.default`（1.0.38+1）、files 插件
> `plugins/files`、tree.agent 插件 `plugins/tree.agent`（只有 D3 一处需要它配合）。
> 执行依据：本文档 §5 的切片 S1~S9；拍板项在 §4（D1~D12），**未拍板不实施**。

用户原话（需求锚点，逐字保留在 §1 的「需求」列）。

---

## 0. 结论速览

1. **tab 右键菜单只差三条**：现有 6 条（保存 / 切预览源码 / 复制内容 / 重新加载 / 下载 / 关闭，
   [file_panel.dart:888](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L888) 的 `_showTabMenu`），
   要加的「从资源管理器打开 / 复制路径 / 复制相对路径」三条能力**代码里都已存在**，但各自锁在两个私有位置：
   `FileTree._reveal`（[:1518](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1518)）与
   `FileTree._copyPath`（[:1548](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1548)）。
   落点是把「工作区相对路径 → 本机绝对路径」抽成服务（§3.1），tab 菜单与树菜单共用一份，不复制第二套判定。
2. **树自动展开到已打开文件目前做不到**：`FileTree` 的 `_expanded` / `_listings` / `_scrollIntoView` 全是私有状态，
   没有对外入口（[:141](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L141) 起）。而且树与查看器**同屏互换位置**
   时靠 `GlobalKey` 搬元素（`_fileTabsKey`，[file_panel.dart:147](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L147)），
   **不能重建**——所以入口必须是「外部写一个请求对象、树自己消费」，不是新传一个会变的 widget 参数。
3. **「大文件懒加载」的真正阻断不在渲染层，在协议层**：files 插件的 `GET /api/files/{workspaceId}/content`
   **只认 `path` 一个查询参数**（[service.dart:143-147](../../plugins/files/lib/src/service.dart#L143)），
   一次最多回 8 MB（`maxContentBytes`，[local_files.dart:21](../../plugins/files/lib/src/local_files.dart#L21)），
   超过就截断并只读。要按块/按行加载，**必须给 files 插件加参数**（向后兼容，见 §3.3 方案 B）。
   核心的工具面早就有这个能力（`readFile(startLine, lineCount, maxBytes)`，
   [local_workspace_io.dart:227](../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L227)），
   但那是 agent 工具的路，UI 用不上——两条路今天不通。
4. **「剔除二进制文件」目前连"谁是二进制"都没得判**：目录列举只回
   `{name, size, type, modified, path}`（[local_files.dart:104-110](../../plugins/files/lib/src/local_files.dart#L104)），
   没有 binary/kind 字段；而 `content()` 对**图像**走 base64、对其余一律 `_decodeText`
   （UTF-8 失败退 latin1，[:543-548](../../plugins/files/lib/src/local_files.dart#L543)）——**不拒绝二进制**。
   结果是：树里点开一个 `.exe` / `.dll` 会显示一屏乱码而**不报错**。三条可选口径见 §3.4 与 D1。
5. **右键菜单"又大又丑、出来很慢"是 Material 默认值的三个具体数字**（本仓 `useMaterial3: false`）：
   行高 `kMinInteractiveDimension` = **48px**（SDK `popup_menu.dart:279`）、
   进场时长 `_kMenuDuration` = **300ms** 且**逐项错峰淡入**（`popup_menu.dart:42` / `:755-757`）、
   菜单内边距竖向 8 + 每项左右各 16（`popup_menu.dart` 的 `_PopupMenuDefaultsM2`）。
   主题层只给了 `shape`（[app_theme.dart:150](../../plugins/tree.ui.default/lib/ui/app_theme.dart#L150) / [:256](../../plugins/tree.ui.default/lib/ui/app_theme.dart#L256)），
   而 `PopupMenuThemeData` **没有动画字段**（SDK `popup_menu_theme.dart` 的字段表），
   所以"快"只能靠**每次调用传 `popUpAnimationStyle`**（`showMenu(..., popUpAnimationStyle:)`，SDK `popup_menu.dart:1182`）——
   这正是要一个统一 helper 的原因（§3.6）。
6. **自研 Markdown 已有 5 个文件、约 7.3 万字符的引擎**（`lib/ui/text/markdown/`：ast / block_parser /
   inline_parser / render / styles + metrics），已覆盖段落 / 标题 / 代码块 / 引用 / 列表 / 分隔线 / 表格 /
   链接 / 行内与块级公式。**缺**：图片与媒体（`MdLink(image: true)` 只出 alt 文本，
   [render.dart:446-453](../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L446)）、
   HTML、流程图、折叠标记、渲染态编辑、块级懒渲染。
7. **做「渲染态编辑」与「真懒渲染」前必须先给 AST 加源码区间**：现在解析出来的
   `MdParagraph` / `MdHeading` / … **不带行号或偏移**（[ast.dart](../../plugins/tree.ui.default/lib/ui/text/markdown/ast.dart) 全是纯结构字段），
   于是「点这一段就改这一段」无从映射回原文，块级懒渲染也缺稳定 key。这是本轮**最靠前**的一刀（S2）。
8. **对话页"用户消息里带的文件不持久"是真 bug，且根因在 tree.agent**：显示行 JSON 里
   `'attachments': null` 是**硬写**的（[conversation_db.dart:543](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L543)），
   附件只存在详细 payload（[:594](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L594)）。
   于是"刚发出去那一下有卡片、切会话/重启就没了"。UI 侧那张卡本身也是临时拼的
   （[message_cards.dart:430](../../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L430)）。见 §3.7 与 D3。
9. **「所有文本渲染都改成 TMarkdown」按字面执行不可行**：全 UI `Text(` **1137 处**、
   `SelectableText` 42 处、`RichText(` 1 处；其中绝大多数是按钮/标签/数字，进 markdown 引擎只会更慢更脆。
   可行口径是把 TMarkDown 定位成**内容面富文本轮子**，替换"正文类"6 个调用点（消息正文 / 思考详情 /
   Markdown 文件预览 / 系统提示正文 / 用户消息附件卡 / 提问题面），见 §3.8 与 D6。
10. **风险最大的两条不是渲染，是媒体**：音频时长、视频封面、内嵌播放都要**新依赖或外部可执行文件**
    （本仓纪律：插件不 import 核心包、不轻易加第三方），而 Windows 上 Flutter 没有内置音视频播放器。
    建议 v1 只做「类型图标 + 文件名 + 大小 + 点击打开」，时长/封面/播放放到 v2 并单独拍板（D8）。

---

## 1. 需求 → 现状对照

### 1.1 右侧文件浏览器

| # | 需求（用户原话） | 现状 | 证据 | 差距 |
| --- | --- | --- | --- | --- |
| A1 | 「打开某个文件的时候 右键那个文件的 tab，弹出的工具应该还包括从文件资源管理器打开、复制路径、复制相对路径」 | tab 右键菜单 6 条，**无**这三条 | `_showTabMenu` [file_panel.dart:888](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L888)；树菜单里已有 `reveal` / `copy_path`（[file_tree.dart:1127](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1127)） | 抽服务 + 加 3 条菜单项 |
| A2 | 「打开某个文件的时候 左侧的文件树应该自动展开到对应文件」 | 树**没有**任何"展开到某路径"的入口；打开文件只走 `_openFile`→查看器 | `FileTree` 私有态 [file_tree.dart:141-186](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L141)；`_openFile` [file_panel.dart:347](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L347) | 新增 reveal 通道（§3.2） |
| A3 | 「大文件懒加载，懒渲染（确保加载大文件的时候主页不卡）」 | 一次读整份（上限 8 MB）+ 一次性 `TextField` 全文；行号槽**已**增量测量 | 上限 [local_files.dart:21](../../plugins/files/lib/src/local_files.dart#L21)；行号懒量见 [lib/README.md 不变量 12](../../plugins/tree.ui.default/lib/README.md)；着色上限 128 KB（[code_highlight.dart:15](../../plugins/tree.ui.default/lib/ui/services/code_highlight.dart#L15)） | 协议层加按块读（§3.3） |
| A4 | 「剔除二进制文件」 | 列举不区分二进制；读内容不拒绝二进制（图像除外走 base64） | [local_files.dart:104](../../plugins/files/lib/src/local_files.dart#L104)、[:543](../../plugins/files/lib/src/local_files.dart#L543)；`writeContent` 反而拒非文本扩展名（[:170](../../plugins/files/lib/src/local_files.dart#L170)） | 口径待拍板（D1） |
| A5 | 「Ctrl + F 查找文本、查找并替换文本、Ctrl P 打印、Ctrl O 从系统默认资源管理器打开、Ctrl S 保存」 | 只有 Ctrl+S（查看器局部）与 Ctrl+J（全局） | `_handleEditorKey` [file_viewer.dart:804](../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L804)；`CallbackShortcuts` [main_page.dart:777](../../plugins/tree.ui.default/lib/ui/pages/main_page.dart#L777) | 新增 4 组键位 + 查找条 UI |
| A6 | 「接入自研的 Markdown 渲染」 | 文件预览**仍**走 `MarkdownView`（flutter_markdown_plus） | [file_viewer.dart:1424](../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L1424)；`MarkdownView` 顶部注释明确写着"M1 仍走旧实现" | RENDER 计划留的 M4 尾巴（[message-render-plan.md](message-render-plan.md) §11 曾以为已删，实际预留在文件预览） |

### 1.2 Markdown 渲染（TMarkDown）

| # | 需求 | 现状 | 证据 |
| --- | --- | --- | --- |
| B1 | `[]()` 渲染成矩形卡：左类型标识 / 右文件名 / 下文件大小；点击右栏打开；音频给时长、图片给缩略图、视频给封面；行高 2~5 倍 | `[](href)` 是可点文本（工作区路径 → 右栏）；**没有**卡片形态 | `MdLink` 分支 [render.dart:446-470](../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L446)，点击落点 `_linkPath` + `FileOpenRequest` |
| B2 | `![]()` 渲染（图片、媒体） | 只显示 alt 文本，**不加载图片** | [render.dart:448-453](../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L448)；解析侧已产出 `image: true`（[inline_parser.dart:116](../../plugins/tree.ui.default/lib/ui/text/markdown/inline_parser.dart#L116)） |
| B3 | 自研懒渲染 | 全文一次解析（记忆化 48 条）+ 一次铺全部块 | `parseMarkdownMemo` [block_parser.dart:74](../../plugins/tree.ui.default/lib/ui/text/markdown/block_parser.dart#L74)；`buildMdBlocks` 一次返回全部 widget（[render.dart:246](../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L246)） |
| B4 | 流程图渲染 | 无 | — |
| B5 | 内嵌媒体文件渲染 | 无（连图片都没有） | — |
| B6 | HTML 代码渲染 | 无 | — |
| B7 | 更新定位：TMarkDown 做成轮子，UI 所有文本渲染都改成 TMarkdown（**待评估**） | 见 §0-9 | — |
| B8 | 渲染状态下编辑（无需切源码模式） | 只能预览↔源码两态 | `_showPreview` + `togglePreview`（[file_viewer.dart:677](../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L677)）；AST 无源码区间 |
| B9 | 交互按钮支持（如输入框） | 无 | — |
| B10 | 可折叠内容 `行首<|TreeFoldStart|> \n 行首<|/TreeFoldEnd|>`，多级 | 无（`<|…|>` 这类标记现在会被当普通文本） | — |

### 1.3 对话页

| # | 需求 | 现状 | 证据 |
| --- | --- | --- | --- |
| C1 | 用户消息中带的文件持久化显示（用自研内嵌文件） | 临时卡片；刷新/切会话即消失 | 卡片 [message_cards.dart:430-470](../../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L430)；显示行 `'attachments': null`（[conversation_db.dart:543](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L543)） |
| C2 | 进一步用自研 TMarkdown 渲染替代 | 消息正文**已经**是 `MarkdownText` | [message_cards.dart:401](../../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L401) |

> C2 的实际含义要澄清：对话页正文**已换**，剩下的是「附件卡」与「提问题面」两处还没进引擎（D4）。

### 1.4 右键工具栏

| # | 需求 | 现状（量化） | 证据 |
| --- | --- | --- | --- |
| D-UI | 「现在又大又丑，出来的时候还很怪（平滑出现，太慢了）」 | 行高 48px；进场 300ms + 逐项错峰淡入；左右各 16 内边距；菜单竖向 padding 8 | SDK `<flutter>/packages/flutter/lib/src/material/popup_menu.dart`：`:279`（`height = kMinInteractiveDimension`=48）、`:42`（`_kMenuDuration`=300ms）、`:755-757`（逐项 `Interval` 错峰）、`_PopupMenuDefaultsM2.menuItemPadding`（左右 16）；主题只配了 shape（[app_theme.dart:150](../../plugins/tree.ui.default/lib/ui/app_theme.dart#L150)） |
| 附 | 文本选区右键（`SelectionArea`）是**另一套** | 150ms 淡入 + Material 桌面按钮（左右各 20 内边距、最小 48×48） | SDK `material/text_selection.dart:1588`（`fadeDuration`=150ms）、`desktop_text_selection_toolbar_button.dart`（`_kToolbarButtonPadding` 左右 20） |

现有点位**13 处**（右键菜单 5 + `PopupMenuButton` 8）：
`showMenu`：`agent_list.dart:92` / `file_panel.dart:891` / `file_tree.dart:1131` / `session_list_panel.dart:123` / `terminal_panel.dart:375`；
`PopupMenuButton`：`file_sync_button.dart:273` / `message_input.dart:852` / `mode_switch.dart:48` /
`production_line_panel.dart:265` / `production_line_workbench.dart:1279,2136` / `subagent_view_switcher.dart:70` / `window_chrome.dart:382`。

---

## 2. 侦查详情（关键机制与坑）

### 2.1 文件面板的搬运式布局（决定 reveal 通道的形态）

`FilePanel` 打开 / 关闭查看器时，把**文件树那一格**在「`Expanded` 独子」与「`SplitPanes` 上格」之间**搬**，
靠 `GlobalKey _fileTabsKey` 保证元素不重建（[file_panel.dart:147](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L147)、
[:1069](../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L1069)）。

推论（写进计划约束）：
- reveal 请求**不能**做成 `FileTree(revealPath: …)` 这种参数——参数变化会触发 `didUpdateWidget`，
  而当前 `didUpdateWidget` 只在 workspaceId / teamId 变化时重载（[:198-210](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L198)），
  加参数容易在搬运时重复触发加载；
- 树有 `itemExtent = kFileTreeRowHeight`（22px，[:751](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L751)），
  所以"滚进视野"可以精算（`_scrollIntoView` 已经这么干，[:496](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L496)）；
- 树是**逐层懒加载**（`_loadDir`，[:277](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L277)），
  reveal 必须**逐级** `_loadDir` + `_expanded.add`，不能假设中间层已在内存里。

### 2.2 二进制与截断的现状（三条不同口径，别混）

| 路径 | 二进制判定 | 行为 |
| --- | --- | --- |
| files 插件 `content()`（UI 文件面板走这条） | **不判**（只有图像扩展名走 base64） | 其余一律 `_decodeText`：UTF-8 失败退 latin1（[local_files.dart:543](../../plugins/files/lib/src/local_files.dart#L543)）⇒ 乱码但不报错 |
| files 插件 `writeContent()` | 扩展名黑名单 `nonTextExtensions`（[:29-55](../../plugins/files/lib/src/local_files.dart#L29)） | 拒写，回 400 `not_text` |
| 核心工具面 `LocalWorkspaceIO.readFile`（agent 的 `read` 工具） | 前 8000 字节出现 NUL ⇒ 抛"二进制文件"（[local_workspace_io.dart:260](../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L260)、[:1182](../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L1182)） | 报错 |
| 查看器 | `content.contains('\u0000')` ⇒ `_isBinary` ⇒ 只读（[file_viewer.dart:745](../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L745) 附近） | 只读 + 提示条 |

**这张表就是 D1 的输入**：要么统一到"NUL 探测"（服务端加字段），要么前端先按扩展名黑名单挡一道。

### 2.3 大文件：三处规模感

1. `TextField` + `CodeEditingController` **全量持有**文本：2000 行文件在行号槽改成增量测量后不再卡首屏
   （[lib/README.md 不变量 12](../../plugins/tree.ui.default/lib/README.md)），但**文本进内存 + 着色**仍是整份；
2. 着色有 128 KB 上限，超了退单色（[code_highlight.dart:15](../../plugins/tree.ui.default/lib/ui/services/code_highlight.dart#L15)）——
   这一条已经挡掉了"打字发涩"的主因；
3. Markdown 预览**没有**任何规模防护：`MarkdownText` 一次铺全部块，`MdMetrics` 有预排但没被渲染层用来做窗口化。

### 2.4 自研引擎的真实缺口（逐项对到文件）

| 缺口 | 现状证据 | 需要动的地方 |
| --- | --- | --- |
| AST 无源码区间 | `ast.dart` 的节点只有结构字段 | `ast.dart` + `block_parser.dart`（S2） |
| 图片/媒体 | `image=true` 只出 alt 文本（[render.dart:448](../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L448)） | 新 `embed` 层（S4） |
| HTML | 无 | 白名单子集（S6，需拍板 D7） |
| 流程图 | 无 | mermaid 子集（S6） |
| 折叠标记 | 无 | `block_parser` 新块 + `RowExpandStore` 同源展开态（S5） |
| 渲染态编辑 | 需 offset（缺）+ 需源码回写（`PUT content`，已有） | S7 |
| 交互按钮 | 无 | S7（`MdAction` 块） |
| 懒渲染 | 一次铺全部 | S3（`SliverList` + `structureKey`） |

### 2.5 用户消息附件的证据链（为什么"不持久"）

1. 发送时前端先本地上屏：`_attachmentOf(meta)` → `ChatMessage(attachments: …)`
   （[message_panel.dart:2811-2813](../../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart#L2811)、[:2981](../../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart#L2981)）；
2. 服务端落库时**显示行**的 `attachments` 被写成 `null`
   （[conversation_db.dart:543](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L543)），
   完整附件只在 `messages_detail` 的 payload 里（[:53](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L53) 的 `payload: message.toJson()`）；
3. 中栏历史走 `/units` 与 `/conversations`，两者都经 `displayRowToJson`（[:522](../../plugins/tree.agent/lib/src/store/conversation_db.dart#L522)）；
4. ⇒ 任何一次"重载历史"都会把卡片抹掉。**修在 tree.agent**（显示行带上附件摘要：name/size/type/path）。

---

## 3. 方案设计

### 3.1 A1｜tab 右键菜单三条（+ 复用）

新增 `lib/ui/services/workspace_reveal.dart`（或扩展既有 [file_reveal.dart](../../plugins/tree.ui.default/lib/ui/services/file_reveal.dart)）：

```
Future<String?> revealInExplorer({required String teamId, required String relativePath})
  - 复用 FileTree._reveal 的三段判定（移动端 / SSH 模式 / 未配置工作目录）
  - 返回 null = 成功；否则给可直接展示的中文原因（不假装成功）
Future<String?> copyRelative(String relativePath)      // 已经是纯文本，直接 Clipboard
Future<String?> copyAbsolute({required String teamId, required String relativePath})
```

- tab 菜单新增三条：`从资源管理器打开`（= reveal，在资源管理器里选中该文件）、`复制路径`（**绝对路径**）、
  `复制相对路径`。⚠️ 语义待拍板：用户说的「从文件资源管理器打开」到底是"打开所在文件夹并选中"（reveal），
  还是"用系统默认关联程序打开这个文件"（shell open）——见 D2。两种都能做，只是按钮文案与实现不同。
- 树菜单的 `copy_path` 现在复制的是**相对路径**（[file_tree.dart:1548](../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1548) 的提示语是
  "已复制相对路径"），与 VS Code「Copy Path」= 绝对路径、「Copy Relative Path」= 相对路径的口径**不一致**。
  本次一并纠正：树菜单拆成两条，文案与行为对齐 VS Code（**这会改既有行为，需要拍板**，见 D2 的 b）。

### 3.2 A2｜树自动展开到已打开文件

新增 `lib/ui/services/file_tree_reveal.dart`：

```
class FileTreeReveal extends ChangeNotifier {
  static final instance = FileTreeReveal._();
  void request(String workspaceId, String path);   // 自增 revision 并通知
  int revision; String workspaceId; String path;
  bool claim(int revision);                        // 同一请求只落地一次（FileOpenRequest 同款）
}
```

- `FilePanel._openFile(path)` 之后（以及 `FileOpenRequest` 认领之后）调 `FileTreeReveal.instance.request(...)`；
- `FileTree` 在 `initState` 里挂监听、`dispose` 摘掉；收到请求后：
  1. `workspaceId` 不匹配 ⇒ 忽略（同 `FileOpenRequest` 口径）；
  2. 逐级父目录：`_expanded.add(dir)` + 未加载则 `await _loadDir(dir)`，**每级 await，失败就停在那一级并 toast 可读原因**；
  3. `_selectedPath = path`；`_scrollIntoView(index)`（按 `itemExtent` 精算，不猜）。
- **不自动改 `_treeWanted`**：面板太窄时树本来显示不出来（`_treeSplitDegradeBelow` = 400px），
  这时悄悄把树拉出来会挤掉查看器。是否要"打开文件时顺带把树叫回来" = D5。

验收判据（可执行）：打开 `a/b/c.txt` 后 `_expanded` ⊇ `{a, a/b}`、`_selectedPath == 'a/b/c.txt'`、
该行在初始视口内（`pixels` 落在 `[top, bottom]` 内），且**不产生重复 `_loadDir`**（用计数器）。

### 3.3 A3｜大文件懒加载（两条方案，必须拍板）

**方案 A（纯前端分块，零协议改动）**
- 一次仍取全文（≤8 MB），但渲染层切成 500 行一块的 `SliverList`，只排可见块；
- 行号槽按块给（块内 `CodeGutterMeasurer` 增量），块起始行号从块下标算；
- 编辑语义不变（控制器仍持全文）——**打字时不受影响**（着色已有 128 KB 上限）。
- 代价：8 MB 文本进内存 + JSON 解析仍是一次性（约 1~2 个长帧）。适合"读得慢但能用"。

**方案 B（协议层按块读，需要改 files 插件）**
- `GET /api/files/{id}/content?path=…&start_line=…&line_count=…`（**新增可选参数，缺省行为完全不变**，
  向后兼容：老客户端不传就是今天的行为）；
- 本机实现直接复用 `LocalWorkspaceIO.readFile(startLine, lineCount)` 的既有语义
  （[local_workspace_io.dart:227](../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L227)）；
  SSH 侧 `RemoteFiles` 已有分块读（`readChunkBytes`，[remote_files.dart:84](../../plugins/files/lib/src/remote_files.dart#L84)）；
- UI：**浏览用分块**（只读模式，虚拟列表 + 按需拉块）；**一旦用户要编辑，先把全文拉齐**再放开输入
  （否则"改了一半保存"会截断文件——这正是今天 `truncated` 只读的理由，见
  [file_viewer.dart:745](../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L745)）。
- 代价：跨插件改动（files 插件 + 一份契约测试），但这是唯一能撑住 8 MB 以上文件的形态。

**建议**：B 为正解，A 作为 B 落地前的过渡（先做 A 的 Markdown 侧懒渲染，代码侧等 B）。
D9 拍板。

> 无论 A/B，**Markdown 预览的懒渲染（B3）独立可做**：它不依赖协议，只依赖 AST 分块 + `MdMetrics`。

### 3.4 A4｜剔除二进制（三选一）

| 口径 | 做法 | 代价 | 副作用 |
| --- | --- | --- | --- |
| **① 前端扩展名黑名单（树里不显示）** | UI 过滤 `FileNode`：`.exe/.dll/.so/.dylib/.bin/.o/.a/.lib/.pdb/.class/.jar?/.zip?…`；**白名单优先**（图片/PDF/音视频/Office 即使"二进制"也要显示，因为查看器有专门分支） | 零协议改动 | 用户在树里看不到 `.exe` 这类文件（可能有人需要它存在感） |
| **② 服务端给二进制标记** | 列举时对每个文件读前 4 KB 探 NUL（`binaryProbeBytes` 已有，[:23](../../plugins/files/lib/src/local_files.dart#L23)），回 `binary: true`；树里置灰 + 不准点开 | 列举变慢（N 个文件 N 次 open/read；2000 项目录会明显变慢） | 大目录首屏变慢——与"不卡"需求冲突 |
| **③ 只挡"打开"不挡"显示"** | 树照常显示；点开时若判定二进制给一张"不可预览"卡（现在的 Office 分支就是这样） | 最小 | 用户仍会看到 `.exe` |

**建议**：① + ③ 组合（黑名单隐藏纯二进制，剩下点开了走"不可预览"卡），并在设置里留一个开关。
D1 拍板。

### 3.5 A5｜快捷键

| 键 | 动作 | 落点 | 注意 |
| --- | --- | --- | --- |
| `Ctrl+S` | 保存（**已有**） | `FileViewer._handleEditorKey` | 保持原样 |
| `Ctrl+F` | 打开查找条（在**当前查看器**内查找，不跨文件） | 新增 `_FindBar`（查看器本地态） | 与 `Ctrl+J` 同口径挂在查看器焦点树上，不抢全局 |
| `Ctrl+H`（替代）或查找条内「替换」开关 | 查找并替换 | 同上，替换只对可编辑文件开放 | 只读文件里"替换"置灰并说明原因 |
| `Ctrl+P` | 打印 | 待拍板 D10（`printing` 包 / 系统 shell verb） | 打印源码文件价值低；建议 v1 只对 PDF 与文本给"打印"，或干脆不做 |
| `Ctrl+O` | 从系统默认资源管理器打开 | 复用 §3.1 的 reveal | 与 D2 口径一致 |
| `Ctrl+W`（建议顺带） | 关闭当前 tab | `_closeFile` | VS Code 口径，用户没提但有此习惯 |

绑定位置：查看器局部（`Shortcuts`/`CallbackShortcuts` 包住 `FileViewer`）+ tab 条局部；
**不进 `main_page` 的全局表**（否则在设置页里按 Ctrl+F 会去打文件面板，那是错的对象）。

### 3.6 D-UI｜右键工具栏（唯一一条"纯收益、零风险"）

新增 `lib/ui/widgets/context_menu.dart`（全站唯一入口）：

```
Future<T?> showContextMenu<T>({
  required BuildContext context,
  required Offset position,
  required List<PopupMenuEntry<T>> items,
})
```

内部固定口径（写死在一处，改一处全站生效）：

| 项 | 今天（M2 默认） | 目标 | 理由 |
| --- | --- | --- | --- |
| 进场动画 | 300ms + 逐项错峰淡入 | `popUpAnimationStyle: const AnimationStyle(duration: Duration(milliseconds: 90))`（或 `AnimationStyle.noAnimation`） | 用户原话"出来的时候还很怪（平滑出现，太慢了）"；90ms 在感知上"立刻出现"但仍不是硬切 |
| 行高 | 48 | `PopupMenuItem(height: 28)`（或 30） | 48 是触屏最小命中尺寸，桌面鼠标场景过肥 |
| 字号 | `titleMedium`（14~16 视主题） | 13，`height: 1.2` | 与文件树（13）同档 |
| 左右内边距 | 16 | 10 | 配合行高收紧 |
| 菜单内边距 | 竖向 8 | 竖向 4 | 上下留白收紧 |
| 圆角 | `AppRadius.sm`(6) | 保持 6 | 已符合不变量 33 |
| 阴影/描边 | elevation 8 | 无边、一层 `dividerColor` 1px 或 elevation 4 | "又大又丑"里有一半是投影过重 |

改造点：13 处（§1.4）全部换成 `showContextMenu` / 统一 `PopupMenuItem` 构造；
`itemBuilder` 里的 `PopupMenuButton` 用 `popUpAnimationStyle` + `menuPadding` + `itemBuilder` 内部同款行高。

> 文本选区右键（`SelectionArea` 的 `contextMenuBuilder`）是另一套 API：
> 需要给 `MarkdownText` 的 `SelectionArea` 传自定义 `contextMenuBuilder` 才能换样式。
> 建议一步到位：统一成同一套"看起来是 TREE 的菜单"（否则文件里右键是一种、消息里右键是另一种）。D11。

### 3.7 C1｜用户消息附件持久化（跨插件）

1. `tree.agent`：`displayRowToJson` 的 `'attachments': null` → 从 payload 取**摘要**
   （`name` / `size` / `type` / `path` 四项，**不带内容**，体积可控），
   并在 `buildDisplayRecord` 时写进显示行（走 sembast 的一处写入），老库由既有 `backfillPreviews` 路径回填；
2. `tree.ui.default`：`_buildAttachments` 换成 TMarkDown 的 `MdEmbed`（文件卡形态，与 §3.8 同一实现），
   点击走 `FileOpenRequest`（工作区路径）；
3. 验收：发一条带 2 个附件（1 图 1 md）的消息 → 切会话 → 切回 → 卡片仍在；重启 UI → 仍在；点卡片 → 右栏打开。

### 3.8 B1/B2/B5｜内嵌文件卡 `MdEmbed`（TMarkDown 的第一个新块）

新块 `MdEmbedCard`（AST + 渲染两侧都新增）：

- 形态：矩形（`AppRadius.sm`）、左侧类型图标（复用 `fileTreeVisualFor`，[file_tree_icon.dart](../../plugins/tree.ui.default/lib/ui/widgets/file_tree_icon.dart) 单一事实来源）、
  右侧文件名（单行省略）、下部元信息行（大小 / 媒体时长）、整块行高 = 普通行 × **2~5**（按媒体信息有无取档）；
- 数据来源：`FileOpenRequest.instance.resolve(href, baseDir:)` 给相对路径 → `ApiService.getFilesWithMeta`
  或**直接读目录列举缓存**拿 `size`；图片缩略图用 `content`（base64，已有）；
- **三元降级**（重要）：解析不出路径 / 拿不到 size / 媒体类型不支持 ⇒ 退化成今天的一行可点文本，
  绝不画一个"看起来像卡片但点了没反应"的东西；
- 音频时长 / 视频封面：见 D8（v1 建议只给图标 + 大小）。

### 3.9 B3｜自研懒渲染

- 渲染入口从 `Column(buildMdBlocks(...))` 改成可选的 `SliverList`/分窗：按 `MdMetrics.structureKey`
  做块级缓存键（同一段文本不重解析），只对**可见块 + 前后各 2 块**建 widget；
- 超大文档（> 64 KB）**先按顶层块切窗**，块内再按行窗口（与中栏 `_RunMemberWindow` 同款思路：
  固定高度内滚窗口，[lib/README.md 不变量 37](../../plugins/tree.ui.default/lib/README.md)），
  避免一屏几百个块同时进 render 树；
- 红线（沿用 [message-render-plan.md](message-render-plan.md) §4.3）：**不许在 build 里跑全文解析**、
  不许新增 `SelectableText`、行高必须可预测（`MdMetrics` 与实测 ≤2px）。

### 3.10 B10｜折叠标记

语法（用户定）：`<|TreeFoldStart|>` 独占一行（可带标签）开始、`<|/TreeFoldEnd|>` 结束，**支持嵌套**。

- 解析：`block_parser` 新增 `MdFold(level, title, blocks)`；未配对的标记**按普通段落显示**（宁可显示原文，不吞内容）；
- 展开态：复用 `RowExpandStore`（[row_metrics.dart](../../plugins/tree.ui.default/lib/ui/metrics/row_metrics.dart)），
  key 用 `structureKey + 块路径`（所以 S2 的源码区间是前置）；
- 默认展开/收起：**默认展开**（可折叠内容多半是模型想让人看的重点），只在超过 N 块时默认收起（D12）。

### 3.11 B4/B6｜流程图与 HTML（都要先定安全边界）

- **流程图**：不引 mermaid（数十万行 JS / 无 Dart 实现）。自研 `graph TD/LR + A[文字] --> B` 子集，
  布局用简易分层（Sugiyama-lite：按入度分层 + 同层居中），画 `CustomPaint` 方框 + 折线箭头。
  **不支持**子图 / 样式类 / 时序图 / 类图——遇到就退化成代码块（原文可见）。
- **HTML**：**不引 webview**（新依赖 + 安全面）。白名单子集渲染：`p / br / b / strong / i / em / u / s /
  code / pre / ul / ol / li / blockquote / hr / h1~h6 / table / img(src 仅工作区内)`；
  **不进白名单的标签**：整段退化成代码块（不静默丢弃内容）；**永远不执行脚本、不加载远程资源、不解析 `style`**。

### 3.12 B7/B8/B9｜渲染态编辑、交互按钮、全站替换

- **渲染态编辑（B8）**：靠 S2 的 `sourceSpan`，把块映射回原文区间；用户在**渲染块上双击/回车**就地把该块切成
  编辑态（段落/标题/列表项：行内纯文本编辑；代码块：代码编辑；表格：单元格编辑），失焦/回车提交 →
  只替换原文该区间 → 走既有 `saveFileContent(if_size)` 保存（**保存语义一字不改**）。
  块类型不支持编辑（嵌入卡 / 媒体 / 流程图）就提示原因。
- **交互按钮（B9）**：新增 `{{button:标签|action:动作}}` 行内/块级语法，动作白名单（第一版）：
  `send:<文本>`（填进输入框）/ `open:<路径>`（右栏打开）/ `copy:<文本>`。**不做任意脚本**。
- **全站替换（B7，待评估）**：见 §0-9 的量化与 D6 建议（只替换内容面 6 处）。

---

## 4. 待拍板（D1~D12）

| # | 问题 | 建议默认 | 影响 |
| --- | --- | --- | --- |
| D1 | 「剔除二进制文件」的口径 | **①+③**：树里按扩展名黑名单隐藏纯二进制（白名单优先），剩下的点开给"不可预览"卡；设置里留开关 | A4、S1 |
| D2 | 「从文件资源管理器打开」= 选中文件（reveal）还是用默认程序打开文件（shell open）？另：树菜单「复制路径」是否改成绝对路径（VS Code 口径，会改既有行为） | reveal；树菜单拆两条（Copy Path=绝对 / Copy Relative Path=相对） | A1、A5 |
| D3 | 是否允许改 `tree.agent` 的显示行 JSON（`attachments` 摘要） | **是**（这是附件持久化的唯一正解；老库回填） | C1 |
| D4 | 对话页还要不要继续换渲染（附件卡 / 提问题面进引擎） | 附件卡进引擎（S4 同批），提问题面下一批 | C2 |
| D5 | 打开文件时若树被窄面板降级隐藏，要不要自动把树叫回来 | **不自动**（挤掉查看器更糟）；只在 tab 菜单里加"在树中定位" | A2 |
| D6 | TMarkDown 替换范围 | **内容面 6 处**（消息正文 / 思考详情 / md 预览 / 系统提示正文 / 附件卡 / 提问题面），UI 标签不动 | B7 |
| D7 | HTML / 流程图的边界 | HTML：白名单子集 + 退化代码块；流程图：`graph TD/LR` 子集 + 退化代码块；都不引三方 | B4、B6 |
| D8 | 音频时长 / 视频封面 / 内嵌播放 | v1 只做"图标 + 大小 + 点击打开"；时长解析（mp3/wav/mp4 头部）排 v2；**不引播放器依赖** | B1、B2、B5 |
| D9 | 大文件懒加载走 A（纯前端）还是 B（files 插件加 `start_line/line_count`） | **B**（A 作过渡）；浏览分块只读，编辑先把全文拉齐 | A3 |
| D10 | `Ctrl+P` 打印 | **v1 不做**（打印源码价值低 + 需引入 `printing` 或走系统 shell）；若要做，只对 PDF 与纯文本 | A5 |
| D11 | 文本选区右键（`SelectionArea`）是否也换成 TREE 风格菜单 | 是（否则文件里右键与消息里右键长得不一样） | D-UI |
| D12 | 折叠块默认展开还是收起 | 默认展开；块数 > 20 时默认收起并在标题给"共 N 块" | B10 |

---

## 5. 切片计划（每片独立提交、可单独回滚）

| 切片 | 范围 | 主要文件 | 验收（可执行） | 风险 |
| --- | --- | --- | --- | --- |
| **S1 右键菜单统一 + tab 三条** | §3.1 + §3.6：`showContextMenu` helper；13 处替换；tab 菜单加 reveal / copy path / copy relative；抽 `workspace_reveal` 服务 | `ui/widgets/context_menu.dart`(新)、`ui/services/workspace_reveal.dart`(新)、`file_panel.dart`、`file_tree.dart`、`agent_list.dart`、`session_list_panel.dart`、`terminal_panel.dart` | 新增 `test/context_menu_test.dart`：菜单项高度 28、转场 ≤120ms（`pumpAndSettle` 帧数上限）、无 elevation 溢出；`file_panel` 的 tab 菜单出现 3 条新项且点击走对应服务（HTTP 打桩） | 低（纯 UI） |
| **S2 AST 源码区间** | `ast.dart` 每个块带 `offset/length`（行区间）；`block_parser` 填；`MdMetrics.structureKey` 加区间指纹 | `ui/text/markdown/ast.dart`、`block_parser.dart`、`metrics.dart` | `markdown_parse_test` 增：块区间拼起来覆盖全文、相邻块不重叠、fold 嵌套区间包含关系 | 中（碰解析核心） |
| **S3 懒渲染** | §3.9：块级窗口 + `structureKey` 缓存；Markdown 预览切到它 | `render.dart`、新增 `ui/text/markdown/lazy.dart` | 新增 `test/markdown_lazy_test.dart`：200KB 文档首帧建 widget ≤ N 块（探针计数）、滚到底内容完整、`MdMetrics` 预排 vs 实测 ≤2px | 中 |
| **S4 内嵌文件卡 `MdEmbed`** | §3.8 + `![]()` 图片缩略图；对话页附件卡换它 | `ast.dart`、`block_parser.dart`、`inline_parser.dart`、`render.dart`、`message_cards.dart` | 新增 `test/markdown_embed_test.dart`：卡形态（类型图标/文件名/大小三要素）、2~5 倍行高、点击发 `FileOpenRequest`、解析失败退化成文本；图片 `![]()` 出 `Image.memory` | 中（要读文件，注意只在可见时加载） |
| **S5 折叠块** | §3.10 `<|TreeFoldStart|>` 多级 | `block_parser.dart`、`render.dart`、`row_metrics.dart`（复用展开态） | 新增 `test/markdown_fold_test.dart`：三级嵌套展开收起、未配对退化成段落、展开态进 `RowExpandStore` 且标尺一致 | 中 |
| **S6 HTML 白名单 + 流程图子集** | §3.11 | 新增 `ui/text/markdown/html_subset.dart`、`graph_view.dart` | `test/markdown_html_test.dart`（白名单标签渲染 / 非白名单退化代码块 / 无脚本执行）、`test/markdown_graph_test.dart`（两层图节点数/箭头数、非法语法退化） | 中高（自研布局） |
| **S7 渲染态编辑 + 交互按钮** | §3.12 | `render.dart`、`file_viewer.dart`、`ast.dart` | `test/markdown_edit_test.dart`：编辑一个段落 → 只改该区间 → `saveFileContent` 的 `if_size` 正确；不可编辑块给原因；按钮动作白名单 | **高**（碰保存语义） |
| **S8 文件树 reveal + 大文件** | §3.2 + §3.3（A 先行；B 另起） | `ui/services/file_tree_reveal.dart`(新)、`file_tree.dart`、`file_panel.dart`、（B）`plugins/files` | `test/file_tree_reveal_test.dart`：逐级展开、选中、滚入视口、不重复 `_loadDir`、workspaceId 不匹配时忽略 | 中 |
| **S9 对话页附件持久化** | §3.7（含 D3 的 tree.agent 改动） | `plugins/tree.agent/lib/src/store/conversation_db.dart`、UI `message_cards.dart` | `conversation_db_test`：显示行带 attachments 摘要；UI：切会话/重启后卡片仍在 | 中（跨插件 + 老库回填） |

**建议执行序**：S1（最快见效、零风险）→ S9（真 bug）→ S2 → S3 → S4 → S8 → S5 → S6 → S7。
每片独立提交、独立出包真机验收（沿用 [message-render-plan.md](message-render-plan.md) 的 D8 节奏）。

---

## 6. 测试与门禁

- UI 插件：`cd plugins/tree.ui.default && flutter test`；本批新增用例见 §5 每行的「验收」列；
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

## 7. 风险与已知限制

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

## 8. 本轮不做（范围克制）

- 不做"任意 HTML / 完整 mermaid"（无 Dart 实现，引 JS 引擎等于引一个新运行时）；
- 不做内嵌视频播放器（需第三方依赖，D8）；
- 不做远程（http/https）资源加载与外部浏览器打开（本仓没有外部打开器，也不该悄悄联网）；
- 不改文件的保存 / 冲突 / 只读三套语义（S7 只做"块区间替换"，其余一字不动）；
- 不动中栏滚动模型（S3 的懒渲染只替换 Markdown 内部的铺块方式，不改 `MessageFeed` / 补页 / 锚点）。
