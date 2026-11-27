# 消息渲染重写计划（纯文本 / 自研 Markdown / 自研 LaTeX）

> 用户 2026-11-26 提出。目标：**取消工具卡片与内容卡片**，中栏改成一套自研的
> "纯文本 + 轻交互"渲染；Markdown 与 LaTeX 都由本仓自研（不再走
> `flutter_markdown_plus`），并要求**跨行框选**可用。
>
> 本文件是执行依据。每期独立提交、独立出安装包真机验收（沿用 SCROLL-FIX 的 D4）。

## 1. 用户拍板（2026-11-26）

| # | 决定 |
| --- | --- |
| R-D1 | 工具行 = 「工具**标识** 工具名 关键内容 >」（对标现在的工具卡片，不是厂商品牌）；行首标识保留图标 + 中文短名 |
| R-D2 | **用户消息保留轻量底色**（与 agent 区分）；**代码块保留浅底 + 等宽**，只去掉「复制」按钮与卡片边框 |
| R-D3 | 自研 Markdown **先换中栏对话**（消息 / 思考 / 提问 / 系统提示）；**文件预览下一期**再换，届时才删 `flutter_markdown_plus` |
| R-D4 | LaTeX 首批：**上下标 + 希腊字母 + 分式 + 根号 + 求和/积分**；行内塞小字、块级单独一行；代码块内不渲染 |
| R-D5 | 折叠行文案沿用现有中文短名（读取 / 写入 / 编辑 / 运行命令 / 提问 …）；**思考不参与类别归并**，固定以 `思考×n` 追加在末尾 |
| R-D6 | 「系统提示」= 现有 `kind=notice`；「半途消息」= 工具组之间的 assistant 文本段（**不显示气泡**，只作时间线文本） |
| R-D7 | **视觉优先**：行内公式可以用 `WidgetSpan` 做上下标排版，接受它本身不可选 |
| R-D8 | 节奏沿用 SCROLL-FIX：M1 引擎/纯文本/折叠行 → M2 交互 → M3 LaTeX → M4 表格与链接，**每期一个安装包** |

## 2. 目标形态（用户给的样子）

折叠组收起：

```
运行命令×12 · 编辑×8 · 读取×3 · 思考×13 >
```

点开（向下展开、行尾 `>` 变 `V`，组员带一条竖线缩进）：

```
运行命令×12 · 编辑×8 · 读取×3 · 思考×13 V
│ read  docs/scroll-jitter-fix-plan.md >
│ bash  flutter test -r compact >
│ 思考 为什么探针要逐帧采样… >
```

完整时间线（用户示例的骨架）：

```
<用户输入>
│ 运行命令×12 · 编辑×8 · 读取×3 · 思考×13 >
│ <半途消息：assistant 文本段，无气泡>
│ 运行命令×12 · 编辑×8 · 读取×3 · 思考×13 >
│ 系统提示 V
│ │ <content>
│ 运行命令×22 · 编辑×18 · 读取×53 · 思考×113 >
│ 请回答 n 个问题 V
│ │ 1. <Q1 content> V
│ │ │ <Option A>
│ │ │ <Option B>
│ │ │ 输入：
│ │ 2. …
│ 运行命令×1 · 编辑×1 · 读取×3 · 思考×1 V
│ │ read  docs/…  >
│ <最终消息>
```

口径要点：
- 竖线 `│` 是**层级缩进**（视觉时间线），不是 markdown 引用；只画在当前层的左侧；
- 每行行尾 `>` = 可点开（进右栏详情），`V` = 已展开（就地摊开子项）；
- 悬停整行高亮（`hoverColor`），不加底色块、不加边框。

## 3. 现状与要改的文件

| 文件 | 现在 | 改造 |
| --- | --- | --- |
| `lib/ui/widgets/message_cards.dart`(917) | `_MessageBubble`（卡片底 + 揭示时钟）+ `_AgentTurnHeader` + `_AskQuestionCard` | 去卡片底；正文换自研 markdown；揭示时钟保留 |
| `lib/ui/widgets/tool_call_card.dart`(1195) | 一行式 `ToolCallCard` + `ToolStyle` + 右侧 `ToolDetail` | 行渲染改纯文本口径；`ToolDetail`（右栏）**行为不变** |
| `lib/ui/widgets/thinking_card.dart`(304) | 一行式 `ThinkingCard` + `ThinkingDetail`（分块定居） | 行渲染改纯文本；`ThinkingDetail` 换自研 markdown（分块定居逻辑保留） |
| `lib/ui/widgets/collapsed_run_row.dart`(98) | 「折叠 n 次工具调用（…），点击展开 ›」 | 改成 `运行命令×12 · 编辑×8 · 读取×3 · 思考×13 >` |
| `lib/ui/widgets/message_list.dart`(1281) | `_buildItem` 按 kind 分派 + 折叠组 run 计算 | 分派改成"时间线行"；组内行加竖线缩进 |
| `lib/ui/widgets/markdown_view.dart`(561) | `flutter_markdown_plus` + 路径语法 + 代码块卡 | **新增自研引擎**；本文件先给中栏用（M1），文件预览暂留旧实现（M4 后删） |
| `lib/ui/widgets/hook_notice_card.dart` | 通知卡 | 改「系统提示 V」可折叠块 |
| 新增 `lib/ui/text/` | — | 自研引擎：block/inline 解析、RichText 渲染、LaTeX（M3） |

依赖：`flutter_markdown_plus` / `markdown` 在 M4 之后才能从 `pubspec.yaml` 删。

## 4. 自研 Markdown 引擎（M1）

### 4.1 结构

```
lib/ui/text/markdown/
  ast.dart        // MdDocument / MdBlock / MdInline（不可变、可 == 比较，便于 memo）
  block_parser.dart // 行扫描 → 块序列；主题无关、纯函数、可单测
  inline_parser.dart// 行内 → 内联序列（`code`、**strong**、*em*、~~del~~、[text](href)、$latex$）
  render.dart     // MdBlock → Widget（Text.rich / Table / 代码块）
  styles.dart     // 每份 ThemeData 一套样式（沿用 markdown_view.dart 的 Expando 缓存口径）
```

### 4.2 首批块（用户点名的 9 项）

| # | 语法 | M1 | 说明 |
| --- | --- | --- | --- |
| 1 | ` ``` ` 围栏代码块 | ✅ | 等宽 + 浅底 + 语言标签，**无复制按钮**（R-D2） |
| 2 | `` ` `` 行内代码 | ✅ | `TextSpan` + 浅底（可选中） |
| 3 | 行首 `>` 引用 | ✅ | 左侧一条竖线 + 弱化色 |
| 4 | `#`~`######` 标题 | ✅ | 六级字号阶梯，上间距收一档 |
| 5 | `-` / `*` 无序列表 | ✅ | 支持一层缩进嵌套（最多 2 层） |
| 6 | `1.` 有序列表 | ✅ | 序号按块重算 |
| 7 | `---` 分隔线 | ✅ | 1px `outlineVariant` |
| 8 | `[](file_path)` 链接 | **M4** | M1 先按普通文本 + 弱色显示，不点击 |
| 9 | 表格 | **M4** | M1 按段落原样显示（管道符保留） |

额外（不在 9 项里、但模型输出天天用，M1 一并做）：`**strong**`、`*em*`、
`~~del~~`、`![alt](src)`（M1 只显示 alt 文本，不加载图片——媒体插入本期不做）。

### 4.3 红线（渲染层）

1. **不许在 `build` 里跑全文正则**：解析结果按 `(text, 主题键)` 记忆（`Expando` /
   `TextEditingDiff` 式增量），`message_list` 每帧重建不能变成每帧全文解析；
2. **不许新增 `SelectableText`**：跨行框选靠外层 `SelectionArea`，每个块都用
   `Text.rich`（`TextSpan`）参与同一棵选择树；行内公式允许 `WidgetSpan`（R-D7）；
3. **不许引入第三方渲染依赖**（不含 `flutter_markdown_plus`、`flutter_math_fork`）；
4. 代码块/表格横向滚动用 `SingleChildScrollView` + `Scrollbar`，**不挂原生滚动条**；
5. 行高必须是**可预测的**：同一段文本在不同帧解析出的块数、行数一致（滚动计划的
   探针与补白都依赖它，见 §6）。

### 4.4 性能口径（沿用现有两条经验）

- 巨型 thinking（10 万+ 字）：保留 `ThinkingDetail` 的 **6000 字定居分块**，块内解析
  只在尾块发生；
- 流式正文：`contentVersion` 增量只重建本行；解析按"已定居前缀 + 尾块"两段做，
  不对全文重解析。

## 5. 分期与验收

| 期 | 内容 | 验收 | 出包 |
| --- | --- | --- | --- |
| **M1** | 自研引擎（§4）+ 中栏纯文本化（agent 消息无卡片底、用户消息轻底）+ 工具/思考行纯文本口径 + 折叠行新文案 | `flutter analyze` 0 + 全量绿 + 新增 `test/markdown_parse_test.dart`（块/行内各 1 条 TC）+ `test/message_render_test.dart`（无 `Card`/`Container` 底色断言、折叠行文案、竖线缩进） | ✅ |
| **M1.1** | M1 真机验收修订：纯文本行统一（撤卡片壳）、「复制」按钮全撤、「系统提示」去卡片壳、**内部计算标尺 `MdMetrics`** | 新增 `test/markdown_metrics_test.dart`：结构指纹与宽度无关/同文本恒等；预排高度 vs 实测误差 ≤ 0.5px（段落/标题/代码/有序/无序/引用/分隔线） | ✅ |
| **M2** | 交互：折叠组展开树形（`V` / `│` 缩进）、系统提示折叠块、提问块嵌套（题 → 选项）、半途消息无气泡 | `test/message_render_interaction_test.dart`（展开零位移、层级缩进、点击右栏详情不变） | ✅ |
| **M3** | 自研 LaTeX：`$…$` 行内、`$$…$$` 块级；上下标 / 希腊字母 / 分式 / 根号 / 求和积分 | `test/latex_parse_test.dart` + `test/latex_layout_test.dart`（AST 结构、行内不换行、块级居中、代码块内不渲染） | ✅ |
| **M4** | 表格渲染 + `[](path)` 可点链接 + 代码块语言标签着色；文件预览切到新引擎并删 `flutter_markdown_plus` | 表格 TC（对齐/表头底色/横向滚动）、链接 TC（工作区路径 → 右栏）、`pubspec` 删依赖后全量绿 | ✅ |

每期完成后**必须**跑一遍滚动门禁（`test/scroll_invariants_test.dart`）：行高与
块结构变化会直接改变补白/锚点，红一条就要在当期为它补 TC。

## 6. 与 SCROLL-FIX 的关系

- 行高变化 ⇒ `_measuredHeights` 缓存全部失效、补白重算：M1 落地后要重跑
  `scroll_invariants`（TC-SC-02/03/04 尤其敏感）；
- 渲染层**不许**再引入"帧后 setState 改布局"的写法（SCROLL-FIX 红线）；
- S3（底部补白一次算定）与本期独立：先做哪个都行，但同期内只动一类机制。

## 7. 已知风险

| 风险 | 处置 |
| --- | --- |
| 自研解析在长文本上比 `markdown` 包慢 | 解析结果记忆 + 定居分块；`test/markdown_parse_test.dart` 里放一条 200KB 文本的耗时基线（只记录不设门禁，口径同 TC-SC-16） |
| 表格/代码块的横向滚动与中栏纵向列表打架 | 横向滚动手势用 `SingleChildScrollView(scrollDirection: horizontal)`，不吃纵向；真机验收重点看 |
| `WidgetSpan` 破坏跨行框选（行内公式） | 已拍板视觉优先（R-D7）；选择行为退化写进本期"已知限制" |
| 移除卡片底后层级感丢失 | 用竖线 `│` + 间距 + 弱化色重建层级，M1 出包时必须真机看图 |

## 8. M1 实施笔记（2026-11-26 落地）

### 8.1 落地的文件

| 位置 | 内容 |
| --- | --- |
| 新增 `lib/ui/text/markdown/ast.dart` | 不可变语法树：`MdText` / `MdCodeSpan` / `MdStrong` / `MdEm` / `MdDel` / `MdLink` / `MdLatex` + `MdParagraph` / `MdHeading` / `MdCodeBlock` / `MdQuote` / `MdList` / `MdDivider`（`sealed`，渲染层靠穷举 switch 拿编译期保证） |
| 新增 `block_parser.dart` | 行扫描 → 块序列；`parseMarkdownMemo` 是渲染层唯入口，**按原文记忆 48 条**（`Map` 保插入序做 FIFO，长会话不会无限吃内存）；另有 `clearMarkdownMemo` / `markdownMemoSize` 供测试 |
| 新增 `inline_parser.dart` | `` `code` `` / `**strong**` / `*em*` / `~~del~~` / `[text](href)` / `![alt](src)` / `\*` 转义；**`_` 不做词内强调**（`file_name_x` 原样）、开闭标记不贴空白；`$…$` 刻意不解析（见 8.3） |
| 新增 `styles.dart` | 每份 `ThemeData` 一套 `MdStyles`（`Expando` 缓存，键含字号/行距/字重/颜色/紧凑）；引用块用 `onQuote` 换弱化色 |
| 新增 `render.dart` | `MarkdownText`（`SelectionArea` 可选）+ 块 → widget；单段纯文本走 `Text(data)`（省一层 span，`find.text` / 无障碍读到的仍是原文）；代码块 `_MdCodeBlockView`（浅底 + 等宽 + 语言标签 + 按语言着色，**无复制键、无描边**，横滚 `SingleChildScrollView + Scrollbar`） |
| `lib/ui/services/code_highlight.dart` | 新增公开 `codeLanguageForInfo()`（原 `markdown_view.dart` 的私有 `_languageForInfo` 收敛到这里，两处不再各抄一份别名表） |
| `lib/ui/widgets/message_cards.dart` | `_MessageBubble`：agent **去卡片底 / 描边 / 投影 / 内边距**（也不再嵌 `LayoutBuilder`），用户保留轻底色 + 收角、去描边；正文切 `MarkdownText`（用户消息也过一个引擎：粘贴的列表 / 代码排得开）；**流式期间仍走逐字揭示的纯文本**（不排 markdown）；消息级复制键（底部动作行）保留 |
| `lib/ui/widgets/collapsed_run_row.dart` | 新文案 `运行命令×12 · 编辑×8 · 读取×3 · 思考×13 >`：类别按条数降序取前 4（其余 `等×k`），**思考固定追加末尾**；行尾 `>` / `V`；不再有图标箭头 |
| `lib/ui/widgets/message_list.dart` | 展开组员加时间线竖线（`Container` 左边框 1px + 左 11 缩进 + 左 9 外边距），控制条本身不缩进 |
| `lib/ui/widgets/tool_call_card.dart` / `thinking_card.dart` | 行尾 `chevron_right` 图标 → `>` 文本（key：`tool-row-marker-<id>` / `thinking-row-marker-<id>`）；`ThinkingDetail` 换 `MarkdownText`（6000 字定居分块、围栏感知、主题变更重置全部保留） |
| `lib/ui/widgets/markdown_view.dart` | **一字未动**：文件预览在 M1 仍走它（R-D3），M4 切过来之后才删 `flutter_markdown_plus` |
| `lib/ui/widgets/message_panel.dart` | 一处**顺带修的丢内容 bug**：`_loadOlder` 的"保位自愈"（`resetAround` 重锚一页）原来只把"还在写"（`isStreaming` / `toolRunning`）的行接回窗口，**已经收尾但还没落库**的行（刚 `msg_end` / `tool_end` 的那两条）会被整窗作废抹掉。M1 的行高变化把这条路径踩了出来（`test/message_panel_inflight_resume_test` 直接红），修法 = 重锚前把"比这一页更新、这一页里没有"的行按原序接回末尾（不动任何滚动几何） |

### 8.2 与计划的偏差（三处，都是"提前 / 保留"而非缩水）

1. **组员竖线缩进提前到 M1**（原排 M2）：它只是纯视觉，和折叠行文案是一件事；展开 / 收起的锚点补偿一字未改。
2. **消息级复制键保留**：R-D2 去掉的是**代码块**的复制键；消息底部的"悬停才出现的复制"是纯文本时代仍需要的动作，仍在恒定占位的动作行里（不改高度）。
3. **`等×k` 兜底保留**：类别超过 4 类时仍合并计数——用户给的样例最多 4 类，长尾类别不挤掉行尾标记。

### 8.3 明确留给后续（写进 README 的已知限制）

- **`$…$` 公式不解析**（M3 一起做）：M1 若先吃掉 `$`，正文里的 `$HOME` / `$1` 会被吞掉美元符（命令与脚本里满地都是）。AST 里的 `MdLatex` 已留好位置。
- **链接 / 裸路径 M1 只给弱色、不接点击**（M4）：这是消息正文里唯一的**能力回退**——文件预览的路径点击不受影响（它仍走 `MarkdownView`）。H 期须把"工作区路径 → 右栏文件窗"补回来。
- 表格按段落原样显示（管道符保留），M4 才渲染。
- 行内公式将来用 `WidgetSpan` 排版时，那一段不可被框选（R-D7 已拍板视觉优先）。

### 8.4 验证

- `flutter analyze`：只剩既有 warning（`test/ui_state_test.dart:97` `unused_element_parameter`，与本期无关）。
- 新增 `test/markdown_parse_test.dart`（块 / 行内 / 记忆化 / 200KB 耗时基线：204,848 字 → 9,912 块 103ms，只记录不设门禁）。
- 新增 `test/message_render_test.dart`（无卡片底 / 用户轻底无描边 / 折叠行文案与 `>`→`V` / 纯思考组 / 竖线缩进 / 代码块无复制键）。
- 受影响并改写的既有用例：`message_stream_style_test`、`message_copy_action_test`、`message_collapse_test`、`thinking_window_test`、`tool_row_detail_test`、`main_page_sidebar_width_test`。
- 全量 `flutter test`（`-j 1` 串行）：**1097 项，1096 绿 + 1 条既有 flake**
  （`production_normalize_page_test` 的 `HttpException: Connection closed`，重跑即绿，
  与本期无关——work-log 11-25 已记过同一症状）；**滚动门禁 `scroll_invariants_test` 仍是基线
  红 12 / 绿 5**（行高变化未新增红，仍红的是 S2~S6 的靶子）。

## 9. M1.1 验收修订（2026-11-27）

真机验收 M1 时用户指出两处"还是卡片时代的样子"：**工具调用仍是卡片式**、**消息底部仍有「复制」按钮**；
同时点明自研渲染的真正目的——**给滚动层一把内部计算标尺**（`docs/scroll-jitter-fix-plan.md`
反复出现的"帧后猜位置"，根子就是上层只有"渲染完再量"这一条路）。据此修订：

1. **纯文本行统一成 `TimelineRow`**（新增 `lib/ui/widgets/timeline_row.dart`）：工具行 / 思考行 /
   折叠控制条共用。常态无底色、无描边、无圆角、**无横向内边距**；悬停与选中只是整行一层薄涂
   （目标形态原话："悬停整行高亮"）；行高恒定（只有颜色 120ms 过渡，hover 进出不改高度）。
   `Material + InkWell` 的卡片壳从这两行里整体撤除。
2. **「复制」按钮全撤**：消息底部那条恒定 26px 的动作行删除，复制交给选区
   （`SelectionArea` + Ctrl+C / 右键系统菜单）；代码块（M1 已撤）与系统提示块的复制键一并撤除。
   `test/message_copy_action_test.dart` 随功能一起删除，改为在 `message_render_test` /
   `message_selection_test` 里正面钉住"hover 也不出现复制键 + 框选仍可复制"。
3. **系统提示块去卡片壳**：`HookNoticeCard` 的 surface 底 + 描边 + 圆角撤掉，只留状态头 + 可展开正文
   （完整的「系统提示 V」形态仍属 M2）。
4. **内部计算标尺 `MdMetrics`**（新增 `lib/ui/text/markdown/metrics.dart`）：
   - `structureKey`：块数 + 每块类型/硬行数/字符数，**与宽度、主题无关** ⇒ 同一段文本恒等，
     可以直接当行高缓存的键（文本一变就换键，不会拿旧高度套新内容）；
   - `measureHeight(width, styles)`：用 `TextPainter` **预排**（只算不画）算出该宽度下的正文高度，
     结果按 `(指纹, 宽度, 样式键)` 缓存；
   - **与渲染同源**：块间距 / 标题间距 / 引用内边距 / 代码块内边距 / 列表缩进全部取自 `MdStyles`
     的同一份常量（为此把 4 个间距常量从渲染层搬进 `MdStyles`），标尺不会跟实测漂；
   - 实测一致性（`test/markdown_metrics_test.dart`）：段落 / 标题 / 代码块 / 无序 / 有序 / 引用 /
     分隔线 / 多段落，**预排 vs 实测误差 ≤ 0.5px**（代码块 0.5px，其余 0）；
   - **消费点（下一期）**：S3 把 `_bottomFill` 改成布局期一次算定（拿 `measureHeight` 算内容高）；
     S7 用 `structureKey` 做行高缓存 + 增量渲染。本期只提供能力、不改滚动机制（同期只动一类机制）。
5. **顺带修掉一个真 bug**：有序列表的标记列只有 26px，`1.` 这类标记会折成两行 ⇒ 整行被撑高一倍
   （实测 44px 而不是 22px），标尺也跟着算错。改 `maxLines: 1, softWrap: false`。

## 10. M2 折叠形态 + 全套标尺（2026-11-27 落地）

### 10.1 提问块与系统提示的折叠形态

| 行 | 形态（用户 §2 目标） | 实现要点 |
| --- | --- | --- |
| 系统提示（`kind=notice`） | `系统提示 · 后台任务已完成（退出码 0） V` → 子块 `│ 命令 / │ <等宽正文> / │ 日志尾部 / │ <日志尾巴> / │ task_id / 日志` | 头是纯文本行（`TimelineRow`，整行可点）；子内容挂 `TimelineIndent`；等宽块保留浅底、去边框去复制键；认不出 hook 形态时退化成「系统提示 + 原文」（展开可见） |
| 提问块（`ask_user_question`） | `请回答 2 个问题 V` → `│ 1. 题面 V` → `│ │ ○ 选项 / ● 选项 / 输入：` | 头可折（**未作答默认展开**、提交后自动收起成一行）；题级也可折；选项是纯文本行（`○`/`●`，不再是按钮卡片）；输入行 `输入：` + 无边框输入框（单问带回车/发送）；多问底部仍是「提交全部回答」+ 未答计数 |

**共享展开态** `RowExpandStore`（`lib/ui/metrics/row_metrics.dart`）：可折叠行的展开/收起原来藏在
各自 `State` 里，标尺读不到就只能瞎猜（实测后果：预测偏小 ⇒ 补白偏大 ⇒ 内容被顶出视口）。
现在展开态放在进程内单例里（`ChangeNotifier`），组件与标尺读同一份；组件各自包一层
`ListenableBuilder`，独立使用时也能自绘。

### 10.2 全套行高标尺

- `RowStyle`（`lib/ui/metrics/row_metrics.dart`）：**唯一一份**排版常量——工具行 / 思考行 /
  折叠控制条 / 系统提示 / 提问块的字号、行高、内边距、行间留白全在这里；widget 与标尺都引用它。
  为了让标尺算得准，行内文字显式给 `height`（不给就由字体度量决定，差 1~2px）。
- `RowMetrics`：按行类型给高度（`text` / `user` / `tool` / `thinking` / `notice` / `ask` /
  `collapseRun`）+ 每类行的行间留白（`gapOf`，`message_list` 的 `Padding(bottom:)` 同源）。
  正文类走 `MdMetrics.measureHeight`（TextPainter 预排）；单行类精确；展开子块按公式。
- 一致性测试 `test/message_metrics_test.dart`：工具行 / 思考行 / 折叠条 / 系统提示（收起）/
  agent 正文，**标尺 vs 实测 ≤2px**；行间距与列表同源。

### 10.3 中栏滚动修复（S3）：第一刀回退、第二刀成立

**第一刀（同日早些时候，已回退）**：补白从"缩外框 + 帧后测量"改成"落在 `ListView.padding` +
布局期按标尺算定"。视口恒定成立，但**展开态预测偏小**（提问块预测约 150、实际约 200），补白算大 ⇒
反向列表把内容上顶：选项按钮落到 `y=-27`（点不到）、折叠密集会话最旧一组控制条被挤出视口。

**根因（用户 2026-11-27 追问"为什么预测偏小"）**：不是文本不可预测，而是行内**非文本控件**在猜——
`TextField` 的自然高度由 Material 的 `visualDensity` / `contentPadding` 决定（拍 30、实际 40+）、
`FilledButton` 由 `minimumSize` / `tapTargetSize` 决定（拍 46、实际约 52），另有若干 `Text` 没给显式
`height`（每行差 1~2px）。

**第二刀（成立）**：
1. **把非文本尺寸钉成常量、让渲染服从标尺**：`RowStyle` 补齐 `metaHeight` / `inputRowHeight` /
   `submitButtonHeight` / `blockGap` / `labelGap` / `tailMaxHeight` / `dotFontSize`…；输入行包
   `SizedBox(height: inputRowHeight)` + `contentPadding` 归零，提交按钮
   `styleFrom(minimumSize: Size(0, submitButtonHeight), tapTargetSize: shrinkWrap)`；头 / 题面 / 答案 /
   圆点 / 标记全部显式 `height`；
2. **标尺公式逐块对齐**：系统提示按「命令块 + 日志尾部（`--- 日志尾部 ---` 之后的行数）+ meta 行」，
   提问块按「题行（`max(题面, 标记)`）+ 选项行 + 输入行 + 提交行」；
3. **校准台** `test/message_metrics_test.dart` 扩到 6 类行、含展开/收起与已作答态，**全部 ≤1px**；
4. 补白重新改成布局期算定（`_bottomFillFor`，已测行优先）；顺带修两处**重复计数**：
   实测高度里已含行间留白（预算时减掉）、用户消息的"身份条"属于该行的 `Column`（只对未实测行补）。

**验收**：`scroll_invariants` 的 **TC-SC-02（贴底≈一屏插卡：视口恒定、锚点单调）转绿**，按门禁口径
从 `kScrollKnownRed` 删除（基线红 11 → 10）；`message_collapse_test` 的「内容不足一屏」用例改成锁
"内容贴顶 + 外框满高 + 不可滚"（旧断言锁的是"外框变矮"这一旧机制）。

**剩余**：S4（目标制滚动推进器）、S5（跟随 token 化）、S6（窗口填充按像素）仍未动；`Column ↔ ListView`
模式切换不再是必需项（补白已在布局期算定且锚点单调），可作为 S4 之后的可选优化。

## 11. M3 LaTeX + M4 表格/链接（2026-11-27 落地）

### 11.1 LaTeX（M3）

新增 `lib/ui/text/latex/`（三个文件，全部纯 Widget 排版，**不引第三方公式库**）：

| 文件 | 内容 |
| --- | --- |
| `latex_ast.dart` | 不可变 AST：文本 / 上标 / 下标 / 上下标 / 分式 / 根号 / 求和 / 积分 / 分组 / 未知命令（原样保留） |
| `latex_parser.dart` | `LatexNode? parseLatex(String source)`：单遍解析，**解析不了返回 null**（调用方按原文显示），括号不配对不抛 |
| `latex_view.dart` | `LatexView({source, style, display})`：上下标用 `Transform/Padding` 小字、分式用上下两块 + 1px 横线、根号用 `√` + 上划线、求和/积分用 `∑`/`∫` + 上下极限小字；所有内部 `Text` 显式 `height`（行内不撑行高） |

接线（`render.dart`）：行内 `$…$` → `WidgetSpan(LatexView)`；块级 `$$…$$` → 独占一行居中；
**代码块内不解析**。行内解析器对 `$` 有防误判（`$HOME` / `$1` 保持字面量）。

### 11.2 表格 + 可点链接（M4）

- `ast.dart` 新增 `MdTable` / `MdTableCell`（含对齐、表头标记）；
- `block_parser.dart` 识别 GitHub 表格（`| a | b |` + `|---|:---:|` 分隔行 + 数据行），列数取表头；
- `render.dart` 用 `Table` 铺（不自拼 `Row/Column`：对齐、跨行、横向滚动下的列宽都由 `Table` 承担，
  自拼要重写一套），表头浅底 + `outlineVariant` 1px 边框，整表 `SingleChildScrollView(horizontal)` + `Scrollbar`；
  单元格内容走行内解析（`**粗**`、`` `code` `` 在单元格里生效）；
- `[](path)` 可点：`TapGestureRecognizer`（span 级）→ `FileOpenRequest`（工作区路径 → 右栏文件窗），
  http(s) 链接不抢行为；**不新增 `SelectableText`**、不用 `WidgetSpan` 包按钮（保住跨行框选）；
- `MdMetrics` 覆盖表格块（结构指纹 + 高度预排），中栏补白预算不会因为表格算错。

### 11.3 验证

- 新增 `test/latex_parse_test.dart`（AST 结构 / 未知命令降级 / 括号不配对）、
  `test/latex_layout_test.dart`（行内不撑高、上下标更小、块级居中、`x^{n+1}` 比 `x^{n}` 宽）、
  `test/latex_inline_test.dart`（`$…$` 产出 inline、`$$…$$` 产出块级、代码块内不解析、`$HOME` 不误判）、
  `test/markdown_table_test.dart`（解析 / 对齐 / 表头底色 / 横向滚动 / 单元格行内样式 / 标尺 vs 实测 ≤2px）、
  `test/markdown_link_test.dart`（点击 → `FileOpenRequest`、http 不触发）；
- M3/M4 相关 101 项全绿；`flutter analyze` 只剩既有 warning；全量门禁见 §12。


