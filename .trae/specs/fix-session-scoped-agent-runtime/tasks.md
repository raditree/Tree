# Tasks

> 每批改动后跑门控：`dart analyze`（tree.agent）→ `dart test`（tree.agent）→ `flutter analyze` / `flutter test`（tree.ui.default 涉及前端时）。

- [x] Task 1: 后端取消作用域下沉到会话（ConversationService）
  - [x] SubTask 1.1: `_epoch` 键由 `agentId` 改为运行键 `agentId|sessionId`；`_submitInbound` / `_enqueueResumed` / `_enqueue` 入队时按运行键取代次，`_drainMessages` 按运行键比较
  - [x] SubTask 1.2: 新增 `cancelSession(agentId, sessionId)`：只取消该会话内「本 agent + 本会话临时员工（含下级）」的在途令牌、只作废该会话的排队 task 与代次；`cancelAgent(agentId)` 保持 agent 级（全会话），两者共用内部实现
  - [x] SubTask 1.3: `_cancelQueuedMessages` 支持会话过滤（本会话键 + 本会话临时员工键）
  - [x] SubTask 1.4: `QuestionBroker` 新增按「agent id 集合 + 会话」取消的入口，`cancelAgent` / `cancelSession` 分别调用；`cancelForAgent(String)` 保持兼容
  - [x] SubTask 1.5: `_drainMessages` 收尾改用 `isSessionRunning`；`handleStop` 读取并传递 `session_id`
  - 验证：`dart analyze`；`dart test`（`test/message_machine_test.dart`）

- [x] Task 2: 取消入口支持临时员工与压缩闸门（AgentRuntime / delegate）
  - [x] SubTask 2.1: `AgentRuntime.cancel` 先识别 `sub_…`：按名册解析归属会话（必要时按会话装载名册），只停该临时员工及其本会话下级，返回 C-08 同形摘要，不再 404
  - [x] SubTask 2.2: `sessionId` 非空时只走 `conversation.cancelSession`，**不**级联团队成员；`sessionId` 为空时保持既有 agent 级 + 团队级联
  - [x] SubTask 2.3: 空闲回包补 `session_id` / `session_running:false`，避免前端残留「工作中」
  - [x] SubTask 2.4: compact 的两条入口（delegate REST 路由、`_agentCompact`）改用 `isSessionRunning(agentId, 归一会话 id)`
  - 验证：`dart analyze`；`dart test`（新增取消/压缩用例）

- [x] Task 3: 前端停止请求携带会话（tree.ui.default）
  - [x] SubTask 3.1: `ApiService.cancelAgent(agentId, {String sessionId = ''})` 把 `session_id` 放进请求体
  - [x] SubTask 3.2: `message_panel._handleStop` 传当前会话 id（临时员工视角同样传）
  - 验证：`flutter analyze`；`flutter test`（消息面板相关用例）

- [x] Task 4: 前端提问卡片按 agent + 会话过滤
  - [x] SubTask 4.1: `_handleAskUserQuestion` 入口先判 `_isForCurrentAgent` 与 `_isForCurrentSession`
  - [x] SubTask 4.2: 移除全局单闸 `if (_asking) return;`（同一会话本就串行提问），避免并行会话的提问被丢弃
  - 验证：`flutter analyze`；`flutter test`

- [x] Task 5: `tool_runs` 会话隔离
  - [x] SubTask 5.1: `listVisible` 对「本 agent 与其临时员工」只看 `run.sessionId == 当前会话`（团队成员维持既有跨会话口径）
  - [x] SubTask 5.2: `closeVisible` 对上述归属做同样的会话校验，跨会话关闭返回可读拒绝
  - 验证：`dart analyze`；`dart test`（tool_runs 相关用例）

- [x] Task 6: 回归测试
  - [x] SubTask 6.1: 消息机用例：A/B 两会话并行，`cancelSession(A)` 后仅 A 的排队 task 被作废、A 的轮次取消、B 正常跑完
  - [x] SubTask 6.2: 临时员工用例：A 会话内临时员工轮次只被 A 的停止取消；`cancelAgent` 仍能跨会话全停
  - [x] SubTask 6.3: 提问用例：只取消目标会话（含其临时员工）的待答提问
  - [x] SubTask 6.4: 压缩闸门用例：B 会话在跑不阻塞 A 会话的手动压缩
  - 验证：`dart test`（tree.agent 全量）

# Task Dependencies
- Task 2 依赖 Task 1（`cancelSession` / 提问取消新入口）
- Task 3 / Task 4 相互独立，可并行；Task 5 独立
- Task 6 依赖 Task 1、Task 2、Task 5
