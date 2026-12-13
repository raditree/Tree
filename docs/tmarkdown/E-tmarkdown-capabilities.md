# 分册 E：TMarkDown 渲染能力方案

> 分册：主索引见 [tmarkdown-and-file-explorer-recon.md](../tmarkdown-and-file-explorer-recon.md)
> （需求总览 / 接线总图 / 拍板记录 / 任务拆分 / 门禁与范围都在主索引）。
> 日期：2026-12-07。本册只讲一件事；跨册引用写「主索引 §x」。

> 对应主索引 §3 的 T3~T7 组：附件持久化、内嵌文件卡与媒体、懒渲染、折叠、HTML 与流程图、渲染态编辑与交互按钮。

---

## TMarkDown 能力方案

### 1. C1｜用户消息附件持久化（跨插件）

1. `tree.agent`：`displayRowToJson` 的 `'attachments': null` → 从 payload 取**摘要**
   （`name` / `size` / `type` / `path` 四项，**不带内容**，体积可控），
   并在 `buildDisplayRecord` 时写进显示行（走 sembast 的一处写入），老库由既有 `backfillPreviews` 路径回填；
2. `tree.ui.default`：`_buildAttachments` 换成 TMarkDown 的 `MdEmbed`（文件卡形态，与本册 §2 同一实现），
   点击走 `FileOpenRequest`（工作区路径）；
3. 验收：发一条带 2 个附件（1 图 1 md）的消息 → 切会话 → 切回 → 卡片仍在；重启 UI → 仍在；点卡片 → 右栏打开。

### 2. B1/B2/B5｜内嵌文件卡 `MdEmbed`（TMarkDown 的第一个新块）

新块：`MdEmbedCard`（**AST 侧 `MdEmbed` 节点 + 渲染侧一个 renderer，注册进插座⑤**）。两种来源合一：

| 来源 | 语义 | 形态 |
| --- | --- | --- |
| `[](路径)` | **文件卡**（用户点名的那种矩形） | 左类型图标 / 右文件名 / 下部"大小 · 种类"；音频再多一行时长；点击 → 右栏打开 |
| `![](路径)` | **内嵌预览** | 图片：缩略图正体；视频：封面缩略图 + 播放角标（**不内嵌播放**，点了用系统默认程序打开）；音频：波形/图标 + 时长；其它：退化成文件卡 |

尺寸口径（写进 `MdStyles`，与 `MdMetrics` 同源，否则标尺必漂）：

| 档 | 触发条件 | 高度 | 依据 |
| --- | --- | --- | --- |
| 紧凑卡 | `[]()` 且无媒体信息（未知大小 / 非媒体） | 2 × 正文行高 | 用户："视情况行高二至五倍" |
| 标准卡 | `[]()` 有大小 + 类型 | 3 × 正文行高 | 三行信息（图标行 / 文件名 / 元信息） |
| 媒体卡 | 图片缩略图 / 视频封面 / 音频 | 4 × 正文行高（图与封面按 16:9 内嵌，夹在 4~5 之间） | 同上 |

数据与降级（**三级降级，绝不画"看着能点却没反应"的东西**）：

1. **路径**：`FileOpenRequest.instance.resolve(href, baseDir:)` —— 解析不出（外部 URL / 越界 / 目录）
   ⇒ 退化成今天的一行可点文本（行为与现在完全一致）；
2. **元信息**：`FileKind`（插座①）给种类与图标；`size` 取自
   `ApiService.getFilesWithMeta` 的目录列举缓存（**不额外发请求**：打开 Markdown 时先列一次所在目录，
   一次拿全同目录文件的 size/type），拿不到 ⇒ 卡片只显示文件名 + 类型（不显示假大小）；
3. **媒体信息**：`MediaProbe`（插座④）给时长与封面，返回 null ⇒ 卡片退到"紧凑/标准卡"档。

**视频封面怎么做（用户 2026-12-07 拍板："不内嵌播放，但封面缩略图还是要做"）**：

`MediaProbe` 内部按可用性依次尝试，**任一成功即返回**，全失败返回 null：

| 顺序 | 来源 | 说明 |
| --- | --- | --- |
| ① | **同目录同名图** | `a.mp4` 旁边有 `a.jpg` / `a.png` / `a.webp` / `a.poster.jpg` ⇒ 直接用它。零成本、离线可用，是内容型仓库最常见的情况 |
| ② | **视频容器内嵌封面** | mp4 的 `moov/udta/meta/ilst/covr`、mkv 的 attachment ⇒ 纯 Dart 从文件头尾读（只需读有限字节，不需要解码） |
| ③ | **核心侧抽帧**（v2，本期不做） | 需 ffmpeg 或平台解码器 ⇒ 单独拍板；`MediaProbe` 留这个实现位，调用方零改动 |

**音频时长**同样在 `MediaProbe`：mp3（`Xing`/`VBRI` 或 CBR 估算 + ID3v2 跳过）、wav（`fmt ` + `data` 长度）、
flac（`STREAMINFO`）、m4a（`moov/mvhd`）、ogg（末页 granule）。全是**读头部有限字节 + 纯算术**，
不引包、不解码。读不到 ⇒ null（卡片不显示时长，而不是显示 `00:00`）。

> 为什么先做①而不是③：封面这件事 80% 的场景是"视频旁边就有封面图"或"容器内嵌了封面"，
> 这两条都可以纯 Dart 做到且零依赖；抽帧是最后 20% 的成本（解码器），单独排期更诚实。

### 3. B3｜自研懒渲染

- 渲染入口从 `Column(buildMdBlocks(...))` 改成可选的**块级窗口**：按 `MdMetrics.structureKey`
  做块级缓存键（同一段文本不重解析），只对**可见块 + 前后各 2 块**建 widget；
- 超大文档（> 64 KB）**先按顶层块切窗**，块内再按行窗口（与中栏展开窗口同款思路：
  固定高度内滚窗口，[lib/README.md](../../../plugins/tree.ui.default/lib/README.md) 不变量 37），
  避免一屏几百个块同时进 render 树；
- 与插座⑤合流：懒渲染是"块渲染器之外的**布局策略**"（`MdLayout` 抽象，两种实现：
  `ColumnLayout` 今天的行为 / `WindowedLayout`），`MarkdownText` 只多一个 `layout:` 参数 ——
  这样"要不要懒"是**选一个实现**，不是在新老代码之间加 if；
- 红线（沿用 [message-render-plan.md](../message-render-plan.md) §4.3）：**不许在 build 里跑全文解析**、
  不许新增 `SelectableText`、行高必须可预测（`MdMetrics` 与实测 ≤2px）。

### 4. B10｜折叠标记（用户 2026-12-07 拍板：**标记后可跟同行标题**）

语法：

```
<|TreeFoldStart|> 这里可以写标题（可省略）
  被折叠的内容（任意 markdown 块，可再嵌套 TreeFold 标记）
<|/TreeFoldEnd|>
```

- **标题取标记后的同行剩余文本**（用户拍板："后面同行带标题"）；空 ⇒ 标题显示"展开详情"，
  且**不留空**（空标题时行首直接显示折叠箭头 + 块数）；
- 标记必须**行首**（前导空白允许）；`TreeFoldEnd` 之后同行内容**忽略并原样保留到块尾**（不吞内容）；
- 嵌套层数不限，但**只渲染 3 层缩进**（更深的层用同一缩进，靠左线长度区分），与文件树同档；
- 未配对 / 顺序错误 ⇒ **整段按普通段落显示**（宁可显示原文，不吞内容），并在块尾给一条一行灰字
  "折标记未配对"（只读提示，不阻断）；
- 展开态进 `RowExpandStore`（[row_metrics.dart](../../../plugins/tree.ui.default/lib/ui/metrics/row_metrics.dart)，
  与中栏折叠组同一份），key = `structureKey + 块路径`（依赖 S2 的源码区间）；
- 默认**展开**（可折叠内容多半是模型想让人看的重点），`MdStyles` 里给一个"超过 N 块默认收起"的档（D12=20）。

### 5. B4/B6｜流程图与 HTML（2026-12-13 用户拍板：HTML 改走 webview）

> **口径变更**：本册初稿（2026-12-07）写的是「HTML 不引 webview、白名单子集自绘」。
> 用户 2026-12-13 明确要求「引 webview」，并补充「正文裸 HTML 与 ```` ```html ```` 围栏
> 两者都要」。下面按**新口径**写；主索引的 D7′ 是权威记录。

- **流程图**：不引 mermaid（无 Dart 实现，引 JS 引擎 = 引一个运行时）。
  自研 `graph`/`flowchart` 的 `TD`/`TB`/`LR`/`RL` 子集：`A[文字] --> B`、
  `A -->|标签| B`、节点形状 `[]`（矩形）/ `()`（圆角）/ `{}`（菱形）；
  布局 = 最长路径分层（同层按原文顺序均分）+ 折线连接 + 节点文字自动折行；
  **不支持** subgraph / classDef / 时序图 / 类图 / 状态图 / 一行两个箭头 —— 遇到未知语法
  **整块退化成代码块**（原文可见）。超过 60 节点 / 层数 > 8 / 成环 ⇒ 同样退化
  （宁可不画，不画错）。实现：`graph_parse.dart`（解析，带记忆化）+ `graph_view.dart`
  （CustomPaint 自绘），零新依赖。
- **HTML**：**引 webview**（`webview_windows` 0.4.0，Edge WebView2 合成成 Flutter
  `Texture`，所以能和别的 widget 一起滚动、不会被覆盖）。
  输入来源**两条都要**：正文裸 HTML 块 + ```` ```html ```` 围栏。
  白名单子集：`p / br / hr / div / span / b / strong / i / em / u / s / del / code / pre /
  blockquote / ul / ol / li / h1~h6 / table / thead / tbody / tr / th / td / caption /
  img / a`；属性按标签白名单（`img` 只放 src/alt/width/height，`a` 只放 href 且**不保留**）。
  **白名单外 / 危险标签（script/style/iframe/object/embed/form/svg/video…）⇒ 整块退化成
  代码块**（不静默丢内容）。
  安全四层（因为**该包没有 JS 开关、也没有导航拦截 API**，不能只靠一层）：
  ① 白名单净化（`html_sanitize.dart`）；② 注入 CSP（`default-src 'none'`、
  `script-src 'none'`、object/frame/media/form-action 全 none，只放开 `img-src data: file:`）；
  ③ `permissionRequested` 恒 deny；④ `setPopupWindowPolicy(deny)`。
  另：不注册 JS channel、不放远程资源（远程 `img` 在净化阶段剥成 alt 文字）。
  **降级**：WebView2 运行时缺失 / 初始化失败 / 超时 ⇒ 就地换成代码块 + 一行原因，
  **绝不画空白框**。构建要求：webview 包需要 VS2022（C++23）。

### 6. B7/B8/B9｜渲染态编辑、交互按钮、全站替换

- **渲染态编辑（B8）**：靠 S2 的 `MdSourceSpan` 把块映射回原文区间；在**渲染块上双击**就地把该块切成编辑态
  （段落/标题/列表项：行内单行编辑；代码块：多行编辑；表格：单元格编辑），回车/失焦提交 →
  **只替换原文该区间** → 走既有 `saveFileContent(if_size)` 保存（**保存语义一字不改**）。
  不可编辑块（嵌入卡 / 媒体 / 流程图 / HTML）双击给一句原因，不静默无反应。
  **源码视图仍然保留**（R-D3 的两态不退场，渲染态编辑是**增量能力**，不是替代）。
- **交互按钮（B9）**：新增 `{{button:标签|action:动作}}`（行内）与 `{{button 独占一行|...}}`（块级）；
  动作白名单第一版：`send:<文本>`（填进中栏输入框，用户自己按发送）/ `open:<工作区路径>`（右栏打开）/
  `copy:<文本>`。**不做任意脚本、不做静默执行**——每个动作都可枚举、可测试。
- **全站替换（B7）**：只替换**内容面 6 处**（消息正文 / 思考详情 / md 预览 / 系统提示正文 / 附件卡 / 提问题面），
  UI 标签不进引擎。这就是 D6 的默认口径。

---

