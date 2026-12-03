# 修复对话页加载与展开密度 Spec

## Why

默认 UI 中栏对话页在长工具会话上有三类现场问题（2026-12-02 语义修正后）：

1. **假顶端锁死**：向上翻到某个高度后彻底滚不动，视口最上方总是
   `运行命令×N · 编辑×M · 思考×K` 控制条，但真实更旧消息还在后面。
   根因不是高度估算偏小，而是**折叠组只是渲染成零高度**：
   窗口最旧端落在长折叠组内部时，补页只把控制条往更旧挪，可视高度不增加；
   像素预取因此每帧都判定"余量不足"而连锁补页，`maxScrollExtent` 永远停在控制条这一格。
   侦查见 `docs/conversation-loading-and-density-recon.md` §2。
2. **折叠组显示数据被一次性拉进内存**：详情（参数/结果全文）已经懒加载，
   但折叠态仍需要把组内每一条 `ChatMessage` + `preview` 显示行从核心读出来，
   才能算出摘要；组员一多，窗口、`_runCache`、`_itemKeys`、高度账本一起涨。
3. **展开后太密**：展开一组工具后，每个成员都是一条约 25px 的纯文本行，
   50 条工具就是 1250px 的密集行；没有分段、没有呼吸。
   注意：工具行本身已经是纯文本（`TimelineRow`，无卡片壳），问题在**行距/展开密度**。

现有代码把"折叠组"当成渲染层技巧，而不是列表/数据层的第一等单元：
`itemCount` 仍按原始消息条数算，折叠成员靠 `SizedBox.shrink()` 占位；
`kMessageFeedMaxRows=2000` 只有注释、没有执行点；滑块按全局消息下标算几何，
与折叠后的像素高度不是同一把尺。这三件事必须一起改，否则修一个会漏另一个。

## What Changes

- **新增"显示单元"数据契约**：核心 `GET /api/conversations/{agentId}/units`
  按**可视单元**分页；连续的工具/思考显示行合并成一条 `kind: run` 摘要单元，
  带 `unit_id` / `from_seq` / `to_seq` / 工具计数 / 思考计数 / 按工具名计数。
  折叠态只回摘要，不回组员。
- **新增按需展开端点**：`GET /api/conversations/{agentId}/runs/{runId}`
  按 `runId`（`run:<fromSeq>-<toSeq>`）分页返回组员**显示行**；
  参数/结果全文仍走既有详情端点，不进入本端点。
- **UI 引入 visualRow 投影**：`MessageList` 的 `itemCount` 改为
  `trailingCards + visualRows.length + 1`；一个折叠组只占 1 个列表子项。
  折叠组不再产生零高度 child，也不再需要 `_runAt` 每次前后扫整段。
- **UI 主对话页切换到 unit 模式**：`MessageFeed` 支持 `FeedRow.run`（可选摘要）
  与 `span`；主对话页用 unit 端点，队友窗口/实时增量继续走 raw 模式，
  `MessageList` 对两种模式都做 visualRow 投影。
- **展开/收起按需加载 + 锚点事务**：展开时拉组员显示行，控制条钉住不动，
  组员向下展开；收起时移除组员，控制条仍钉住。组员按页加载，不一次拉全。
- **预取/裁剪/滑块统一口径**：预取按可视单元与像素增量；裁剪按可视单元/像素；
  真正执行 `kMessageFeedMaxRows`（改名/改语义为单元上限）；滑块按可视单元算几何。
- **展开态密度调整**：提高行内边距与行间留白，长展开组分段/二次折叠；
  重新评估工作期"屏幕上不折"的豁免（visualRow 下可降到 1~2）。
- **滚轮推进器与高度账本硬化**：`ScrollDriver` 到达目标才完成，不再丢欠账；
  展开组高度只计一次控制条；`_pixelsForTopOf` 只按 visualRow 算。

## Impact

- Affected specs:
  - 会话历史分页/显示行（`docs/subagent-out-of-main-feed-plan.md` §3.1）
  - 滚动模型（`docs/scroll-model-rewrite-recon.md`、`docs/scroll-jitter-fix-plan.md` S1~S7）
  - 渲染口径（`docs/message-render-plan.md` R-D2 / RENDER M1）
- Affected code:
  - `plugins/tree.agent/lib/src/conversation_store.dart`（`conversationPage:37-126`）
  - `plugins/tree.agent/lib/src/store/conversation_db.dart`（`displayRows:142-170`、`displayRowToJson:443-478`）
  - `plugins/tree.agent/lib/src/delegate.dart`（会话路由 `1395-1424`）
  - `packages/tree_protocol/lib/src/api_paths.dart`（`:56-60`、允许路由 `:546-549`）
  - `plugins/tree.ui.default/lib/io/api_service.dart`（`HistoryPage:123-145`、`getConversationHistoryPage:637-715`；新增独立的 `UnitPage`，不复用 `HistoryPage` 的原始行下标语义）
  - `plugins/tree.ui.default/lib/ui/services/message_feed.dart`（常量 `:179-208`、`appendOlder:437-465`、`trimOlder:544-553`）
  - `plugins/tree.ui.default/lib/ui/widgets/message_list.dart`（`itemCount:425-427`、`_runAt:1081-1162`、`_buildItem:1585-1637`、预取 `:732-789`、滑块 `:1555-1565`）
  - `plugins/tree.ui.default/lib/ui/widgets/message_panel.dart`（首屏 `:1035-1047`、`_loadOlder:1337-1382`、`_trimFeed:1462-1480`）
  - `plugins/tree.ui.default/lib/ui/widgets/teammates_window_page.dart`（`:646-681`，raw 模式兼容）
  - `plugins/tree.ui.default/lib/ui/metrics/row_metrics.dart`（`:33-104`）
  - `plugins/tree.ui.default/lib/ui/scroll_driver.dart`（`:154-182`）
- 不改：详情端点、工具/思考的纯文本渲染口径、消息机、会话存储格式。

## ADDED Requirements

### Requirement: 显示单元分页
系统 SHALL 提供按**可视单元**分页的会话历史端点；一个连续的工具/思考段是一个 `run` 单元，
其余消息各自是一个 `message` 单元。

#### Scenario: 折叠组只回摘要
- **WHEN** 一段历史里有 500 条连续工具/思考显示行
- **THEN** unit 端点在该页只返回 1 条 `kind: run` 单元，带完整计数与 `from_seq`/`to_seq`，
  **不返回** 500 条组员显示行

#### Scenario: 单条工具也成组
- **WHEN** 一段里只有 1 条工具显示行
- **THEN** 仍返回 1 条 `kind: run` 单元（`tool_count=1`），与当前 UI 的 `读取×1 >` 口径一致

#### Scenario: 跨页组摘要稳定
- **WHEN** 一个长组横跨两次 `before` 分页
- **THEN** 两次返回的同一个 `run` 单元 `unit_id` 与计数一致；组员只在展开端点里按页返回

### Requirement: 单元分页寻址
unit 端点 SHALL 支持 `limit` / `before=<unitId>` / `at=<messageId>` / `from=<unitIndex>`，
`total` / `offset` / `has_more` 均以**单元**为单位。

#### Scenario: 从旧单元继续补页
- **WHEN** UI 以窗口最旧单元的 `unit_id` 作为 `before` 请求上一页
- **THEN** 返回该单元之前的连续一页；`offset + units.length == 上一页最旧单元下标`

#### Scenario: 按消息 id 定位
- **WHEN** 从提问卡片用 `at=<messageId>` 定位，而该消息在某个 run 单元内部
- **THEN** 返回包含该 run 单元的一页，并在单元里带 `anchor_id` 供 UI 定位到控制条

### Requirement: 按需展开组员
系统 SHALL 提供按 `runId` 分页返回组员**显示行**的端点；组员参数/结果全文仍走详情端点。

#### Scenario: 展开 500 条工具的组
- **WHEN** 用户点开一个 `tool_count=500` 的 run 单元
- **THEN** UI 只请求第一页组员（默认 200 条），控制条位置不动，组员向下出现；
  底部显示"加载更多"直到取完；收起后组员显示行从内存释放

#### Scenario: 展开失败可重试
- **WHEN** 组员端点失败
- **THEN** 控制条下方显示"加载失败，点击重试"，不改变控制条位置、不影响其它行

### Requirement: visualRow 列表
UI SHALL 让列表子项只对应屏幕上会画出来的行；折叠组只占 1 个子项。

#### Scenario: 500 条折叠工具首帧
- **WHEN** 打开一个最旧端有 500 条折叠工具的历史窗口
- **THEN** 列表构建的子项数不随 500 线性增长；`CollapsedRunRow` 1 条；
  不出现 500 个零高度 `SizedBox.shrink`

### Requirement: 假顶端消除
系统 SHALL 让折叠组在列表里占据真实高度，补页后 `maxScrollExtent` 能继续增长，
不再出现"控制条卡顶但更旧消息还在后面"。

#### Scenario: 最旧端是长折叠组
- **WHEN** 视口停在一个 `tool_count=500` 的 run 单元上，服务端还有更旧单元
- **THEN** 补一页后更旧单元出现在控制条上方，`pixels` 可以继续增大；
  **无用户输入**的 20 帧内补页请求 ≤ 1，窗口单元数不无限增长

#### Scenario: 滑块与像素一致
- **WHEN** 视口停在 run 单元上
- **THEN** 滑块位置按单元下标计算，不出现"拇指显示还有很多但滚不动"

### Requirement: 展开态密度
UI SHALL 让展开组内的工具/思考行有足够留白，长组可分段，不出现一堵 25px 行距的墙。

#### Scenario: 50 条工具展开
- **WHEN** 展开一个 50 条工具的组
- **THEN** 行距/分段达到约定可读性（行距 ≥32px 或每 20 条一条分隔）；
  无卡片壳；控制条上方内容零位移

### Requirement: 滚轮推进与高度账本
系统 SHALL 在滚轮推进器里以"到达目标"为完成条件；展开组高度只计一次控制条；
`_pixelsForTopOf` 只按 visualRow 计算。

#### Scenario: 连续滚轮不丢欠账
- **WHEN** 10 格滚轮，阻尼 0.3 / 0.8 / 1.5
- **THEN** 位移与 `24×factor×10` 误差 ≤5%；单帧仍受最大步长约束

#### Scenario: 展开收起高度回环
- **WHEN** 展开再收起一个 200 条工具的组
- **THEN** `maxScrollExtent` 回到展开前；滑块定位与真实位置误差 ≤0.5px

## MODIFIED Requirements

### Requirement: 会话历史首屏与补页
`MessagePanel` 的主对话页 SHALL 使用 unit 端点做首屏/补页；
向上补页 SHALL 以 `oldestUnitId` 为游标，`total` / `offset` / `has_more` 按单元计；
滑块与可见区间 SHALL 使用独立的可视下标（见 §Coordinate Systems）。
队友窗口与实时增量继续使用 raw 模式，`MessageList` 对两种模式都做 visualRow 投影。

### Requirement: 窗口上限
`kMessageFeedMaxRows` SHALL 改名为 `kMessageFeedMaxUnits` 并真正执行：
超出上限时从最旧端淘汰；裁剪半径按可视单元/像素，而不是固定 51 个原始行。
实时 raw 行 SHALL 同样计入可视单元上限，避免长会话边跑边涨。

### Requirement: 工作期豁免
`kWorkingTailExempt` SHALL 在 visualRow 模型下降到 1~2，并依赖锚点事务保证
"屏幕上折叠"零位移；不再靠"屏幕上不折"来避免抖动。

### Requirement: 显示行 JSON
`displayRowToJson` SHALL 保持既有键集不变；run 单元由 unit 端点合成，
不写回 `messages_display` 存储，避免影响旧客户端与迁移。

## REMOVED Requirements

### Requirement: 折叠组员以零高度列表子项占位
**Reason**: 这是假顶端、连锁补页与全量构建的共同根因。
**Migration**: 改用 `kind: run` 单元 + visualRow；折叠态只渲染控制条，展开时再插入组员 visualRow。

### Requirement: 以原始行数作为主对话页分页/滑块口径
**Reason**: 折叠组让"原始行数"与"可视高度"脱钩，滑块与像素互相矛盾。
**Migration**: 主对话页改用单元下标；raw 模式只保留给队友窗口/实时增量。

## Grouping Rule（核心与 UI 必须同口径）

- 在 `view=main` 过滤后的显示行上，按 seq 顺序扫描；
- 一个 `run` = 最长的连续段，段内每行 `kind in {tool, thinking}`，**且属于同一
  `session_id`**（`session_id=all` 时不得跨会话合并）；
- `text` / `notice` / `ask_user_question` / `subagent_report` 等非工具/思考行会断开 run；
- 单条工具/思考也成 run（`tool_count=1` 或 `thinking_count=1`），与当前 UI 的
  `读取×1 >` 口径一致；
- `tool_count` / `thinking_count` 分别计数；`tool_counts_by_name` 按原始 `tool_name`
  聚合，中文短名由 UI 的 `toolLabel` 映射；
- 组摘要按**整段**计算，不按页截断；跨页时 `unit_id` 与计数保持一致。
- unit / run 端点**只服务历史页**：在途工具/思考由实时 WS 作为 raw 行追加，
  不进 run 摘要；落库完成后再由下次 unit 请求合并。

## Data Contracts

### Unit 响应（`GET /api/conversations/{agentId}/units`）

```json
{
  "agent_id": "agt_...",
  "session_id": "ses_...",
  "view": "main",
  "units": [
    {"unit_id": "msg:msg_...", "kind": "text", "message": {"...displayRowToJson...": "..."}},
    {
      "unit_id": "run:1234-1300",
      "kind": "run",
      "from_seq": 1234,
      "to_seq": 1300,
      "message_count": 67,
      "tool_count": 59,
      "thinking_count": 8,
      "tool_counts_by_name": {"read": 3, "bash": 12, "edit": 8},
      "anchor_id": "msg_..."
    }
  ],
  "total": 321,
  "offset": 120,
  "has_more": true
}
```

- `total` / `offset` / `has_more` 以**单元**计。
- `tool_counts_by_name` 用原始 `tool_name`；UI 用 `toolLabel` 映射成中文短名。
- run 单元不写库；每次请求按 `displayRows` 现合成，保证与旧数据兼容。

### 组员响应（`GET /api/conversations/{agentId}/runs/{runId}`）

```json
{
  "run_id": "run:1234-1300",
  "members": [{"...displayRowToJson...": "..."}],
  "offset": 0,
  "total": 67,
  "has_more": true
}
```

- `runId` 解析为 `fromSeq-toSeq`；服务端按 seq 区间取显示行。
- `offset` / `limit` 是组员偏移，不是单元下标；默认 `limit=200`。
- 只回显示行；`tool_arguments` / `tool_result` 仍为空默认值。

## Coordinate Systems

三套下标必须分开，不能再用一套"全局消息下标"同时服务分页、滑块和可见区间：

| 下标 | 定义 | 谁用 |
| --- | --- | --- |
| 原始 seq | 消息落库顺序（agent 全局单调） | run 单元 `from_seq`/`to_seq`、组员端点、详情 |
| 单元下标 | unit 端点分页顺序 | 主对话页向上补页游标（`oldestUnitId` / `unitIndex`） |
| 可视下标 | `visualRows` 的下标（折叠组 = 1） | `ListView.itemCount`、滑块几何、可见区间、预取像素判断 |

- **主对话页补页不再用 `oldestIndex`**：改用 `oldestUnitId`（最旧单元 id）作为
  `before` 游标；单元下标只用于服务端分页，不要求与可视下标一致。
- **滑块只用可视下标**：`MessageList` 向 `MessageScrollbar` 报
  `firstVisual` / `lastVisual` / `rendered` / `totalVisual`；不再拿原始消息下标。
- **实时尾巴**：跟随态新增的消息仍按 raw `FeedRow` 追加到最新端，
  visualRow 投影在本地把连续工具/思考合成临时 run 行；它的可视下标是临时值，
  历史补页只认 `oldestUnitId`，不依赖实时尾巴的编号。重载后由 unit 端点重算。
- 这样主对话页可以同时存在"历史 run 单元 + 实时 raw 行"，不会因为两套编号
  互相污染而出现重复/丢行。

## Rollout / Backout

- 先上后端 unit 端点（旧端点不动），再上 UI unit 模式；
  UI 请求 unit 端点遇到 404/405 时一次性回退 raw 模式，不做持久化开关。
- 后端回滚：删除新路由即可，旧端点与存储不受影响。
- UI 回滚：`ApiService` 改回 `getConversationDisplayRows`，visualRow 仍可服务 raw 模式。
- 观测：记录 unit 页的 `total`/`offset`、run 单元计数、展开请求次数与字节数；
  上线后确认 `kMessageFeedMaxUnits` 未触发异常淘汰。

## Out of Scope

- 不把工具参数/结果全文放进 unit 或 run 端点（详情懒加载保持现状）。
- 不重写 Markdown / 代码块 / 提问卡片。
- 不改会话存储 schema；run 单元是读时合成。
- 不重做渲染口径；但 Task 5.5 的实机核对若确认工具行仍是卡片壳，
  按 `docs/message-render-plan.md` RENDER M1 的纯文本口径修复。
- 不做跨会话/跨 agent 的全局搜索。

## Slices

> 每刀一个 commit，按顺序执行；每刀跑门控：
> `dart analyze` → 受影响包 `dart test` → `tree_protocol` 访问控制用例 → UI 改动跑
> `flutter analyze` / `flutter test`；涉及视觉的刀再跑一次实机截图核对。

1. **S1 后端显示单元（tree.agent + tree_protocol）**
   - `conversation_store` 增加 unit 合成与分页；`delegate` 加 `/units` 路由；
     `/runs/{runId}` 组员端点；`api_paths` 注册两条 GET；ACL 用例。
   - 旧 `/api/conversations/{agentId}` 行为不变。
2. **S2 UI visualRow + unit 消费（tree.ui.default）**
   - `RunSummary` / `FeedRow.run` / `span`；`ApiService.getConversationUnits`；
     `MessagePanel` 主对话页切 unit；`MessageList` visualRow 投影；
     预取/裁剪/滑块按单元；`kMessageFeedMaxUnits` 执行；raw 模式保留。
3. **S3 按需展开 + 锚点**
   - `ApiService.getRunMembers`；展开/收起事务；加载中/失败/加载更多；
     控制条钉住、组员向下展开；收起释放组员显示行。
4. **S4 滚轮与密度硬化**
   - `ScrollDriver` 到达目标才完成；高度账本 run-aware；
     `RowStyle` 行距调整；长展开组分段/二次折叠；`kWorkingTailExempt` 降到 1~2；
     视觉回归与实机截图。

## Acceptance

见 `checklist.md` 与 `tasks.md`。核心验收：
- 500 条折叠工具的历史窗口：折叠态 feed 只有 1 条 run 单元；首帧不构建 500 个空盒子。
- 最旧端是长 run 时：补页后可以继续向上滚，无输入 20 帧内补页 ≤1。
- 展开 500 条组：只拉第一页组员，控制条零位移，可加载更多，收起释放。
- 10 格滚轮在 0.3/0.8/1.5 下位移误差 ≤5%。
- 展开 50 条工具：行距/分段达到约定可读性，无卡片壳。
