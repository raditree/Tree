# 分册 B：侦查详情（关键机制与坑）

> 分册：主索引见 [tmarkdown-and-file-explorer-recon.md](../tmarkdown-and-file-explorer-recon.md)
> （需求总览 / 接线总图 / 拍板记录 / 任务拆分 / 门禁与范围都在主索引）。
> 日期：2026-12-07。本册只讲一件事；跨册引用写「主索引 §x」。

> 对应主索引 §1 的插座来源与 §3 的风险来源。讲"为什么难"：搬运式布局、二进制三套口径、大文件规模、引擎缺口、附件证据链。

---

## 侦查详情（关键机制与坑）

### 1. 文件面板的搬运式布局（决定 reveal 通道的形态）

`FilePanel` 打开 / 关闭查看器时，把**文件树那一格**在「`Expanded` 独子」与「`SplitPanes` 上格」之间**搬**，
靠 `GlobalKey _fileTabsKey` 保证元素不重建（[file_panel.dart:147](../../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L147)、
[:1069](../../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L1069)）。

推论（写进计划约束）：
- reveal 请求**不能**做成 `FileTree(revealPath: …)` 这种参数——参数变化会触发 `didUpdateWidget`，
  而当前 `didUpdateWidget` 只在 workspaceId / teamId 变化时重载（[:198-210](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L198)），
  加参数容易在搬运时重复触发加载；
- 树有 `itemExtent = kFileTreeRowHeight`（22px，[:751](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L751)），
  所以"滚进视野"可以精算（`_scrollIntoView` 已经这么干，[:496](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L496)）；
- 树是**逐层懒加载**（`_loadDir`，[:277](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L277)），
  reveal 必须**逐级** `_loadDir` + `_expanded.add`，不能假设中间层已在内存里。

### 2. 二进制与截断的现状（三条不同口径，别混）

| 路径 | 二进制判定 | 行为 |
| --- | --- | --- |
| files 插件 `content()`（UI 文件面板走这条） | **不判**（只有图像扩展名走 base64） | 其余一律 `_decodeText`：UTF-8 失败退 latin1（[local_files.dart:543](../../../plugins/files/lib/src/local_files.dart#L543)）⇒ 乱码但不报错 |
| files 插件 `writeContent()` | 扩展名黑名单 `nonTextExtensions`（[:29-55](../../../plugins/files/lib/src/local_files.dart#L29)） | 拒写，回 400 `not_text` |
| 核心工具面 `LocalWorkspaceIO.readFile`（agent 的 `read` 工具） | 前 8000 字节出现 NUL ⇒ 抛"二进制文件"（[local_workspace_io.dart:260](../../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L260)、[:1182](../../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L1182)） | 报错 |
| 查看器 | `content.contains('\u0000')` ⇒ `_isBinary` ⇒ 只读（[file_viewer.dart:745](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L745) 附近） | 只读 + 提示条 |

**这张表就是 D1 的输入**：要么统一到"NUL 探测"（服务端加字段），要么前端先按扩展名黑名单挡一道。

### 3. 大文件：三处规模感

1. `TextField` + `CodeEditingController` **全量持有**文本：2000 行文件在行号槽改成增量测量后不再卡首屏
   （[lib/README.md 不变量 12](../../../plugins/tree.ui.default/lib/README.md)），但**文本进内存 + 着色**仍是整份；
2. 着色有 128 KB 上限，超了退单色（[code_highlight.dart:15](../../../plugins/tree.ui.default/lib/ui/services/code_highlight.dart#L15)）——
   这一条已经挡掉了"打字发涩"的主因；
3. Markdown 预览**没有**任何规模防护：`MarkdownText` 一次铺全部块，`MdMetrics` 有预排但没被渲染层用来做窗口化。

### 4. 自研引擎的真实缺口（逐项对到文件）

| 缺口 | 现状证据 | 需要动的地方 |
| --- | --- | --- |
| AST 无源码区间 | `ast.dart` 的节点只有结构字段 | `ast.dart` + `block_parser.dart`（S2） |
| 图片/媒体 | `image=true` 只出 alt 文本（[render.dart:448](../../../plugins/tree.ui.default/lib/ui/text/markdown/render.dart#L448)） | 新 `embed` 层（S4） |
| HTML | 无 | 白名单子集（S6，需拍板 D7） |
| 流程图 | 无 | mermaid 子集（S6） |
| 折叠标记 | 无 | `block_parser` 新块 + `RowExpandStore` 同源展开态（S5） |
| 渲染态编辑 | 需 offset（缺）+ 需源码回写（`PUT content`，已有） | S7 |
| 交互按钮 | 无 | S7（`MdAction` 块） |
| 懒渲染 | 一次铺全部 | S3（`SliverList` + `structureKey`） |

### 5. 用户消息附件的证据链（为什么"不持久"）

1. 发送时前端先本地上屏：`_attachmentOf(meta)` → `ChatMessage(attachments: …)`
   （[message_panel.dart:2811-2813](../../../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart#L2811)、[:2981](../../../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart#L2981)）；
2. 服务端落库时**显示行**的 `attachments` 被写成 `null`
   （[conversation_db.dart:543](../../../plugins/tree.agent/lib/src/store/conversation_db.dart#L543)），
   完整附件只在 `messages_detail` 的 payload 里（[:53](../../../plugins/tree.agent/lib/src/store/conversation_db.dart#L53) 的 `payload: message.toJson()`）；
3. 中栏历史走 `/units` 与 `/conversations`，两者都经 `displayRowToJson`（[:522](../../../plugins/tree.agent/lib/src/store/conversation_db.dart#L522)）；
4. ⇒ 任何一次"重载历史"都会把卡片抹掉。**修在 tree.agent**（显示行带上附件摘要：name/size/type/path）。

---

