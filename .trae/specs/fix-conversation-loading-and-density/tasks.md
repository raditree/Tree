# Tasks

> 每批改动后跑门控：`dart analyze`（tree.agent / tree_protocol）→ 受影响包 `dart test`
> → `tree_protocol` 访问控制用例 → UI 改动跑 `flutter analyze` / `flutter test`
> （tree.ui.default）。涉及视觉的刀再跑一次实机截图核对。
>
> 每刀一个 commit；未通过门控不进下一刀。

- [x] Task 1: 后端显示单元与组摘要（tree.agent）
  - [x] SubTask 1.1: `conversation_store` 新增 `conversationUnits(...)`：把
        `db.displayRows` 按 seq 顺序合成单元——连续 `kind in {tool, thinking}` 合并为
        `run` 单元（`unit_id=run:<fromSeq>-<toSeq>`、`from_seq`/`to_seq`、
        `tool_count`/`thinking_count`/`tool_counts_by_name`/`anchor_id`），其余行各自为
        `message` 单元（`unit_id=msg:<id>`）；单条工具也成 run 单元
  - [x] SubTask 1.2: unit 分页支持 `limit` / `before=<unitId>` / `at=<messageId>` /
        `from=<unitIndex>`；`total`/`offset`/`has_more` 以单元计；字节预算沿用
        `kHistoryPageByteBudget`；`view=main` 先过滤 subagent 行再分组
  - [x] SubTask 1.3: 新增 `GET /api/conversations/{agentId}/runs/{runId}`：解析
        `run:<fromSeq>-<toSeq>`，按 seq 区间分页返回组员显示行（`offset`/`limit`/
        `has_more`），只回显示行，参数/结果仍为空默认值
  - [x] SubTask 1.4: `delegate` 注册两条新 GET；非法 `runId` / 不存在区间返回 404 或
        空页并带可读 `detail`，不抛 500
  - 验证：`dart analyze`（tree.agent）；`dart test`（新增
    `test/conversation_units_test.dart`：单条成组、跨页组、`before`/`at`/`from`、
    `view=main`、字节预算、组员分页、非法 runId）

- [x] Task 2: 协议与访问控制（tree_protocol）
  - [x] SubTask 2.1: `ApiPaths` 增加 `conversationUnits` 与 `conversationRun` 常量
  - [x] SubTask 2.2: `ApiPaths.allowed` 增加
        `GET /api/conversations/{agentId}/units` 与
        `GET /api/conversations/{agentId}/runs/{runId}`
  - 验证：`dart analyze`；`dart test`（tree_protocol 访问控制全量；新增两条路由的
    allow/deny 用例）

- [x] Task 3: UI 单元模型与 visualRow（tree.ui.default）
  - [x] SubTask 3.1: 新增 `RunSummary`（`runId`、`fromSeq`/`toSeq`、`toolCount`、
        `thinkingCount`、`toolCountsByName`、`anchorId`）；`FeedRow` 增加可选
        `RunSummary? run`、`int span`、`String unitId`；`MessageFeed` 增加 unit 模式的
        `resetTailUnits` / `appendOlderUnits` / `trimOlderUnits` 与 `oldestUnitId` /
        `newestUnitId` 游标，raw 模式字段保持
  - [x] SubTask 3.2: `ApiService` 增加 `getConversationUnits(...)`（`sessionId`、
        `mainOnly`、`limit`、`before`、`atId`、`from`），返回独立的 `UnitPage`
        （`units` / `total` / `offset` / `hasMore`，offset/total 以单元计）；
        遇到 404/405 一次性回退 raw（不落盘开关）
  - [x] SubTask 3.3: `MessageList` 增加 `_visualRows` 投影：`message` 行、`run` 行、
        哨兵；`itemCount = trailingCards + visualRows.length + 1`；raw 模式下按
        `_groupableRaw` 本地合成 run 行；折叠组只占 1 个子项，移除零高度成员路径
        （unit 模式走 visualRow；raw 模式保留原零高度兼容路径以守住既有滚动断言）
  - [x] SubTask 3.4: `_buildItem` 改为按 visualRow 取行；`CollapsedRunRow` 从
        `RunSummary` 取计数；`_runAt` / `_runCache` 删除或只保留 raw 模式兼容
  - [x] SubTask 3.5: `MessagePanel` 主对话页首屏/补页切 unit；`_loadOlder` 改用
        `oldestUnitId` 做 `before`（不再用 `oldestIndex`）；`_trimFeed` 按可视单元/像素；
        真正执行 `kMessageFeedMaxUnits`
  - [x] SubTask 3.6: `onWindowChanged` 拆成 visual 下标与单元游标两套；
        `MessageScrollbar` 按 `firstVisual` / `lastVisual` / `totalVisual` 算几何；
        `_pixelsForTopOf` 只按 visualRow 算
  - 验证：`flutter analyze`；`flutter test`（新增 `visual_row_test.dart`：
    500 条折叠工具首帧构建数 O(可视行)、unit 分页连续性、滑块/预取口径）；
    现有 `scroll_invariants_test` / `message_collapse_test` / `message_metrics_test`
    全量通过

- [x] Task 4: 按需展开与锚点（tree.ui.default）
  - [x] SubTask 4.1: `ApiService.getRunMembers(runId, sessionId, offset, limit)`；
        `MessagePanel` 收到 `onLoadRun` 时按页拉组员，缓存到该 `RunSummary`
        （不建全局缓存）
  - [x] SubTask 4.2: `MessageList` 展开 run 行时：控制条钉住、组员向下插入；
        组员加载中显示"加载中"行，失败显示"加载失败，点击重试"，
        还有更多时显示"加载更多"
  - [x] SubTask 4.3: 收起时移除组员 visualRow 并释放组员显示行；展开/收起走
        锚点事务（`_armVisualRunAnchor` 按 runId 在布局期重新找控制条 + 布局后
        像素校正），控制条上方零位移
  - [x] SubTask 4.4: 按消息 id 定位（`at=`）落在 run 单元内部时，定位到控制条并
        自动展开到该组员（`revealRunId` + 面板按页翻组员；找不到时退回控制条）
  - 验证：`flutter analyze`；`flutter test`（`visual_row_test.dart` 覆盖
    展开组员/本地实时折叠/控制条零位移；`message_panel_units_test.dart` 覆盖
    展开 500 条只拉一页、按消息 id 定位到 run 内部）

- [ ] Task 5: 滚轮、高度账本与密度（tree.ui.default）
  - [ ] SubTask 5.1: `ScrollDriver._onTick` 的 `done` 改为"到达目标
        （`|target-next| ≤ 0.5`）才完成"；时长到了但未追上时继续跑，直到追上或到边界
  - [ ] SubTask 5.2: 展开组高度只计一次控制条；`_pixelsForTopOf` / `_averageHeight`
        只按 visualRow，排除已收起组员的旧实测高度
  - [ ] SubTask 5.3: `RowStyle.rowPadV` 2→4、`gapTool/gapThinking` 4→6（或只对展开
        组员生效）；长展开组每 20 条一条细分隔/二次折叠；`kWorkingTailExempt` 降到 1~2
  - [ ] SubTask 5.4: 更新受影响的标尺/滚动断言与快照；实机截图核对展开 50 条工具
  - [ ] SubTask 5.5: 实机核对用户所指的"工具卡片"：确认运行版本与区域；
        若确为工具行卡片壳，按 RENDER M1 纯文本口径修复并补视觉测试；
        若指向引用块 / 用户气泡 / 右侧详情，记录为独立问题，不混进本刀
  - 验证：`flutter analyze`；`flutter test`（`real_session_soak_test` REAL-05 位移
    误差 ≤5%；`scroll_invariants_test` 全量；新增密度断言）；实机截图

- [ ] Task 6: 回归与收口
  - [ ] SubTask 6.1: 500 条折叠工具历史窗口：折叠态 feed 只有 1 条 run 单元；
        首帧不构建 500 个空盒子；无输入 20 帧内补页 ≤1
  - [ ] SubTask 6.2: 最旧端长 run：补页后可以继续向上滚；滑块与像素一致
  - [ ] SubTask 6.3: 展开 500 条：只拉第一页、控制条零位移、加载更多、收起释放
  - [ ] SubTask 6.4: 队友窗口 raw 模式与实时增量回归；主/队友窗口切换无重复/丢行
  - [ ] SubTask 6.5: 旧 `/api/conversations/{agentId}` 端点回归（消息数、历史页、
        提问卡片定位）
  - 验证：`dart analyze` / `dart test`（tree.agent、tree_protocol）；
    `flutter analyze` / `flutter test`（tree.ui.default 全量）；实机会话截图

# Task Dependencies

- Task 2 依赖 Task 1（路由常量/路径先定）
- Task 3 依赖 Task 1 + Task 2（unit 端点与 ACL）
- Task 4 依赖 Task 3（visualRow / run 单元模型）
- Task 5 依赖 Task 3（visualRow 下标）；SubTask 5.3 可在 Task 4 后独立调
- Task 6 依赖 Task 1~5
- 若需要先止血，可单独先做 SubTask 5.1（`ScrollDriver`）与 Task 3.5 的
  `kMessageFeedMaxUnits` 硬上限；但假顶端的完整修复仍依赖 Task 1~4。
