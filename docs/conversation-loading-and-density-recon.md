# 侦查：对话页三症状——上翻到顶卡住 / 折叠组全量加载 / 工具行密度

> 状态：**只侦查、不修改**（2026-12-02）。范围：默认 UI 插件中栏对话页
> `plugins/tree.ui.default`（`message_list.dart` / `message_feed.dart` /
> `message_panel.dart` / `collapsed_run_row.dart` / `tool_call_card.dart` /
> `thinking_card.dart` / `row_metrics.dart` / `scroll_driver.dart`）。
>
> 用户报的三条（2026-12-02 语义修正后）：
> 1. 往上翻时**不是一次滚动的卡顿，而是滚到某个高度后彻底滚不动**：直接卡在"顶"，
>    但距离真实顶端还有一段距离；关键观察：**每次最顶上都是一组折叠的工具调用**。
>    以前查到过一处算错，改正后仍未消失。
> 2. 详情早已懒加载；这里说的是**折叠工具行的显示数据**也应懒加载——折叠态只需要摘要，
>    没必要把组员显示行全部拉进内存；展开时再加载，即使慢一点也可以接受。
> 3. **展开后太密**（不是折叠态）：展开一组工具后，每行只有约 25px，一屏几十条，读起来像一堵墙；
>    卡片本身就是错的，应改成纯文本高亮（而不是卡片高亮），行间留白更大。
>
> 本文给出**代码事实 + 两条可复现探针**，并把三条症状收束到同一条结构性问题：
> **折叠组只是"渲染时把成员画成零高度"，列表仍然按原始消息条数构建/补页/裁剪。**
> 修复 spec：[`fix-conversation-loading-and-density/spec.md`](../.trae/specs/fix-conversation-loading-and-density/spec.md)；
> 修复取舍见 §5，验收用例见 §6；本轮零代码改动。

---

## 0. 结论速览

| # | 症状 | 直接原因 | 证据 | 等级 |
| --- | --- | --- | --- | --- |
| 1 | **滚到假顶端后彻底滚不动** | 最旧端正好落在长折叠组内部时：① 组员全是零高度，补页只把控制条往更旧挪，**可视高度不增加**；② 像素预取因此每帧都判定"余量不足"而连锁补页；③ 列表的 `maxScrollExtent` 就停在控制条这一格，用户看到"卡顶"，但真实更旧消息还在后面 | 探针 B：无用户输入 20 帧内 `onNeedOlder` 被调用 **94 次**、窗口从 210 行涨到 **5004 行**、`pixels/max` 始终卡在 **72/72**；探针 A：500 个折叠工具 → `visible()` 命中 500 次、`CollapsedRunRow` 只有 1 条、首次布局 **517ms**（debug） | P1 |
| 2 | **折叠组的显示数据被一次性拉进内存** | 详情（参数/结果全文）确实是懒加载；但**显示行**（`ChatMessage` + `preview`）仍按原始行数进窗口，折叠组也不例外；预取按像素、裁剪按行数、`kMessageFeedMaxRows=2000` **没有任何代码执行** ⇒ 窗口可无上限增长 | 探针 B：无用户输入 20 帧内补页 **94 次**、窗口从 210 行涨到 **5004 行**；探针 A：500 个零高度组员全被构建 | P1 |
| 3 | **展开后太密**（不是折叠态） | 展开一个组后，每个成员都是一条约 **25px** 的行，一屏几十条；代码层**已经是纯文本行**（无卡片壳），但行距/行高常量太紧，展开后像一堵墙 | [timeline_row.dart](../plugins/tree.ui.default/lib/ui/widgets/timeline_row.dart#L97-L121)、[tool_call_card.dart](../plugins/tree.ui.default/lib/ui/widgets/tool_call_card.dart#L49-L136)、[row_metrics.dart](../plugins/tree.ui.default/lib/ui/metrics/row_metrics.dart#L33-L104) | P2（视觉/密度） |

另有两处会放大症状 1 的次级缺陷：

- **滚轮输入丢量**：`ScrollDriver` 在"单帧封顶还没追上目标"时把 `t >= 1` 当成完成，直接清掉目标；
  现有真机会话用例实测 10 格滚轮在 0.3 / 0.8 / 1.5 阻尼下走 **71.4 / 140 / 247.5px**，
  而按 `24 × factor × 10` 应为 **72 / 192 / 360px**（0.8 少 27%、1.5 少 31%）。
- **展开组的高度账本多算一条控制条**：组尾那一格实测高度已含控制条，`_predictContentHeight`
  又按普通组员算一次再加控制条；展开组越多，`maxScrollExtent` 越大（每组建模多 ~25px）。

---

## 1. 统一根因：折叠组不是列表单元

### 1.1 代码事实

`MessageList` 的 `itemCount = trailingCards + feed.rows.length + 1`（
[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L425-L427)），
折叠组**没有**在数据或 delegate 层被合并。`_buildItem` 对折叠组里非组尾的成员直接返回
`SizedBox.shrink()`：

```dart
// message_list.dart:1611-1613
if (run != null && run.collapsed && local != run.tail) {
  return const SizedBox.shrink();
}
```

这看起来"只画一行"，但 `ListView.builder` 的 Sliver 必须**逐个构建子项**才能知道它的高度；
零高度子项不会推进 `scrollOffset`，于是 Sliver 会继续构建下一个，直到遇到有高度的行。
结果就是：**一个折叠组里有 N 条工具/思考，列表就要构建 N 个子项**（其中 N-1 个是空盒子）。

### 1.2 探针 A（临时 widget 测试，跑完已删除）

构造：`10 条文本 + 500 条已完成工具`（新的 500 条工具在同一折叠组内，组尾在最旧端）。
在 `MessageList.visible` 回调里记录每个被 `_buildItem` 问到的 id，首帧输出：

```
[PROBE-A] 首次布局 517ms，itemCount=518，visible() 命中 tool=500，CollapsedRunRow=1
```

结论：

- 屏幕上**只画了 1 条** `CollapsedRunRow`；
- 但列表**构建了全部 500 个工具行**；
- debug 下首帧 517ms；真实会话里长工具段动辄几百到上千条，按线性外推是秒级；
- 这不是"数据在内存里"那么简单，而是**每帧/每次 revision 变化都会重新走一遍**：
  `didUpdateWidget` 在 `revision` 或 `working` 变化时 `_runCache.clear()`（
  [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L456-L461)），
  补页每成功一页都会 `_scrollRevision++`（
  [message_panel.dart](../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart#L1373-L1375)），
  于是**每补一页就重走一遍整段折叠组**。

### 1.3 运行期还有 O(N) 的组检测

每构建一个成员，`_buildItem` 都会调 `_runAt(local)`（
[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1602-L1605)）。
`_runAt` 首次未命中时走 `_computeRunAt` → `_runSpanAt`，从当前行**向组首/组尾扫完整段**
（[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1081-L1162)）。
组内每个局部下标都要算一次，尽管 `_runCache` 会缓存，但 `revision` 一变就整片作废。
`_isExpandedRun` 还调用 `MessageFeed.indexOfId`，而它是 `_rows.indexOf(row)` 的**线性查找**
（[message_feed.dart](../plugins/tree.ui.default/lib/ui/services/message_feed.dart#L348-L353)）。

> 这一条不是主因（主因是零高度子项的构建/布局），但它把"进入长组"的代价从
> O(N) 放大到 O(N) × 每次 revision，进一步放大卡顿。

---

## 2. 问题 1：滚到"假顶端"后彻底滚不动

> 用户的关键观察：**每次最顶上都是一组折叠的工具调用**；
> 卡住的位置不是真实顶端，真实更旧消息还在后面。这正好是下面这条链的签名。

### 2.1 组合链

```
用户向上滚（反向列表 pixels 增大）
  → 最旧端正好落在长折叠组内部（组员从窗口外继续延伸）
  → 像素预取判定"更旧侧可滚余量 < 1.5 屏"（组员零高度，只剩一条控制条）
  → 补一页 51 条，全是同一组的组员 → 控制条往更旧挪一格，可视高度不增加
  → pixels 已经等于旧的 maxScrollExtent（列表认为到顶了）
  → 列表重建、_runCache 清空 → 再次全量构建这段组员（N 个空盒子）
  → 预取再次判定余量不足 → 再补一页……
  → 用户看到：画面停在同一条折叠组控制条上，滚轮再也推不动；
    真实更旧消息还在后面，但 maxScrollExtent 已经不再增长
```

注意：这里不是"滚一次卡一下"，而是**位置被锁死**。每补一页，`maxScrollExtent` 不变，
`pixels` 也不变；用户继续滚，只会在同一个像素位置打转。探针 B 的 `pixels/max=72/72`
就是这个锁死状态。

### 2.2 探针 B（临时 widget 测试，跑完已删除）

构造：窗口 210 行（10 条文本 + 200 条工具，同一折叠组），服务端 `total=5000`；
`onNeedOlder` 每次成功追加 51 条**同一组的**工具，并 `bump()` 一次 revision。
先把视口 `jumpTo(maxScrollExtent)`，之后**不再有任何用户输入**，只推 20 帧：

```
[PROBE-B] 无输入 20 帧内 onNeedOlder 被调用 94 次，窗口行数=5004，
          oldest=-4，pixels=72.0/max=72.0
```

结论：

- **20 帧内补了 94 页**（约 4.7 页/帧），窗口从 210 涨到 5004 行；
- `pixels` / `maxScrollExtent` 始终是 **72/72**——用户上翻到的位置**一点没动**；
- 组员全是零高度，补页只是把控制条往更旧的方向挪，可视内容不变；
- 如果服务端还有更多页，它会继续补，直到历史耗尽。这就是用户说的"彻底滚不动"；
- 探针里 `oldest` 走到负数是模拟器没有在 0 处停（真实核心 `has_more: start > 0` 会停）；
  关键是**无输入时的连锁补页 + 假顶端锁死**已经成立。

> 与用户观察对齐：锁死时视口最上方就是那条 `运行命令×N · 编辑×M · 思考×K` 控制条；
> 它下面的组员全都是零高度，所以列表没有"可继续滚"的像素；而更旧的消息在服务端还有，
> 只是每次补页都变成同一组的新组员，永远不产生高度。这就是"卡顶但离真实顶端还有距离"。

### 2.3 为什么预取会一直触发

预取判据是**像素**（更旧侧剩余可滚高度 < `kOlderPrefetchScreens` = 1.5 屏，
[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L774-L789)），
而 `_predictOlderRemainder` 对折叠组只计一条控制条（
[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L732-L768)）。
当组员从窗口外继续延伸时，每补一页只有"控制条位置变旧"，像素余量**不增加** ⇒
下一帧仍然满足"余量不足" ⇒ 再次请求。

同时裁剪是**按行数**的：

```dart
// message_panel.dart:1467
int keepGlobal = _visibleOldest - kMessageWindowRadius;   // 51 行
```

而 `_visibleOldest` 在长折叠组里就是当前可见的控制条所在全局下标，也就是窗口最旧端；
于是 `keepGlobal` 比窗口最旧端还老 51 行，`keepRows` 永远大于窗口行数 ⇒
**`trimOlder` 一行都裁不掉**（
[message_panel.dart](../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart#L1462-L1480)）。
`kMessageFeedMaxRows = 2000` 只在常量注释和 README 里出现，**没有任何执行点**
（[message_feed.dart](../plugins/tree.ui.default/lib/ui/services/message_feed.dart#L193-L197)、
[README.md](../plugins/tree.ui.default/lib/README.md#L421-L423)）。

**别忽略右侧滑块的口径矛盾**：滑块是按**全局下标**算几何的，不读 `maxScrollExtent`
（[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1555-L1565)）。
假顶端时 `feed` 里仍有更旧的 global index（> 0），所以拇指会显示"上面还有很多"；
但像素已经到 `maxScrollExtent`，滚轮推不动。用户 2026-11-28 截图的描述
"拇指显示还有很多，也确实离地很远，但向下滚滚不动了"正是这个矛盾的直接表现。
它不是另一个 bug，而是同一个"全局下标 ≠ 可视高度"的两种读数。

### 2.4 滚轮输入丢量（放大"滚不动"）

`ScrollDriver._onTick`：

```dart
// scroll_driver.dart:154-182
final double t = total <= 0 ? 1 : (elapsed.inMicroseconds / 1e6) / total;
...
if ((next - pos.pixels).abs() > allowed) {
  next = pos.pixels + allowed * (next - pos.pixels).sign;
}
final bool done = t >= 1 || (target - next).abs() < 0.5;
...
if (done) { _target = null; _ticker.stop(); ... }
```

问题在于：`t >= 1` 只说明"这一程的计划时长到了"，不说明"已经到达目标"。
如果这一帧被 `_maxStep`（默认 8px，自适应最多 48px）封顶，`next` 仍落后于 `target`，
但 `done` 已为真 ⇒ **目标被清掉，剩余欠账直接丢失**。

现有 `real_session_soak_test.dart` 的实测数据已经露馅（同一轮复跑）：

| 阻尼 | 10 格理论位移 `24×factor×10` | 实测 | 差额 |
| --- | --- | --- | --- |
| 0.3 | 72px | 71.4px | −0.6（正常） |
| 0.8（默认） | 192px | 140.0px | **−52（−27%）** |
| 1.5 | 360px | 247.5px | **−112.5（−31%）** |

0.3 的每格增量小于 8px 封顶，所以不丢；0.8/1.5 的增量超过封顶，开始系统性丢量。
这会让用户"滚很多格才走一点"，在到达顶部附近时体感就是"滚不动/卡住"。
> **证据强度**：代码路径与实测的非线性吻合，但尚未用最小用例逐帧证死"丢量就是 `done` 这一行造成的"；
> 下一步应先写一条 `ScrollDriver` 纯单元用例（固定 16ms 帧、10 次 `addTarget`），
> 把 `done` 改成"到达目标才 done"前后各跑一次，确认位移差。
> 这条需要一条针对 `ScrollDriver` 的纯单元用例把 `done` 收敛改成"到达目标才 done"；
> 探针可复用 `real_session_soak_test.dart` 的 REAL-05，把断言从"单调可感"改成
> "与 `24×factor×10` 的误差 ≤5%"。

### 2.5 高度账本的次级缺陷

1. **展开组组尾重复计一条控制条**：
   `_buildItem` 对展开组的组尾返回 `Column(控制条, 组员卡片)`（
   [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1619-L1636)），
   `_measureBuiltHeights` 记录的是**控制条 + 卡片**的合计高度；
   `_predictRowHeight` 对已测行返回 `measured - gap`（
   [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L849-L876)），
   而 `_predictContentHeight` 在展开组分支里再给每个组员加一次高度、最后又加一条控制条（
   [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L807-L827)）
   ⇒ 组尾的控制条被算了两遍。每个展开组多算约 25px；至多两个展开组 ⇒ 最多多算 ~50px。
2. **`_pixelsForTopOf` 不认折叠组**：
   它直接对每个局部下标取 `_heightOfLocal`（实测/平均），
   （[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L938-L953)）。
   一个组曾经展开过、组员被实测过，收起后这些实测高度仍留在 `_measuredHeights` 里，
   于是滑块定位/`_scrollToMessage` 会把这些已折叠的组员也算进去 ⇒ 落点偏大。
   这也可能是"某些位置总差一点点"的另一个来源。

> 与 2026-11-28 已修的 `33f22a6`（高度账本缓存键补 `expanded` + 字号、展开后重排 sliver）不冲突：
> 那次修的是"缓存键/不重排"，本文这两条是**组尾建模口径**与**折叠组未参与高度账本**，
> 属于不同原因，所以修完前者症状仍在是合理的。

---

## 3. 问题 2：折叠组的**显示数据**也被一次性拉进内存

### 3.1 把"两种懒加载"分开

用户 2026-12-02 的修正是准确的：

| 层 | 内容 | 现状 | 结论 |
| --- | --- | --- | --- |
| 详情数据 | `tool_arguments` / `tool_result` 全文、usage 等 | 历史显示行里是 `null` / 空串；点开才按 id 查，且不缓存（[conversation_db.dart](../plugins/tree.agent/lib/src/store/conversation_db.dart#L443-L475)、[detail_selection.dart](../plugins/tree.ui.default/lib/ui/services/detail_selection.dart#L19-L145)） | **已经懒加载，没问题** |
| 显示数据 | 每一条工具的 `ChatMessage` + `preview` + `tool_name`、每一条思考的摘要 | 仍然按**原始行数**进入窗口：首屏 200 行、每次补 51 行；折叠组员也一条不少地进来 | **没有懒加载，是本文要改的层** |

所以问题不是"工具体裁/结果被拉进来"，而是：

1. 折叠态其实只需要一条**组摘要**（`运行命令×N · 编辑×M · 思考×K`、组 id / 区间）；
2. 现在却要把组内每一条显示行都从核心读出来，才能算出这个摘要并放进 `feed.rows`；
3. 组员一多，窗口、`_runCache`、`_itemKeys`、高度账本都跟着涨；
4. 再叠加 §2 的连锁补页，就会把整段历史显示行都拉进内存。

要让"折叠态只加载摘要、展开再加载组员"，需要补一层**组摘要显示数据**：
核心的 `displayRows` 要么直接返回 `kind: run` 的摘要行（带计数与成员 id 区间），
要么提供一个按区间取组员的端点；UI 折叠时只放摘要行，展开时再拉组员。
这比单纯在 UI 层做 visualRow 投影更进一步——visualRow 解决"构建/布局"，组摘要解决"传输/内存"。

### 3.2 内存里到底存了什么

每一条窗口行（`FeedRow`）至少占：

| 存储 | 位置 | 备注 |
| --- | --- | --- |
| `_rows` / `_buffered` / `_byId` | [message_feed.dart](../plugins/tree.ui.default/lib/ui/services/message_feed.dart#L211-L216) | 每行一个 `FeedRow` + `ChatMessage` + `preview` 字符串 |
| `_runCache` | [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1091) | 每个局部下标一个 `_RunInfo`（含 `toolCountsByLabel` 的 Map） |
| `_itemKeys` | [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L359-L389) | 每个有 id 的行一个 `GlobalKey`，>2000 才清 |
| `_measuredHeights` | [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L409) | 每个构建过的行一个 double |
| `_predictedRowHeights` | [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L411-L412) | 上限 4000，超了整清 |
| `_workingTailExemptIds` / `_expandedAnchorIds` | [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L391-L403) | 小 |

窗口无上限时，这些结构会一起线性增长。探针 B 的 5004 行虽然仍是"轻量显示行"，
但加上 `_runCache` 的 5004 个 `_RunInfo`、`_itemKeys`、实测/预测高度账，
以及每帧遍历这些结构的成本，已经足以让 UI 长时间卡住。
真实会话里工具条数可以上万（`kMessageFeedMaxRows` 的注释本身就是在防这个）。

### 3.3 用户要的"只加载对话要显示的内容"= 两层一起做

**第一层：显示数据只加载摘要。**
折叠组的 `displayRows` 不再返回 N 条组员，而是一条 `kind: run` 摘要行：

```
{
  "kind": "run",
  "id": "run-<anchor>",
  "fromId": "...", "toId": "...",        // 成员区间（可选）
  "toolCount": 37, "thinkingCount": 8,
  "toolCountsByLabel": {"运行命令": 12, "编辑": 8, "读取": 3}
}
```

UI 折叠态只放这一行；用户点开时再按区间拉组员的显示行（或从已有窗口里取）。
这样即使组内有 500 条工具，折叠态的内存里也只有 1 行 + 一个计数 Map。

注意：摘要里的计数**必须由核心给出**。如果继续靠 UI 对已加载成员现算，
数字会随着补页不断变化（`运行命令×51` → `×102` → …），既不准确，也会逼着 UI 把组员拉全；
这也是当前实现“必须加载显示数据才能画摘要”的根本原因。

**第二层：列表子项只对应"画出来的行"。**
在 UI 层做 visualRow 投影，折叠组 = 1 个 list child：

```
当前：itemCount = trailingCards + rawRows + 1
      原始 500 条工具 → 500 个零高度 child

目标：itemCount = trailingCards + visualRows + 1
      一个折叠组 = 1 个 visualRow（控制条）；展开时才变成 1 + N 个 visualRow
```

两层合起来才完整：

- 折叠态不再构建/布局 N-1 个空盒子（第一层的摘要 + 第二层的 visualRow）；
- 预取/裁剪/高度账本都按 visualRow（或像素）算，不会出现"补 51 行零高度"；
- 展开时才把组员显示行取回来并变成真正的 visualRow；即使加载慢一点，用户也可接受；
- `kMessageFeedMaxRows` 才有意义（上限按 visualRow 或像素算）。

---

## 4. 问题 3：工具卡片设计 / 密度

### 4.1 源码层：工具/思考行**已经是纯文本**

当前 `ToolCallCard` / `ThinkingCard` 虽然类名还叫 Card，但渲染已经不是卡片：

- `TimelineRow` 无 `Card` / `Material` / `InkWell` 卡片壳，**无底色、无描边、无圆角、无横向内边距**；
  悬停/选中只是整行一层薄涂（`AnimatedContainer(color: primary.withValues(alpha: .06/.12))`）
  （[timeline_row.dart](../plugins/tree.ui.default/lib/ui/widgets/timeline_row.dart#L97-L121)）；
- 工具行 = 图标 + 中文短名 + 关键参数（等宽）+ 行尾 `>`（
  [tool_call_card.dart](../plugins/tree.ui.default/lib/ui/widgets/tool_call_card.dart#L49-L136)）；
- 思考行 = 图标 + 「思考」 + 首行摘要 + `>`（
  [thinking_card.dart](../plugins/tree.ui.default/lib/ui/widgets/thinking_card.dart#L68-L137)）；
- agent 正文无卡片底/描边/投影；用户消息只保留一档轻量底色（R-D2）
  （[message_cards.dart](../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L338-L354)）。

**运行版本核对（重要）**：当前 `tree_ui.exe` 进程 pid=331640，路径
`D:\app\Tree Desktop\plugins\tree.ui.default\tree_ui.exe`，启动于 2026-12-01 23:01；
其 `data/app.so`（12/1 23:00）里能检出 `tool-row-marker` / `collapsed-run-marker`
两个只有纯文本实现才有的 ValueKey 字符串 ⇒ **运行中的就是纯文本行实现，不是旧卡片包**。
实机截图里折叠组也是单行文本 `运行命令×2 · 写入×1 · 思考×4`，没有卡片壳。
如果界面上仍看到"卡片"，请指认具体是哪一块（工具行本体 / 展开后的组员 / 右侧详情 / 引用块 / 用户消息），
我再按那一路径查；目前从运行二进制与截图都只能看到纯文本工具行。

### 4.2 真正让"展开后太密"的原因

用户说的是**展开态**，不是折叠态。展开后：

1. **组员逐行摊开，行高只有约 25px**：
   `rowFontSize=12.5`、`rowPadV=2`、`timelineRowHeight ≈ 19~21px`，
   行间 `gapTool/gapThinking=4`（[row_metrics.dart](../plugins/tree.ui.default/lib/ui/metrics/row_metrics.dart#L33-L104)）
   ⇒ 一屏约 24 条。一个 50 条工具的组展开就是 1250px 的密集行，没有分段、没有呼吸。
2. **展开后没有"组内再折叠"**：
   `_buildItem` 对展开组的每个成员都渲染一条工具/思考行（
   [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1619-L1636)），
   组再长也不会二次折叠；用户只能整组开/关。
3. **工作期屏幕上的工具行全部豁免折叠**：
   `_rebuildWorkingTailExempt` 除了最新 5 条，还把**视口内已有的豁免 id 全部保留**
   （[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart#L1037-L1079)）。
   这会把原本连续的长组切碎成许多小段/单条，展开后更密、更碎。
4. **每个工具行都有自己的悬停/选中高亮与行尾标记**：
   虽然不再是卡片，但一行一个薄涂、一个 `>`，密集排列时仍像"一列卡片条目"；
   这是"卡片感"的另一来源，不是卡片壳。

### 4.3 可调的取舍

- **展开态专用留白**：把 `rowPadV` 从 2 调到 4~6、`gapTool/gapThinking` 从 4 调到 6~8，
  一屏条数降到 15~18；`RowMetrics` 是唯一真源，改常量后重跑
  `message_metrics_test` 与 `scroll_invariants_test`，不要在两处各改一份。
  如果不想让折叠态也变松，可以只对"展开组内的组员"加大 gap。
- **展开组内再分段**：长组按"运行/编辑/读取"或每 20 条插一条细分隔，避免一堵墙；
  或者限制一次展开的成员数，超出部分用"再展开 20 条"。
- **降低工作中豁免**：把 `kWorkingTailExempt` 降到 1~2，并让"在屏幕上折叠"走
  S2 的锚点事务（`_armAnchor` + `applyContentDimensions` 的 `correctPixels`），
  这样折叠不再需要靠"屏幕上不折"来避免抖动。代价是要接受一次受控的向下/向上让位。
- **真正的解**：§3.3 的 visualRow + 组摘要模型——一个折叠组就是一个列表子项，
  展开时才取回组员显示行并按 visualRow 展开；密度、内存与滚动问题会一起收敛。

---

## 5. 建议的修复顺序（本轮只出侦查，不改代码）

按"先止住结构性问题，再调视觉"的顺序，建议分四刀：

1. **P0｜组摘要显示数据 + visualRow 投影（两层一起做）**
   - 核心 `displayRows` 增加 `kind: run` 摘要行（组 id / 成员区间 / 分型计数 / 思考计数），
     折叠态只回这一行；展开时再按区间取组员显示行。
   - 在 `MessageList` 内维护一份 `_visualRows`（文本行 / 单条工具 / 一条折叠控制条），
     由 `feed.rows` + 折叠规则一次性算出；结构变化才重算。
   - `ListView.builder` 的 `itemCount` 改为 `visualRows.length`；
     折叠组不再产生零高度 child。
   - 展开一个组时把该组的成员显示行取回并插入 visualRows；收起时移除。
   - 同步调整 `_visibleLocalRangeFromRenderTree`、滑块 `rendered`、`_armAnchor` 的
     renderIndex ↔ feed.local 映射（这是本刀的主要风险面）。

2. **P0｜预取与裁剪改成同一把尺**
   - 预取增加"本页带来的可视高度增量"判据：增量 < 0.5 屏就**不再自动补**，
     改为在哨兵上显示"加载更早的消息"由用户点击（或直接停止，避免无意义拉取）。
   - 裁剪改成按像素/visualRow 距离，而不是固定 51 个 raw row；
     `kMessageFeedMaxRows` 真正执行（超出按最旧端淘汰）。
   - 连续补页加"同一位置最多连续 N 页"的刹车，避免零高度页无限喂饭。

3. **P1｜滚轮推进器与高度账本**
   - `ScrollDriver._onTick` 的 `done` 改为"到达目标（|target-next|≤0.5）才完成"；
     时长到了但还没追到目标时继续跑，直到追上或到边界。
   - 展开组组尾的高度账本改成"组员卡片高度 + 控制条只算一次"；
     `_pixelsForTopOf` / `_averageHeight` 排除已折叠组员的实测高度。
   - 为这两条各补一条纯单元/组件用例（见 §6）。

4. **P2｜展开态密度与视觉**
   - 调整 `RowStyle` 的行内边距与行间留白（优先只作用于展开组内的组员），
     重跑标尺/滚动门禁。
   - 长展开组加分段/二次折叠，避免 50 条工具摊成一堵墙。
   - 重新评估 `kWorkingTailExempt`：在 visualRow 模型下，屏幕上折叠不再产生
     "零高度 child 全量构建"，可以把豁免降到 1~2，让一屏的工具行真正折叠成控制条。
   - 可选：把 `ToolCallCard` / `ThinkingCard` 改名为 `ToolRow` / `ThinkingRow`，
     避免后续维护者被类名误导（纯重命名，不涉及行为）。

---

## 6. 建议的验收用例

| # | 场景 | 判据 |
| --- | --- | --- |
| TC-LOAD-01 | 500 条连续工具折叠成一组，首帧渲染 | 列表实际构建的子项数 = O(可视行数)，不随组员数线性增长；首帧不出现数百次空盒子构建 |
| TC-LOAD-02 | 视口停在长折叠组最旧端，`onNeedOlder` 每次都返回同一组的 51 条 | **无用户输入**的 20 帧内补页请求 ≤ 1；窗口行数不增长；`pixels/max` 不因补页改变 |
| TC-LOAD-03 | 连续补 3 页零高度组员 | 第 2 页起自动预取必须刹车（或转成手动"加载更早"）；窗口 raw 行数不超过硬上限 |
| TC-LOAD-04 | 10 格滚轮，阻尼 0.3 / 0.8 / 1.5 | 位移与 `24×factor×10` 误差 ≤5%；单帧 ≤8px（输入帧允许自适应封顶） |
| TC-LOAD-05 | 展开 → 收起一个 200 条工具组 | `maxScrollExtent` 回到展开前；`_pixelsForTopOf` 与真实位置误差 ≤0.5px；组尾高度账不重复计控制条 |
| TC-LOAD-06 | 500 条工具折叠态，检查 feed 与网络 | 折叠态 feed 里只有 1 条 run 摘要（计数正确），没有 500 条组员显示行；点开后最多按一页拉取组员 |
| TC-DENSITY-01 | 展开一个 50 条工具的组 | 行距/分段达到约定可读性（如行距 ≥32px 或每 20 条一条分隔）；无卡片壳；屏幕已有内容零位移 |

---

## 7. 探针复现方式（临时文件已删）

本轮用了一个临时 widget 测试（`test/_probe_tmp_test.dart`，跑完已删除），复现方法：

1. 用 `MessageFeed.resetAround` 构造窗口：`10 条文本 + 500 条 tool`（工具全部完成、无流式）；
2. `MessageList(feed: ..., visible: (m) { 记录 id; return true; }, onNeedOlder: ...)`；
3. 首帧后统计 `visible()` 被调用的 tool id 数与 `find.byType(CollapsedRunRow)` 数量；
4. 预取探针在 `onNeedOlder` 里 `feed.appendOlder` 追加 51 条同组工具并 `bump()` revision，
   先 `jumpTo(maxScrollExtent)`，之后只 `pump` 20 帧，统计调用次数与 `feed.rows.length`。

关键读数（本轮）：

```
[PROBE-A] 首次布局 517ms，itemCount=518，visible() 命中 tool=500，CollapsedRunRow=1
[PROBE-B] 无输入 20 帧内 onNeedOlder 被调用 94 次，窗口行数=5004，
          oldest=-4，pixels=72.0/max=72.0
```

> 这两个探针只证明结构与调度问题，不证明所有真机会话都会 1:1 复现；
> 但"零高度成员全量构建"与"像素预取连锁补页"是确定性逻辑，与具体会话无关。

---

## 8. 附：本轮引用的关键代码坐标

- 列表与折叠：
  [message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart)
  —— `:425-427` `itemCount`、`:1081-1162` `_runAt`/`_runSpanAt`、
  `:1164-1170` `_isExpandedRun`、`:1602-1613` 折叠成员返回零高度、
  `:1619-1636` 展开组组尾 `Column(控制条, 卡片)`、`:1037-1079` 工作期豁免、
  `:732-789` 像素预取、`:795-876` 内容高/行高预测、`:938-953` `_pixelsForTopOf`。
- 窗口模型：
  [message_feed.dart](../plugins/tree.ui.default/lib/ui/services/message_feed.dart)
  —— `:184` 页大小、`:191` 首屏 200、`:197` 未执行的 2000 上限、
  `:348-353` `indexOfId` 线性查找、`:437-465` `appendOlder`、`:544-553` `trimOlder`。
- 面板：
  [message_panel.dart](../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart)
  —— `:1337-1382` `_loadOlder`、`:1462-1480` `_trimFeed`（`:1467` 按行数裁剪）。
- 输入：
  [scroll_driver.dart](../plugins/tree.ui.default/lib/ui/scroll_driver.dart#L154-L182)
  —— `:170` `done = t >= 1 || ...`。
- 渲染口径：
  [timeline_row.dart](../plugins/tree.ui.default/lib/ui/widgets/timeline_row.dart#L97-L121)、
  [tool_call_card.dart](../plugins/tree.ui.default/lib/ui/widgets/tool_call_card.dart#L49-L136)、
  [thinking_card.dart](../plugins/tree.ui.default/lib/ui/widgets/thinking_card.dart#L68-L137)、
  [message_cards.dart](../plugins/tree.ui.default/lib/ui/widgets/message_cards.dart#L338-L354)、
  [row_metrics.dart](../plugins/tree.ui.default/lib/ui/metrics/row_metrics.dart#L33-L104)。
- 详情懒加载（用于排除"工具体裁被预加载"）：
  [detail_selection.dart](../plugins/tree.ui.default/lib/ui/services/detail_selection.dart#L19-L145)、
  [conversation_db.dart](../plugins/tree.agent/lib/src/store/conversation_db.dart#L443-L475)。
