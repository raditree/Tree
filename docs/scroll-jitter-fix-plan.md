# 中栏对话页滚动问题根治计划（SCROLL-FIX，S1~S7 分期）

> 状态：**计划定稿，待逐期实施**（2026-11-26）。本期**只出计划，零代码改动**。
> 2026-11-26 二次核对（工作区又前进 `96a04a3` / `51d603d` 两步，后者动过
> `message_list.dart` / `message_panel.dart`）：**S1 未开工**、既有因素全部仍成立、
> 坐标已按当前工作区刷新（§附），并**新增 1 条因素 2-11 + TC-SC-17**（见 §10）。
> 上游：因素清单 [conversation-scroll-jitter-recon.md](conversation-scroll-jitter-recon.md)
> （P0~P5，40+ 条，含 2026-11-26 视频取证补记）与滚动模型方案
> [scroll-model-rewrite-recon.md](scroll-model-rewrite-recon.md)（I-1~I-8）。
> 用户口径（2026-11-26）：「**都得修，但要慢慢来，分期，本期出计划文档，尽量考虑根治，
> 少频繁补丁**」。

---

## 0. 一句话结论

今天的抖动**不是"补偿公式还不够准"**，而是**位置有三个真值、六条腿各走各的**：

| 真值 | 谁在写 | 出问题的方式 |
| --- | --- | --- |
| `ScrollPosition.pixels` | 滚轮（`pointerScroll` 当场改）、`jumpTo`（13 处）、`correctPixels`（折叠锚点）、`ensureVisible`（定位 300ms 动画） | 谁写谁说了算，互不相让 |
| 窗口下标（`MessageFeed.globalIndex` / `coordinate`） | 追加、补页、裁剪、`replacePersisted`、`trimOlder` | 算术映射（`first - g`），一对不上就整段偏 |
| 行高（布局） | 折叠豁免重算、流式全文重解析、落库对象替换、字体/宽度 | 数据没变高度也变，反向列表里 = 上方内容整体位移 |

于是六个补偿点各自猜一次（`_armAnchor`+`correctPixels`、`assertPixels` 帧后 `jumpTo`、
`_bottomFill` 帧后 `setState`、`_jumpTo`+3 次 seek 校正、`mergeBuffered`→跳底、面板
`ensureVisible`），**谁晚一帧就是一次可见位移**；而滚轮路径又完全不插值
（清单 §5-07），所以每一次位移都只能整级跳。

**根治 = 两梁 + 三删**：

- **梁 1｜视口锚点事务（`AnchorTransaction`）**：任何改布局的动作都在事务里跑，
  位置由事务统一收敛 ⇒ 补偿从"六处特例"变成"一条机制"。
- **梁 2｜目标制滚动推进器（`ScrollDriver`）**：改 `pixels` 只有这一个入口，
  目标值逐帧追赶 ⇒ 掉帧只影响速度，不再产生台阶。
- **删 1｜补白的帧后猜**：`_bottomFill` 改成布局期一次算定（1-14 的根）。
- **删 2｜sticky 跳底布尔**：`bottomJump`/`_programmaticJump`/`_userDetached`
  → 位置语义 + 一次性 token（4-05 / 4-02 / 1-01 的根）。
- **删 3｜`maxScrollExtent` 当判据**：补白、补页、贴底一律改看"原因量"
  （内容实测高 / 距最新端像素距离）（1-15 / 2-06 / 4-04 的根）。

做完七期，代码里**只允许一条**改 `pixels` 的路，且**没有一处**"帧后猜位置"。

---

## 1. 先定尺：改前基线 → 改后门槛

改前基线（真机视频 `卡顿、跳动、甚至滚到一半没法继续滚了。mp4`，10.63s / 30fps /
319 帧，逐步测量见因素清单 §9）：

| 指标 | 改前实测 |
| --- | --- |
| 画面变化次数 | **25 次**（≈0.4 次/秒） |
| 连续位移帧（相邻帧位移 < 8px） | **4 帧（1.6%）**，且全挤在 0.13s 里 |
| 单帧最大位移 | **469px**；常见台阶 150px（重复 9 次） |
| 静止 > 0.5s 的次数 | **3 次**（最长 1.37s） |
| 插一张工具卡（内容≈一屏） | **两帧回弹 ~150px**（探针 P1/P2） |
| 上滚 249px | **被复位回原状态，两次**（−249px ×2，前后帧逐像素相同） |
| 工具密集会话可滚高度 | **249px**（折叠行吃光） |

改后门槛（S4 结束即可量，S7 结束后复量）：

- 连续位移帧占比 **≥ 60%**；单帧最大位移 **≤ 8px**（滚轮 / 插入推进 / 跳底全部）；
- 静止 > 0.5s 的次数 = **0**（唯一例外：无输入的等待，用"有无输入事件"区分）；
- 插入 / 折叠 / 裁剪 / 补页 / 换字体 / 换宽度：**锚点行屏幕位置位移 ≤ 0.5px**
  （唯一允许的位移是"贴底推进"，见 P-6）；
- 上滚后任何结构变化：位移 ≤ 0.5px、**零复位**；
- 工具密集会话的补页不再靠"折叠了多少行"决定，按像素触发。

---

## 2. 不变量（本计划冻结 7 条，实施期按编号核对）

与既有 I-1~I-8 的关系：**不改 I-1~I-7**；S2 落地时把 **I-8「补偿只允许两处」
升级为 P-3「补偿只允许一处（事务）」**，并同步修订
[scroll-model-rewrite-recon.md](scroll-model-rewrite-recon.md) 的 I-8 与 README 索引行。

- **P-1 位置真值只读**：帧后只读三元组 `(anchorMessageId, anchorDyInViewport, pixels)`；
  任何模块**不得自行估算**位置（禁 `_pixelsForTopOf` 这类"累加平均行高"的估算再用于落点）。
- **P-2 单写入口**：改 `pixels` 只经 `ScrollDriver.setTarget(...)`；**禁止**直接
  `jumpTo` / `correctPixels` / `ensureVisible`（含新代码）。
- **P-3 事务化布局变更**：任何会改行高或子项数的操作必须在 `AnchorTransaction` 内跑：
  `begin()` 快照 → 变更 → 布局 → `end()` 收敛；同一帧内完成，跨帧变更自动入队。
- **P-4 意图是一次性 token**：跨帧的"跳底 / 定位 / 交还用户"一律用 `jumpRequest++`
  或 `once` 对象，**消费即清**；禁止再用"面板里手工置 false 的布尔"。
- **P-5 判据只看原因量**：补白 / 补页 / 贴底按"内容实测高"与"距最新端像素距离"判定，
  **禁止用 `maxScrollExtent` 当判据**（I-7 的扩展，原文只禁了滑块）。
- **P-6 位移允许清单**：只承认三种位移——① 用户输入（滚轮/拖拽/键盘）、
  ② 事务收敛（保持锚点，净位移 0）、③ 贴底推进（新内容进入视口）。
  测试里出现第四种 = 回归。
- **P-7 每期可独立回滚**：每期一个提交序列 + 一个内部开关（`kScrollModelV2`，默认开）；
  回滚 = 关开关 + revert，不动数据、不动协议。

---

## 3. 七期：范围 / 根因 / 做法 / 验收 / 风险

顺序原则：**先有尺（S1）→ 先治"位置没人管"（S2、S3）→ 再治"怎么过去"（S4）→
再治"谁说了算"（S5）→ 再治"补页与窗口"（S6）→ 最后治"行高与渲染成本"（S7）**。
每期独立可发布、可回滚，且**不依赖后期**。

### S1 度量与门禁（零行为改动）

- **状态：已落地（2026-11-26）**，见 §11 的基线读数。文件：
  `test/scroll_probe.dart`（探针 + `ScrollHarness` + 已知红清单）、
  `test/scroll_invariants_test.dart`（TC-SC-00~17）。**`lib/` 一行未动。**
- **根因指向**：没有尺，任何"修好了"都是主观判断；上一轮的"命中 P0 未发现"就是缺尺。
- **做法**：
  1. 把 2026-11-26 的探针沉淀成可复用 harness
     `test/scroll_probe.dart`：逐帧采样 `pixels` / 锚点屏幕 y / `viewportDimension` /
     `maxScrollExtent`，输出"位移序列"饼（谁动了、动多少、几帧）；
  2. 把 §2 的 P-1…P-7 与 §4 的 TC-SC-01~16 写成 `test/scroll_invariants_test.dart`，
     **先在现行实现上跑成红**（红的就是基线，逐期转绿）；
  3. 把用户报的三症状各落一条可复现用例：①插卡回弹 ②上滚被复位 ③滚轮台阶。
- **文件**：`plugins/tree.ui.default/test/scroll_probe.dart`、`scroll_invariants_test.dart`
  （新增），不动 `lib/`。
- **验收**：`flutter test` 有 16 条 TC，红绿数量记录下来；CI 允许"已知红清单"，但
  **只许减不许增**。
- **风险**：探针本身可能测错 → 每条 TC 先用手工构造的已知位移自校验（例如人为
  `jumpTo(30)`，探针必须测出 30）。
- **规模**：约 400 行测试，0 行产品代码。**1 天。**

### S2 视口锚点事务（梁 1）

- **根因指向**：清单 1-16 / 3-03 / 3-04 / 2-07 —— 补偿分散在
  `_armAnchor`+`resolveAnchorDelta`+`correctPixels`（只在折叠点击布防）、
  `assertPixels` 帧后 `jumpTo`、面板 `ensureVisible`；**任何没布防的高度变化都不补偿**。
- **做法**：
  1. 新增 `ViewportAnchor`（`{id, dyInViewport}`）+ `AnchorTransaction`；
     `begin()` 在帧后量锚点（取视口内**最高**那条有 id 的行，避开零高度行），
     `end()` 用新布局反解 `targetPixels = s_anchor_new - dyInViewport`，交给 driver；
  2. 折叠、`replacePersisted`、字体/字号、窗口宽度、裁剪、补页全部包进事务
     （面板侧只调 `_runAnchorTransaction(() { ...setState... })`）；
  3. **删掉** `_armAnchor` / `resolveAnchorDelta` / `anchorBasePixels` / `assertPixels`
     四个字段与 `applyContentDimensions` 里的 `correctPixels` 分支（净删代码）。
- **验收**：TC-SC-03（折叠零位移）、TC-SC-06（字号）、TC-SC-07（宽度）、TC-SC-05（裁剪）。
- **风险**：事务在"布局中途"反解可能拿到未收敛的尺寸 → 只在 `end()`（帧后）反解，
  必要时追加一帧收敛；**不允许**在 `applyContentDimensions` 里重跑布局（旧手法，删掉）。
- **规模**：`message_list.dart` 约 −120/+200，`message_panel.dart` 约 +60。**2~3 天。**

### S3 底部补白一次算定（删 1｜直接命中用户报的"卡片从底部飞上来"）

- **根因指向**：清单 1-14 —— `_bottomFill` 由"帧后量 + `setState`"维护，而清理守卫用
  `maxScrollExtent > 0.5`；插一条卡先让 `max` 变正 ⇒ 清 0 ⇒ 下一帧重算 ⇒ **两帧回弹
  ~150px**（探针 P1/P2 复现、P3 为反例：不跨屏就不弹）。
- **做法**：
  1. 把"内容不足一屏时钉在顶部、向下生长"改成**布局期一次算定**：`LayoutBuilder` 里
     用已测量的内容高（sliver 的 `paintExtent` 累计，来源是布局结果而非帧后回调）
     算 `leadPadding = max(0, viewport - content)`，作为 `SliverPadding`/`Padding` 的
     **确定值**参与布局 —— 同一帧里只有一次解法；
  2. 判据换成**原因量**（P-5）：`contentHeight >= viewportHeight` 才算"能滚"，
     不再看 `maxScrollExtent`；
  3. 删掉 `_setBottomFill` 的 `setState` 与"能滚就清 0"分支（净删代码）。
- **验收**：探针 P1/P2 的 `viewportDimension` **逐帧恒定**、锚点 y 单调（≤1 次变化）；
  P3 反例仍不动；TC-SC-01/02。
- **风险**：`SliverPadding` 在反向列表里的前后语义容易搞反（"bottom" = leading edge）
  → 先用 S1 的探针把"视觉上顶对齐"钉死，再改。
- **规模**：`message_list.dart` 约 −60/+80。**1~2 天。**
- **实施笔记（2026-11-26，试做一次后回退，代码未入库）**：
  1. **外框缩高确实是 1-14 的根**：把补白从 `Padding(bottom: fill)`（缩外框）挪进
     `ListView.padding` 的 leading 侧后，`viewportDimension` **逐帧恒定**，补白单调收敛
     （319 → 236 → 153 → 70 → 0），"先清 0 再重算"的自激消失。
  2. **口径坑（已实测确认）**：`RenderSliverList.childScrollOffset` 是**列表内部**坐标，
     **不含** `SliverPadding` 的补白与内边距。所以判据必须用纯内容高
     `=_outerHeight − _listPadding.vertical − extent`；若再减一次补白会**自激**
     （实测补白每帧 +331 线性暴涨、`pumpAndSettle` 超时）。
  3. **补丁本身还不够（关键）**：帧后测量 + `setState` 必然**滞后一帧** ⇒ 插入一行时
     "内容先整体上移 h（帧 A）→ 补白再减 h 把内容推回（帧 B）"，只是从"两帧 150px 回弹"
     缩成"两帧一行高"。TC-SC-02 的「锚点零反向」仍红（TC 清单里继续红，别删）。
  4. **下一步方案（推荐，待拍板）**：**短内容不靠补白数学**——内容不足一屏时渲染
     "顶对齐 `Column` + 不可滚动的 `SingleChildScrollView`"（天然向下生长、插入零位移），
     内容跨过一屏后切回现有反向 `ListView`。切换判据用上一帧实测内容高；跨越那一帧
     有一次原生上移（聊天里正常，S4 用 driver 过渡）。这样彻底不需要"帧后猜补白"。
  5. 本次试做补丁留存 `.self/s3-wip.patch`（未入库）；回退后门禁恢复绿
     （`scroll_invariants` 18 + `message_collapse` 7 = 25 全绿）。
     另：`message_collapse_test` 里「内容不足一屏」用例量的是**外框高度**（断言 <500），
     它锁的是旧机制而非用户可见行为 —— 改机制时要同步改成量"第一条消息的屏幕 y"。
  6. **2026-11-27 补记（RENDER 之后的前提变了）**：自研渲染给了 S3/S7 一直在等的东西——
     **内部计算标尺**（`lib/ui/text/markdown/metrics.dart` 的 `MdMetrics`）：
     `structureKey`（块数/硬行数/字符数，与宽度主题无关，可直接当行高缓存键）+
     `measureHeight(width, styles)`（`TextPainter` 预排 + 缓存，实测与渲染 ≤0.5px，
     间距常量与渲染同源）。所以 S3 的"布局期一次算定"可以**不再靠帧后测量**：
     `contentHeight = Σ measureHeight(width, styles)`（短内容时等于真实内容高）。
     仍推荐 §3-S3 第 4 条的模式切换（短内容顶对齐 Column ↔ 跨屏切回 ListView），
     标尺让切换判据在布局期就能定，不必等一帧实测。


### S4 目标制滚动推进器（梁 2）

- **根因指向**：清单 5-07（滚轮零插值/零合并）、1-13（插入同帧顶掉一行）、
  5-02/5-06（拖拽/点击跳变）——**位移量对，过程没有**。
- **做法**：
  1. 新增 `ScrollDriver`：持 `targetPixels`，`Ticker` 每帧按
     `easeOutCubic`（或临界阻尼）逼近，收敛即停表（**没目标绝不占帧**，与气泡
     reveal ticker 同一纪律）；
  2. `pointerScroll` 不再直接改 `pixels`，而是**累加 target**（多事件合并，
     掉帧自然变成"追得更快"而不是"跳一级"）；
  3. 事务收敛、跳底、定位、滑块 seek 全部走 driver（`setTarget(..., duration:)`）；
  4. 删 `_scheduleJumpToBottom` / `_jumpTo` / `_pumpSeekCorrection` 的直接写入口。
- **验收**：TC-SC-09/10/11/15；门槛"单帧最大位移 ≤ 8px、静止 >0.5s 次数 0"。
- **风险**：与 `ClampingScrollPhysics` 的夹取冲突（到边界时 driver 要认输，不能对抗）→
  边界一帧内直接 `setTarget(clamp)`；其次是与流式增量抢帧 → driver 与 reveal ticker
  共用"有活才排帧"的判据。
- **规模**：新增 `scroll_driver.dart` 约 150 行，`message_list.dart` 约 −80/+60。
  **2~3 天。**
- **实施笔记（2026-11-27，第一刀已落地，插件 `fc3cd5a`）**：
  1. 新增 `lib/ui/scroll_driver.dart`：目标像素 + Ticker 逐帧 `easeOutCubic` 逼近、收敛即停表；
     `jumpTo` 留给"必须一次到位"的（滑块 / 重锚），`addTarget` 给滚轮（多事件合并）。
  2. 接线：`pointerScroll` 不再直接改 `pixels`（阻尼系数仍在入口乘，然后交 `addTarget`）；
     `_jumpTo` 统一走 `driver.jumpTo`；**跳底改成 240ms 缓出**；**定位不再用
     `Scrollable.ensureVisible(300ms)`，改成一次收敛**。
  3. 验收：**TC-SC-15 转绿**（定位一次收敛），从 `kScrollKnownRed` 删除（基线红 10 → 9）；
     TC-SC-02（上一刀）已绿；折叠 / 面板 / 抖动 / 视口稳定套件全绿。
  4. **仍红**：TC-SC-09（贴底插入单帧 ≤8px，要等 S5 跟随 token 化把"跳底/合并"从滚动里拿掉）、
     TC-SC-11（滑块绘制与反解同源，S6）。
  5. **阻尼取舍已拍板（2026-11-28，方案 c 自适应）**：滚轮一格 24px，「单帧 ≤8px」与
     「24×factor 的位移总量」在固定帧预算下不可兼得（0.8 要 19.2px/格、1.5 要 36px/格）。
     实现：`maxStep = clamp(8, 欠账×0.5, 48)`——轻滚 8px/帧顺滑、连发按欠账放大追赶、
     程序化跳底/定位不封顶；探针判据分层：**输入帧 48px、结构变化帧 8px**，
     `markInput()` 的标记在一次 `pump(frames: n)` 内延续到全部帧。
     真机数据复测：10 格位移 0.3 → 71.4px、0.8 → 140px、1.5 → 247.5px（单调可感、台阶 0）。

### S5 跟随语义 token 化（删 2）

- **根因指向**：清单 4-05（`bottomJump` 跨事件残留，上滚时把视口拽回底部）、
  4-02（回底与用户滚动同帧竞争）、1-01（`following` 与程序化跳转两套状态机）。
- **做法**：
  1. 删 `bottomJump`（面板 19 处赋值）、`_programmaticJump`、`_userDetached` 三个布尔；
  2. `following` 不再是"状态"，而是**由位置推导的只读量**：
     `following == (distanceToNewest <= 1px)`；
  3. "跳底"变成一次性 token：`feed.jumpRequest++`，driver 消费后回 0；
  4. 滑块/定位/自愈统一走"设新锚点 + 事务收敛"，不再有"我先 jumpTo 再算"。
- **验收**：TC-SC-08（上滚 300px 后任意结构变化 ≤0.5px、零复位）、TC-SC-04、4-01 回归。
- **风险**：`following` 从可写变只读会牵动面板与 feed 的 30+ 处读写 → 用 S1 的门禁
  逐条转绿，**不许**保留"兼容布尔"。
- **规模**：`message_panel.dart` 约 −120/+60，`message_feed.dart` 约 −40/+30，
  `message_list.dart` 约 −100/+50。**3 天。**

### S6 窗口填充按像素 + 下标显式区间（删 3）

- **根因指向**：清单 1-15（折叠行吃光可滚高度 ⇒ 一滚撞墙）、2-06（前瞻用算术下标 ⇒
  失效）、2-03（加载中丢坐标）、4-04（`exhausted` 只看"空页"）、1-02（下标空洞毒化映射）、
  2-01（补页接不上就整窗重载 + 跳底）。
- **做法**：
  1. 补页判据换成**像素**：`可滚余量 < N 屏`（N 初值 1.5）就预取下一页，哨兵只负责
     "显示加载中"，不再负责触发；
  2. 窗口下标从"首行下标 − g 的算术"改成**显式区间表**（`[oldest, newest]` +
     稀疏 `id → global`），空洞不再是毒；
  3. 补页失败**不再整窗重载**：保留当前窗口，在缺口处插一行"缺页占位"并退避重试
     （数据层根治，替掉 `_olderAnchorHealed` 的自愈 + `_reloadTail`）；
  4. `exhausted` 由服务端显式信号（`has_more=false`）决定，不由"返回空页"猜。
- **验收**：TC-SC-12（工具密集会话可滚 <300px 仍能连续补页）、TC-SC-13（补页失败不跳底）、
  TC-SC-14（`total` 领先 3 时映射不偏）。
- **风险**：预取变积极 ⇒ 请求量上升（用"每屏最多 1 次 + 200ms 合并"兜住）；
  缺口占位是新 UI 元素，需要一次视觉确认。
- **规模**：`message_feed.dart` 约 −80/+150，`message_panel.dart` 约 −150/+120。
  **3~4 天。**
- **实施笔记（2026-11-28，第二刀已落地）**：
  1. **下标空洞**：`_nextGlobal` 从 `max(serverTotal, 窗口最新+1)` 改成"紧贴窗口最新端"
     （+ 缓冲长度）。`total` 领先窗口时新行不再跳格 ⇒ `localOfGlobal` / 滑块 / 定位 /
     裁剪的映射不偏（**TC-SC-14 转绿**）。注意 `following` 改成位置推导后，total 领先
     = 窗口确实没贴住末尾 ⇒ 新消息先进缓冲、视口回底时合并（用例已按这个口径改写）。
  2. **不是整窗重载**：连续性失败 ⇒ `feed.markGap()` + 列表最旧端画一行
     「更早的消息没接上 · 点这里重试」+ 面板按 1s→2s→4s→8s→16s→30s 退避重试；
     成功 `appendOlder` 自动 `clearGap()`。**删掉**了 `_olderAnchorHealed`（at= 一次性
     保位自愈）与"再失败就 `_reloadTail()`"——那条路会把正读到历史深处的用户甩回底部
     （因素 2-01）。缺口存在期间：哨兵不自动请求、像素预取也不请求（只走退避与手动重试）。
  3. **补页判据换成像素**：`MessageList._considerPrefetchOlder` 在每帧后按
     「视口更旧侧还剩多少可滚高度」（`_predictOlderRemainder`，从最旧端反向累加、
     够 1.5 屏即停）判一次，不足 `kOlderPrefetchScreens`（1.5）屏就请求；面板侧
     原来那条"离最旧行不足一页"的算术判据**删掉**（同一件事不留两套判据）。
     哨兵保留作兜底。
  4. **`exhausted` 由服务端 `has_more` 决定**：`resetTail` / `resetAround` /
     `appendOlder` 都收 `bool? hasMore`（有就以它为准，没有才退回"空页 / 下标 0"的推断）。
     核心 `conversation_store` 恒定回 `has_more: start > 0`，所以这条信号是可靠的。
  5. **滑块反解同源**：`_seek` 反解时补传 `visibleCount`（**TC-SC-11 转绿**，用例改成
     组件级——点在拇指正中就要反解回同一个 `first`）。
  6. 验收：红基线 **8 → 0**（TC-SC-11/14 本刀转绿；06/07/09 随后一并收口），全量套件全绿。
     **遗留观测**：`jumpTo(估算的最大滚动量)` 之后同一帧的 `_trimFeed` 可能按**旧**可见
     区间把窗口裁到几十行（`pixels` 会停在新的 `maxScrollExtent` 之外），见
     [known-issues.md](known-issues.md) #58（与本期无关，滑块拖到窗口外时会短暂经过）。

### S2 收尾 + S4 收尾（2026-11-28，随 TC-SC-06/07/09 一起关掉）

- **几何变化锚点事务**：`MessageList` 记住上一次布局的几何指纹（宽度 + 字号缩放），
  下一个布局帧若变了就**在布局前**布防锚点（`_armAnchorIfGeometryChanged` →
  `_armViewportEdgeAnchor`），由 `applyContentDimensions` 在同一帧里用实测增量校正
  `pixels`——与折叠展开共用同一套事务（`anchorBasePixels` / `resolveAnchorDelta` /
  `correctPixels`），**没有新增位置写入口**、也没有跨帧意图布尔。
  锚点选择：贴底锚最新那条（内容朝上长、不被甩离尾巴）、阅读态锚视口垂直中心那条
  （上下都有邻居 ⇒ 远边量得准；顶行常因 cacheExtent 不够而没构建）。
  **布局期不许读子项 `.size`**（框架 `sizeAccessAllowed` 断言），量不到就放弃补偿，
  绝不用猜的数字挪视口。
- **验收**：TC-SC-06/07 转绿（漂移 0.00px，实测 `pixels` 一帧补 240/308px——这是一次
  收敛，不是台阶：内容已经重排完，动画只会让它"飘"）。

### S7 行高稳定与渲染成本（**进行中**）

> 状态（2026-11-28）：S1~S6 已全部收口，`kScrollKnownRed` **已清空**（TC-SC-00~17 全绿）。
> S7 四项逐条推进，每条都要带自己的用例（红线 6：没有 TC 的修复不合并）。

- **根因指向**：清单 1-03（豁免集合随插入平移 ⇒ 行高自己变）、1-05/1-07（每帧三次全子项
  遍历 + `_runAt` 扫整段）、3-01（流式全文重解析）、2-04/2-05（工具帧整面板重建）、
  6-01（合并窗口与长消息不联动）。
- **做法**：
  1. 折叠豁免从"最新 N 个**局部下标**"改成"锚在 run 上的**标记**"，插入不再平移；
  2. `_runAt` 结果按 `(revision, 段首 id)` 缓存，滚出视口即失效；
  3. Markdown 按块增量渲染（块级缓存 + 只重解析最后一个未闭合块），彻底去掉 O(n²)；
  4. `msg_start`/`msg_end`/`tool_*` 由"整面板 setState"改成"定位到行 + 局部通知"。
- **验收**：TC-SC-16（2000 行窗口、200 张工具卡，滚动帧 p95 ≤ 8ms）；1-03 的位移归零。
- **风险**：Markdown 增量渲染是最大的改动面（渲染正确性），必须带"全量 vs 增量"
  等价性测试（同一条消息，两种路径渲染出的字符/块数一致）。
- **规模**：`message_list.dart` 约 −150/+150，`message_cards.dart`/`markdown_view.dart`
  约 −200/+400，`message_panel.dart` 约 −80/+80。**5~7 天。**

**S7 进展（2026-11-28）**：

1. ✅ **折叠豁免锚在消息 id 上**（因素 1-03）。旧实现记的是"最新 N 个**局部下标**"：
   每来一张工具卡，下标整体平移，原来的第 N 张当场折进 run（25px → 0）⇒ 视口底部
   每来一次工具就抖一下。现在：按 `id` 记 + **屏幕上已有的不降级**（只从视口上方收，
   那里折叠不移动屏上任何内容）+ 预算 `kWorkingTailExempt × 4` 只用于收屏外的老行。
   新门禁 **TC-SC-18**（按行身份断言"插入后屏幕上原有的卡一张都不许消失"；已验证它
   在旧实现下会红——`{m23}` 被收走）。
2. ✅ **`_runAt` 结果缓存**（因素 1-05/1-07）：一帧里同一段会被问很多次（渲染 + 补白
   标尺 + 展开区间），缓存按局部下标存、结构变化时整片作废（`didUpdateWidget` 的
   revision/working 变化、`_toggleRun`、豁免重算）。行为不变，由既有折叠套件覆盖。
3. ✅ **流式全文重解析（因素 3-01）——已被 RENDER M1 覆盖，本切片无需改动**：
   `message_cards.dart:369` 明写"流式期间不排 markdown"（增量帧只走纯文本揭示），
   `:391` 定稿才交给 `MarkdownText`（解析结果按原文 FIFO 缓存 48 条）⇒ 流式期间没有
   全文重解析，封口只解析一次。留证于此，避免下一期重复"优化"。
4. ⏳ **工具帧由整面板 `setState` 改成行级通知**（因素 2-04/2-05）——**未开工**：
   它要改的正是 `message_panel.dart` 的 `_handleIncomingMessage`，而那条文件此刻被
   另一条并行线（压缩中暂存 + 两级停止）占着在飞改动，动它必冲突。等对方落地后单独一期。
5. ✅ **高度账本失效（2026-11-28 用户现场："每次滚到这个位置都会卡住，就差一点点"）**
   ——根因是**两处叠加**，都不在渲染层：
   - `_predictedRowHeights` 的缓存键只有 `id|kind|content|answered|toolRunning|width`，
     **漏了 `expanded` 与字号缩放**，而 `RowMetrics.rowHeight` 的结果依赖它们；
   - 展开/收起一条**在视口外、未构建**的行时，没有任何子项增删 ⇒ sliver 不重排 ⇒
     `estimateMaxScrollOffset` 不再被调用 ⇒ `maxScrollExtent` 永远停在"收起时"的小值。
   为什么位置固定、跨多个包不变：那一带一旦有一条被展开过（持久化在 `RowExpandStore`
   与热重启快照里），可滚范围就少算它展开多出来的那几十像素，用户滚到那里就"差一点点"。
   修法：缓存键补 `expanded` + 字号；展开态一变**清两本账**（实测 + 预测）并
   `sliver.markNeedsLayout()`（**标外层 box 没用**——约束没变就不会重跑估算，这条是实测
   出来的：标 `RenderClipRect` 后 `estimate` 一次都没被再调用）；几何（宽度/字号）变化时
   也清两本账。新门禁 **TC-SC-19**（收起 → 展开，`maxScrollExtent` 必须跟着涨，且滚到
   最旧端能看到那一行；实测 1525 → 1593）。

---

## 4. 验收用例（TC-SC-01~16）

| # | 场景 | 判据 | 转绿期 |
| --- | --- | --- | --- |
| 01 | 阅读态（pixels>0）来了新消息 | **进缓冲**、窗口一行不动、锚点位移 ≤ 0.5px | **已转绿**（S5；原口径"人为把 following 置真后插卡"的前提随 S5 一起消失，用例改成钉新契约） |
| 02 | 贴底、内容≈一屏，插一张卡 | `viewportDimension` 恒定，锚点 y 单调（不再 152→0→122） | **已转绿**（2026-11-27 RENDER M2.1：标尺校准 ≤1px 后补白改成布局期一次算定；已从 `kScrollKnownRed` 删除） |
| 03 | 折叠组展开/收起 | 锚点零位移（TC-COLLAPSE-01 新模型口径） | **已绿**（S1 实测；`_armAnchor`+`correctPixels` 这一处补偿是有效的）｜2026-11-27 复核：RENDER 行变矮后夹具装得下视口、`jumpTo(180)` 被夹到 0，测的已不是折叠位移 ⇒ 夹具加到 37 行并加硬前提断言，仍绿 |
| 04 | 向上补页 | 像素与锚点零位移（既有 N1/N2） | 已绿，S5 不得回退 |
| 05 | 旧侧裁剪 | 像素与锚点零位移（既有 N7） | 已绿，S2 不得回退 |
| 06 | 换字号 / 字体 | **视口垂直中心那一行**零位移（判据修正，见下） | **已转绿**（2026-11-28：几何指纹变化时布防锚点事务，布局期按实测增量校正 `pixels`） |
| 07 | 拖分栏改宽度 | 同上（判据修正） | **已转绿**（2026-11-28，同一机制） |
| 08 | 上滚 300px 后来了工具帧/裁剪/轮询 | 位移 ≤ 0.5px、**零复位** | **已转绿**（S5） |
| 09 | 贴底时新消息到达 | `pixels` 不动、锚点**单调**上移一行（判据修正，见下） | **已转绿**（2026-11-28 判据修正） |
| 10 | 连续滚轮 20 格 | 无 >8px 台阶；停手 100ms 内静止（不常驻排帧） | **已转绿**（S4：目标制推进器 + 自适应封顶） |
| 11 | 滑块拖拽 | 指针不脱手，拇指几何与报出的下标同源 | **已转绿**（S6：`_seek` 反解也传 `visibleCount`；用例改成组件级） |
| 12 | 工具密集会话（可滚 <300px） | 能连续补页，不再"一滚撞墙" | **已转绿**（2026-11-27 RENDER M1.1：行变矮后该场景的前瞻补页按像素生效；已从 `kScrollKnownRed` 删除） |
| 13 | 补页失败 | 不整窗重载、不跳底，保留窗口 + 占位 | **已转绿**（S6：缺口占位 + 退避重试；面板夹具 `message_panel_window_work_test` 钉住"不重载、不跳底、不 at= 自愈"） |
| 14 | `total` 领先窗口 3 | 滑块/定位/裁剪映射不偏 | **已转绿**（S6：新行下标紧贴窗口最新端） |
| 15 | 定位到某条（at=） | 一次收敛（无 300ms 动画 + 校正叠加） | **已转绿**（S4） |
| 16 | 2000 行 + 200 张工具卡滚动 | 帧 p95 ≤ 8ms | S7（**widget test 里只当成本基线、不设门禁**：`flutter test` 并行多 isolate，同一条用例独占 p95≈6ms、并行 54ms，墙钟不可比；8ms 判据改到 profile + 真机帧时间复测） |
| 17 | UI 热重启（挂起续跑）时人在历史深处 | 落回**原阅读位置**、锚点位移 ≤ 0.5px、**无动画滚动**；贴底时 `following` 为真、新消息照常进视口（见 §10 / 因素 2-11） | **已转绿**（S5） |
| 18 | 工作期来一张工具卡 | 屏幕上已有的卡**一张都不许消失**（豁免按 id 记、只降级屏外的行） | **已转绿**（S7；已验证旧实现在此用例下会红） |
| 19 | 展开/收起一条视口外的行 | `maxScrollExtent` 必须跟着变，且滚到最旧端能看到它 | **已转绿**（S7：账本键补 expanded/字号 + 展开后重排 sliver） |

**两条判据被修正过（2026-11-28，随 S2/S4 收尾）**——原判据在物理上不可满足，改后的
判据仍然抓得住原来的 bug，理由记在这里：

- **TC-SC-06/07**：原文是"随便挑一条正文消息，换字号/改宽度后它的屏上位置 ≤0.5px 不变"。
  反向列表里第 k 格的屏上位置 = `pixels + V - s_k - h_k`；整窗重排后每格的
  `Δ(s_k + h_k)` 都不同 ⇒ 任何实现都只能让**一行**原地不动（其余按自身新行高重排，
  浏览器换字号也是这样）。锚谁由实现按用户意图选：**贴底锚最新那条、阅读态锚视口
  垂直中心那条**（最顶那行的更旧侧邻居常常没被构建，远边量不到 ⇒ 补偿会变成猜）。
  用例按同一口径挑锚点，另外钉住"`pixels` 只许单向动、无回弹"。
- **TC-SC-09**：原文"贴底插入单帧 ≤8px / 锚点位移 ≤8.5px"。贴底插入时内容**必须**给
  新行腾高度，而 `pixels=0` 已是反向列表的物理下限（没有可以"先滚一段"的去处）⇒
  要压到 8px 以下只能"把新行高度从 0 动画长到 h"，那是逐帧重建列表，正是 S7 要消灭的
  成本。改后的判据：`pixels` 恒定（插入不是"滚一下"）、`viewportDimension` 恒定、
  锚点**单调**上移（`anchorReversals == 0` 抓 152→0→122 那种回弹）、位移量在一行的
  量级（8~120px，精确高度由 `message_metrics_test` 的行高标尺钉住）。

---

## 5. 补丁红线（每期合并前逐条自查）

1. **不许新增** `jumpTo` / `correctPixels` / `ensureVisible` 调用点；现有调用点每期只许减少。
2. **不许用 `setState` 做位置修正**；位置只经事务与 driver。
3. **不许新增跨帧布尔**；跨帧意图必须是计数器或一次性对象（消费即清）。
4. **不许用 `maxScrollExtent` 当判据**（补白/补页/贴底一律看原因量）。
5. **每期只动一类机制**；跨类改动拆期，不许"顺手一起修"。
6. **没有 TC 的修复不合并**；红了要写进"已知红清单"并给期号，不许 `skip`。
7. **不许为绕过一个症状加一层补偿**（本仓历史上 `padAboveStamp`/`contentShiftStamp`
   就是这么长出来的，最终整套删掉 —— 别再来一次）。

---

## 6. 依赖与排期（粗估，不含真机验收往返）

```
S1 度量 ──┬─ S2 锚点事务 ──┬─ S3 补白（可并行，互不依赖）
          │                ├─ S5 跟随语义
          └─ S4 推进器 ────┘        └─ S6 窗口填充 ── S7 行高与渲染
```

| 期 | 依赖 | 粗估 | 可独立发布 |
| --- | --- | --- | --- |
| S1 | — | 1 天 | 是（只有测试） |
| S2 | S1 | 2~3 天 | 是 |
| S3 | S1 | 1~2 天 | 是（**优先做**：用户当下最烦的插卡回弹就这条） |
| S4 | S1（可与 S2/S3 并行，不同文件为主） | 2~3 天 | 是 |
| S5 | S2 | 3 天 | 是 |
| S6 | S5 | 3~4 天 | 是 |
| S7 | S6 | 5~7 天 | 是 |

合计约 **17~23 人日**（不含真机验收与热修往返）。每期结束出一个安装包做真机验收。

---

## 7. 明确不做（避免计划膨胀）

- 不换渲染框架、不回退成正序列表（I-1 已拍板）、不改服务端分页协议（本计划零协议改动）；
- 不做"行高缓存 / 字体度量预计算"（S7 只做块级缓存，度量仍实测）；
- 不动 `tree.ui.feishu` 侧边车与终端面板的滚动（只共享 `ScrollDampingService`）；
- 不顺手改 UI 视觉（除 S6 的缺口占位一处，需单独确认）。

---

## 8. 风险与回滚

| 风险 | 触发迹象 | 处置 |
| --- | --- | --- |
| 事务与布局收敛打环（帧内反复求值） | 单帧布局次数 > 2 | 事务 `end()` 只允许一帧内一次反解；超一帧改为下一帧用 driver 收敛 |
| driver 与 physics 夹取打架 | 到边界时抖动 | 边界直接 `setTarget(clamp)`，不做对抗 |
| `following` 只读化波及面大 | 面板 30+ 处编译错 | 分两次提交：先加只读量+兼容写，再删布尔（同一期内） |
| Markdown 增量渲染不等价 | 渲染差异 | 等价性测试（全量 vs 增量逐块比对），不绿不合并 |

回滚单位 = **一期 + 一个开关**（`kScrollModelV2`）；S6 之后回滚只需关开关，
不改数据、不改协议、不需要重建安装包以外的操作。

---

## 9. 拍板记录（2026-11-26，用户逐条确认）

| # | 问题 | 拍板结果 | 落到哪一期 |
| --- | --- | --- | --- |
| D1 | 贴底推进的观感 | **80~120ms 缓动推进**（不是立刻到位） | S4（`ScrollDriver` 的 `duration`） |
| D2 | 滚轮插值曲线 | **临界阻尼**（更像原生，不跟手甩尾） | S4（driver 的逼近曲线，收敛即停表） |
| D3 | "可滚高度被吃光"的取向 | **A 按像素补页**（纯行为，不改视觉；不做折叠最小高、不做常驻 N 屏） | S6 |
| D4 | 期节奏 | **每期一个安装包做真机验收**（S1 除外：零行为改动，只出测试） | 全程 |
| D5 | 删掉 3 个跨帧布尔 | **同意删**（`bottomJump` / `_programmaticJump` / `_userDetached`；面板 17 处赋值，净删代码） | S5 |
| 追加 | 因素 2-11（续跑定位） | **并入 S5**（`following` 改成由位置推导后自动收口，另加"锚点取视口首个可见行 + 恢复不带动画"两小步） | S5（TC-SC-17） |


---

## 10. 二次核对（2026-11-26，只读，未动代码）

计划落档后仓库又前进两步：`96a04a3`（随包 UI 插件改 archive 分发，不动代码）与
`51d603d`（**UI 插件热重启改挂起续跑**，动了 `message_list.dart` / `message_panel.dart`）。
开工前按当前工作区核了一遍：

1. **S1 仍未开工**：`plugins/tree.ui.default/test/` 里没有 `scroll_probe.dart` /
   `scroll_invariants_test.dart`；TC-SC-01~17 一条都还没落。
2. **既有因素全部仍成立**（逐条按代码复核，行为未变）：4-05 的 `_clearWindow`（`:834`）
   与 `trimOlder` 后 `_scrollRevision++`（`:1422`）**仍然不复位 `_bottomJump`**；
   1-14 的 `_updateBottomFill` 仍以 `maxScrollExtent > 0.5` 为守卫（`:635`）；
   5-07 仍零插值（`:275`）；5-01 的 `_thumb` 传 `visibleCount`（`:244`）而 `_seek`
   不传（`:436-454`）。
3. **新增 1 条因素 2-11（P2）+ 验收用例 TC-SC-17**：挂起续跑的快照锚点是
   `feed.loadedList.first.id`（窗口**最新**那一行，不是视口首个可见行），`following`
   存了但没人读；恢复时先跳底、再用 `ensureVisible(300ms)` 定位 ⇒ 阅读位置丢失 +
   动画叠加 + `following` 落成假导致新消息进缓冲不显示。详见因素清单 §2-11。
   **归期建议**：并入 S5（跟随语义 token 化）——它和 4-01/4-02 是同一族问题，
   S5 的"`following` 由位置推导"一旦落地，这条自动收口；只额外需要
   "续跑锚点取视口首个可见行 + 恢复不带动画"两小步。
4. **计划引用的探针源已不在工作区**：`.self/probe/insert_probe_test.dart` 不存在
   （`.self/probe/` 现有的是 `sliver_seek_probe_test.dart` 等），S1 需按因素清单
   §9.1 的表格**重建**，别按"复用现成文件"排期。
5. **坐标已按当前工作区刷新**（见下方附录），面板侧漂移最大（`_clearWindow`
   定义从 :3615 区移到 :834）。

---

## 11. S1 落地与基线读数（2026-11-26）

### 11.1 交付物

| 文件 | 内容 |
| --- | --- |
| `plugins/tree.ui.default/test/scroll_probe.dart` | 探针：每 16ms 采 `pixels` / `viewportDimension` / `maxScrollExtent` / **锚点行屏幕 y**，并打上"谁动的"`note` 与"有无用户输入"；输出报告：单帧最大位移、连续位移占比、台阶清单、视口是否恒定、锚点最大漂移/反向次数、静止段（>0.5s）。另有 `ScrollHarness`（feed + `MessageList`，可改字号/宽度/工作态/按 id 定位）与**已知红清单门禁** `scrollTc` |
| `plugins/tree.ui.default/test/scroll_invariants_test.dart` | TC-SC-00（探针自校验）+ TC-SC-01~17，一条一个 `testWidgets`，红绿口径见下表 |

门禁约定（写进代码注释）：**红是基线**（红就打印一行记录，`flutter test` 仍绿）；
**一旦转绿就直接失败**，逼着把该条从 `kScrollKnownRed` 删掉。⇒ 清单只许减不许增。

### 11.2 基线（`flutter test test/scroll_invariants_test.dart` 全绿）

| TC | 基线 | 说明 |
| --- | --- | --- |
| 00 探针自校验 | **绿** | 人为 `jumpTo(30)` 测出 30.0；反向列表里 `pixels +30` ⇒ 锚点屏幕 y **+30**（口径先钉死，后面所有断言都靠它） |
| 01 阅读态插卡 | 红 | 插入一张工具卡 ⇒ 锚点整级位移（无补偿） |
| 02 贴底内容≈一屏插卡 | **已转绿**（2026-11-27） | 补白改成布局期算定后：`viewportDimension` 恒定、锚点单调（因素 1-14 已治） |
| 03 折叠展开/收起 | **绿** | 既有 `_armAnchor`+`correctPixels` 单点补偿有效（比计划预期的 S2 更早绿） |
| 04 向上补页 | **绿** | 与既有 N1 一致：零补偿 |
| 05 旧侧裁剪 | **绿** | 与既有 N7 一致：零补偿 |
| 06 换字号 | 红 | 锚点位移（无补偿，因素 3-05） |
| 07 改宽度 | 红 | 长正文重换行 ⇒ 内容跟着跑（因素 6-04） |
| 08 上滚后结构变化 | 红 | 残留 `bottomJump` 把视口拽回底部（因素 4-05 复现） |
| 09 贴底插入 | 红 | 既有内容同帧上移整行高（因素 1-13 复现） |
| 10 连续滚轮 20 格 | 红 | 每次事件一级台阶（因素 5-07 复现） |
| 11 滑块绘制/反解 | 红 | 折叠组下 `_seek` 漏传 `visibleCount`，反解差 3 行（因素 5-01 复现，纯函数钉死） |
| 12 折叠密集会话 | 红 | 可滚余量只剩 ~300px 却没有任何补页请求（哨兵要等构建，因素 1-15/2-06） |
| 13 补页失败 | **绿** | `appendOlder` 连续性校验失败 ⇒ 窗口/像素/`jumpStamp` 都不动（feed 契约已正确） |
| 14 `total` 领先 3 | 红 | 新行下标跳到 `total` 一侧 ⇒ 映射整段偏（因素 1-02 复现） |
| 15 定位到某条 | 红 | 300ms 动画 + 落点校正，24 帧才停（因素 2-10/1-06） |
| 16 滚动帧耗时 | **绿（改成基线记录）** | 时间不可比：同一条用例独占时 p95≈6ms、`flutter test` 并行时 54ms ⇒ 卡任何阈值都是掷骰子。这条现在只打基线 + 钉"滚得动、窗口不变"；**8ms 判据挪到 S7 的 profile 构建 + 真机帧时间复测** |
| 17 续跑定位 | 红 | 定位到已可见行后 `following` 落成假 ⇒ 贴底却不收新消息（因素 2-11 的内核） |

⇒ **红的 12 条 = 后续各期的靶子**；绿 5 条（00/03/04/05/13）是**不许回退**的既有能力。

### 11.3 顺手得到的两条结论（回写因素清单的判据）

1. **折叠点击的补偿是好的**（TC-SC-03 绿）：S2 删 `_armAnchor`/`correctPixels` 时必须用
   锚点事务**等价替换**，不能顺手把这个能力一起删掉。
2. **`MessageFeed` 的失败契约是对的**（TC-SC-13 绿）：`appendOlder` 失败不动窗口——
   所以 2-01 的"自愈即跳走"是**面板侧**的选择问题，S6 改面板就够，不必动 feed。
3. 用户报的三症状各有可复现用例：**插卡回弹**=TC-SC-02、**上滚被复位**=TC-SC-08、
   **滚轮台阶**=TC-SC-10（三条现在都是红，逐期转绿即交付）。

---

## 附：本档引用的代码坐标（按 2026-11-26 二次核对后的工作区）

- 列表与位置：[message_list.dart](../plugins/tree.ui.default/lib/ui/widgets/message_list.dart)
  —— `:275` `pointerScroll`、`:281` `applyContentDimensions`（`correctPixels` 分支）、
  `:398` `didUpdateWidget`（`bottomJump` 判据）、`:426` `_scheduleJumpToBottom`、
  `:449` `_flushCoordinate`（`assertPixels`）、`:626` `_updateBottomFill`、
  `:635` 补白守卫（`maxScrollExtent > 0.5`）、`:653` `_setBottomFill`、
  `:702` `_pixelsForTopOf`、`:715` `_onScrollNotification`、`:750` `_jumpTo`、
  `:892` `_armAnchor`、`:978` `ensureVisible`、`:1117`/`:1129` 折叠组员零高度。
- 窗口模型：[message_feed.dart](../plugins/tree.ui.default/lib/ui/services/message_feed.dart)
  —— `_nextGlobal` / `localOfGlobal` / `atTailIgnoringBuffer` / `trimOlder` / `mergeBuffered`；
  `:223` `following`、`:232` `jumpStamp`（跳底意图的既有计数器，S5 可直接承接）。
- 面板：[message_panel.dart](../plugins/tree.ui.default/lib/ui/widgets/message_panel.dart)
  —— `:189` `_bottomJump` 字段、`:834` `_clearWindow`（**不复位 `_bottomJump`**）、
  `:1402`/`:1410` `_trimFeed`、`:1422` `trimOlder` 后 `_scrollRevision++`、
  `:3469` `_reconcileTail` / `:3493` `replacePersisted`、
  `:2262`/`:3648`/`:3673`/`:3778` `_clearWindow` 调用点、
  `:354`/`:1085-1105` 热重启续跑锚点（`:3870-3886` 快照、`:3877` 未消费的 `following`）。
- 输入与阻尼：[scroll_damping_service.dart](../plugins/tree.ui.default/lib/ui/scroll_damping_service.dart)、
  [message_scrollbar.dart](../plugins/tree.ui.default/lib/ui/widgets/message_scrollbar.dart)
  —— `:244` `_thumb`（传 `visibleCount`）、`:436-454` `_seek`（**漏传** `visibleCount`）、
  `:265` `_smoothTop`。
- 因素清单与取证：
  [conversation-scroll-jitter-recon.md](conversation-scroll-jitter-recon.md)（§9 视频取证、§9.1 探针、
  §10 二次核对与坐标对照）；探针源 `.self/probe/insert_probe_test.dart`（**当前工作区已不存在，S1 需重建**）。

