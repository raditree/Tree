# 分册 C：右侧文件浏览器方案

> 分册：主索引见 [tmarkdown-and-file-explorer-recon.md](../tmarkdown-and-file-explorer-recon.md)
> （需求总览 / 接线总图 / 拍板记录 / 任务拆分 / 门禁与范围都在主索引）。
> 日期：2026-12-07。本册只讲一件事；跨册引用写「主索引 §x」。

> 对应主索引 §3 的 T1/T2 任务：tab 右键三条、树 reveal、大文件分块、二进制卡、快捷键。插座定义见主索引 §1。

---

## 文件浏览器方案

### 1. A1｜tab 右键菜单三条（用户 2026-12-07 拍板：reveal + VS Code 口径复制）

新增 `lib/ui/services/workspace_reveal.dart`（插座②）：

```
Future<String?> absolutePath({required String teamId, required String relativePath})
Future<String?> revealInExplorer({required String teamId, required String relativePath})
Future<String?> copyPath({required String teamId, required String relativePath})        // 绝对路径
String?        copyRelativePath(String relativePath)                                    // 相对路径，无需 IO
```

- **语义已拍板**：「从文件资源管理器打开」= **打开所在文件夹并选中该文件**（Windows `explorer /select,`、
  macOS `open -R`，即既有 [file_reveal.dart](../../../plugins/tree.ui.default/lib/ui/services/file_reveal.dart) 的口径），
  **不是**"用默认程序打开文件"。菜单文案用「在文件资源管理器中显示」以免歧义。
- **复制口径已拍板（VS Code 同款）**：`复制路径` = **绝对路径**，`复制相对路径` = 工作区相对路径。
  树菜单今天那颗「复制路径」实际复制的是相对路径（提示语自己都写着"已复制相对路径"，
  [file_tree.dart:1548](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1548)）——**本次拆成两条**，
  文案与行为对齐 VS Code。这是**行为修正**，写进 CHANGELOG。
- 三段判定（移动端 / SSH 远端 / 未配工作目录算不出绝对路径）从 `FileTree._reveal` **搬进插座**，
  树与 tab 共用同一份；`FileTree` 里那份私有实现删掉（不留第二份）。
- 另加一条 `openWithSystem()`（默认程序打开）：本轮**只给内嵌卡与"不可预览"卡用**，
  不进右键菜单（用户没要这个语义，留一个入口就够）。

#### 1.1 tab 右键菜单的**最终条目清单**（顺序即菜单顺序，用户 2026-12-12 截图确认现状 5 条）

现状（2026-12-12 真机截图，`tmarkdown-and-file-explorer-recon.md` 的 tab 上右键）：

```
切到源码                 ← 仅当 canTogglePreview（md/svg）
复制内容                 ← 仅当 canCopyContent
重新加载（放弃未保存的改动） ← 仅当 canReload
下载
关闭
```

**「保存」这次没出现是正确行为**：它只在 `isDirty` 为真时才进菜单（
[file_panel.dart:900](../../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L900) 起的 `if (state != null && state.isDirty)`），
截图里那个文件没有未保存改动 ⇒ 不出现。这条口径**不改**。

改后（8~10 条，按**分组**排，不留一条长列表）：

| 组 | 条目 | 出现条件 | 落到哪 |
| --- | --- | --- | --- |
| ① 编辑 | 保存（`Ctrl+S`） | `isDirty` | 既有 `saveIfDirty` |
| | 切到源码 / 切到预览 | `canTogglePreview` | 既有 `togglePreview` |
| ② 内容 | 复制内容 | `canCopyContent` | 既有 `copyContent` |
| | 复制路径（绝对） | **总是**（本地 / SSH 都能算相对，绝对算不出时给可读原因） | **新** `WorkspacePathService.copyPath` |
| | 复制相对路径 | **总是** | **新** `copyRelativePath` |
| ③ 磁盘 | 在文件资源管理器中显示（`Ctrl+O`） | 移动端不出现；SSH / 未配工作目录时置灰 + tooltip 说原因 | **新** `revealInExplorer` |
| | 重新加载（放弃未保存的改动） | `canReload` | 既有 `reloadFromDisk` |
| | 在树中定位 | 树可见且有该路径时 | **新** `FileTreeReveal`（§2） |
| ④ 其它 | 下载 | 总是 | 既有 `_handleDownload` |
| | 关闭（`Ctrl+W`） | 总是 | 既有 `_closeFile` |

**为什么"算不出绝对路径"时置灰而不是整条隐藏**：用户点过就知道这条路存在、只是当前 agent 走 SSH/没配工作目录；
整条消失会让人以为"这个功能对某些文件不生效"，而置灰 + tooltip 说的是"为什么不行、去哪改"——
这与本仓既有口径一致（[file_tree.dart:1518](../../../plugins/tree.ui.default/lib/ui/widgets/file_tree.dart#L1518) 的 `_reveal` 今天就是弹一句原因）。

**同一份清单也给树右键菜单用**（§2 之后的树菜单改造）：树的条目是 tab 的子集，
即「在文件资源管理器中显示 / 复制路径 / 复制相对路径 / 重命名 / 删除 / 下载 / 新建」，**顺序与分组同源**，
由 `TreeMenuEntry` 的 `group` 字段统一切分，不在两处各写一遍顺序。

### 2. A2｜树自动展开到已打开文件（插座⑥）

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

> **P2 落地记录（2026-12-13）**：已实现并出包验收，落点与上面的设计一致，三处按实测补正：
> ① **签名是命名参数**（`request({required workspaceId, required path})`），不是位置参数——本仓
> 既有广播通道（`FileOpenRequest` / `TerminalToggleRequest`）都是命名参数，别为了一段伪代码破例；
> ② **同路径重复请求也自增 revision**（不做同路径去重）：树可能已经被用户收起来或滚走了，
> "再定位一次"必须能生效；
> ③ **树比请求后挂载时首帧补认一次**（`initState` 的 `addPostFrameCallback` 里再调一次
> `_onRevealRequested`）——右栏第一次打开文件窗就是这个顺序，不补认第一次会哑火。
> 另外 `_openFile` 这一发对"从树里点开文件"是**幂等**的（树本来已展开、已选中），
> 一致性优先于省一次广播：否则 `_openFile` 要长出一个"这次是谁打开的"入参，而调用方有四五处。
> 钉子用例：`test/file_tree_reveal_test.dart`（通道 + 树落地，10 条）与
> `test/file_panel_reveal_test.dart`（面板级接线：`_openFile` / `FileOpenRequest` / tab 菜单，4 条）。

### 3. A3｜大文件懒加载（用户 2026-12-07 拍板：**改 files 插件**）

**协议（files 插件，向后兼容的纯增量）**

`GET /api/files/{workspaceId}/content` 新增三个**可选**查询参数与一个响应字段：

| 名称 | 方向 | 语义 |
| --- | --- | --- |
| `start_line` | 请求，可选 | 1 基起始行；缺省 = 全文（与今天完全一致） |
| `line_count` | 请求，可选 | 取多少行；缺省 = 到结尾 |
| `max_bytes` | 请求，可选 | 本次最多回多少字节（夹在插件既有上限内） |
| `total_lines` | 响应，新增 | 文件总行数（本机与 SSH 都由插件的读取层算，见下） |
| `binary` | 响应，新增 | `true` = 二进制（前 4 KB 探到 NUL，判定口径见本册 §3.4） |
| `truncated` | 响应，已有 | 本次是否只回了片段 |

实现落点（**不新写一套读文件逻辑，复用既有能力**）：
- 本机：[local_workspace_io.dart:227](../../../packages/tree_local_exec/lib/src/local_workspace_io.dart#L227) 的
  `readFile(startLine, lineCount, maxBytes)` **已经实现**这套语义（含 `totalLines` / `truncated`），
  files 插件的 `LocalFiles.content()` 改成"带参数就转调它"；不带参数走今天的整份读（零行为变化）；
- 远端：`RemoteFiles` 已有分块读（`readChunkBytes`，[remote_files.dart:84](../../../plugins/files/lib/src/remote_files.dart#L84)），
  按同一套参数做"读到够行数就停"，`total_lines` 由 `wc -l` 同一次往返取（远端已有命令通道）；
- **不改协议包**：这是插件自己的 REST 端点在加查询参数，`ApiPaths` 不变，核心零改动。

**UI（浏览分块 / 编辑拉全）**

| 状态 | 判据 | 行为 |
| --- | --- | --- |
| 小文件 | 字节数 ≤ `kChunkedLoadThreshold`（建议 512 KB） | 走今天的老路（一次整份），零风险 |
| 大文件 · 浏览 | 超过阈值且**未请求编辑** | 只读视图按行窗口渲染：先拉首屏 `line_count = 400`，滚到底部继续拉；顶部/底部各留 1 块预取；行号直接用 `start_line` 偏移，**块内**再交给已有的 `CodeGutterMeasurer` 增量测量 |
| 大文件 · 编辑 | 用户双击正文 / 点「编辑」/ 按任意输入键 | 先 `GET` 全文（不带参数）→ 校验未截断 → 再切可编辑；**切块内容永不可写回**（写回会把文件截短，这正是今天 `truncated` 只读的理由，[file_viewer.dart:745](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L745)） |
| 大文件 · 只读大文件 | 全文仍超插件上限（> 8 MB） | 保持只读，顶部提示"文件较大，已按需加载：可浏览全篇，编辑请下载后用专用工具" |

**为什么这样接线而不是"在查看器里补个 if"**：阈值、分块大小、预取块数、编辑闸门全部集中在
`lib/ui/services/chunked_text_source.dart` 一个类里（**插座**：`TextSource`，两种实现 `WholeTextSource` /
`ChunkedTextSource`，`FileViewer` 只依赖接口）。将来换阈值、换预取策略、加"按需搜索全文"都只改这一个类，
`file_viewer.dart` 不出现第二处 `if (size > ...)`。

### 4. A4｜二进制（用户 2026-12-07 拍板：**树里不隐藏，点开显示「二进制文件不支持查看」**）

拍板口径：**树照常列出全部条目**（不隐藏、不置灰），点开时按主索引 §1 插座①的 `FileKind` 判定，
非文本类给一张**统一的"不可预览"卡**（今天 Office 走的就是这个分支，[file_viewer.dart:1465](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L1465) 的
`_buildUnsupportedView`），文案按种类区分：

| 种类 | 卡片文案 | 卡片动作 |
| --- | --- | --- |
| 二进制（未知类型且内容判为二进制） | **二进制文件不支持查看** | 「下载」+「在文件资源管理器中显示」+「用默认程序打开」 |
| PDF | 不支持编辑（可预览） | 预览正体（今天已是） |
| Office | 需要外部应用打开 | 下载 + 显示 + 默认程序打开 |
| 音视频 | 不支持内嵌播放（显示时长 / 封面，见分册 E） | 下载 + 显示 + 默认程序打开 |

**判定顺序（一处判，写在插座①里）**：

1. **文本白名单优先**（扩展名命中）⇒ 文本；
2. **已知媒体种类**（图片 / PDF / SVG / 音频 / 视频 / Office / 压缩包）⇒ 各归各类；
3. 其余：用响应里的 `binary` 字段（本册 §3）——`true` 判二进制，`false` 判"未知文本"（可编辑，与今天
   `_FileType.unknown` 同口径）。

> 关键点：**判定消费服务端给的 `binary`，前端不再重扫字节**。
> 前端今天靠 `content.contains('\u0000')`（[file_viewer.dart:487](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L487)），
> 那是"读到全文才有得判"——一旦走分块（本册 §3），前端手上只有一段，重扫必然误判。
> 所以 `binary` 必须由插件在整份读或探针读时判定并随响应回来。

**为什么树里不隐藏**（拍板即结论，写清理由免得以后被"顺手优化"掉）：
树是"这个工作区里有什么"的事实陈述；隐藏二进制会让"我明明有这个文件"变成灵异事件。
"能不能看"是查看器的职责，不是树的职责 —— 这也与今天的既有口径一致（Office 文档一直显示、点开给提示卡）。

### 5. A5｜快捷键

| 键 | 动作 | 落点 | 注意 |
| --- | --- | --- | --- |
| `Ctrl+S` | 保存（**已有**） | `FileViewer._handleEditorKey`（[file_viewer.dart:804](../../../plugins/tree.ui.default/lib/ui/widgets/file_viewer.dart#L804)） | 保留原逻辑，接入统一派发（见下） |
| `Ctrl+F` | 打开查找条（**当前查看器**内，不跨文件） | 新增 `_FindBar`（查看器本地态） | 与 `Ctrl+J` 同口径挂在查看器焦点树上，**不进全局表** |
| `Ctrl+H` | 替换（查找条切替换模式） | 同上 | 只读 / 分块浏览态下置灰并写明原因 |
| `Ctrl+O` | 在文件资源管理器中显示 | 插座② `revealInExplorer` | 与右键菜单同一条能力 |
| `Ctrl+P` | 打印 | **v1 不做**（用户未要求打源码；`printing` 包或系统 shell verb 都是新依赖 / 新面） | 键位不占，将来要做先拍板 |
| `Ctrl+W` | 关闭当前 tab | `_closeFile`（[file_panel.dart:387](../../../plugins/tree.ui.default/lib/ui/widgets/file_panel.dart#L387)） | VS Code 口径，顺带补上 |

**接线形态（反补丁）**：不在 6 个动作各自的 widget 上各挂一份 `CallbackShortcuts`。新增
`lib/ui/services/editor_commands.dart`（与 [terminal_toggle_request.dart](../../../plugins/tree.ui.default/lib/ui/services/terminal_toggle_request.dart) 同范式）：

> **P3 落地记录（2026-12-13）**：已实现并出包验收。与上文设计的三处差异按实测记下：
> ① 键位表里 **Ctrl 与 Cmd 各一条**（`kEditorShortcuts`，共 10 条映射 / 5 条命令），
> macOS 靠 `meta:` 走同一张表，不写两套；菜单文案取 `EditorCommand.x.hint`（有测试比对表与文案）；
> ② `dispatch` **只派给可用的那一份、不广播**——分屏时两个窗格都注册了 `closeTab`，
> 广播会把两个 tab 一起关掉；
> ③ 查找条的匹配 / 替换引擎**归查看器**（条子是纯受控控件）：只有它持有共享缓冲的控制器，
> 条子里再拿一份文本就成两处真源、双开时互相覆盖。
> 另记三个接线坑（详见 [分册 F](F-phasing.md) 的 P3 落地记录）：控件类型必须恒定
> （`FindBar(visible:)` 而不是 `if` 增删）、Enter 走 `onSubmitted`、跳转不许抢焦点。

```
enum EditorCommand { save, find, replace, revealInExplorer, closeTab }

class EditorCommands extends ChangeNotifier {          // 全局单例
  void register(EditorCommand c, EditorCommandHandler h, {required bool Function() available});
  void unregister(EditorCommand c, EditorCommandHandler h);
  bool isAvailable(EditorCommand c);
  Future<void> dispatch(EditorCommand c);
}
```

键位表集中在一处（`Map<ShortcutActivator, EditorCommand>`），由 `FilePanel` 一层的
`CallbackShortcuts` 统一派发；查看器 / 面板**注册处理器**（谁有资格响应谁注册）。
好处：键位改一次全生效；「此刻能不能做」（只读时替换、无 tab 时关 tab）
由同一个 `isAvailable` 给出，**菜单项与键位读同一份** ⇒ 不会出现"菜单能点、快捷键没反应"。

