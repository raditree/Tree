# 修复 agent 运行时会话级隔离（停止 / 状态 / 临时员工）Spec

## Why
应用刚从「单会话」切到「多会话并行」，但 agent 运行时里仍有多处状态只按 `agent_id` 记账：停止按钮会停掉同一 agent 的**所有**并行会话，排队消息与待答提问也被一并作废；会话收尾的空闲判定看的是 agent 聚合状态；临时员工（`sub_…`）的停止入口因只按 agent 查表而 404。用户实测「停止 A 会话，并行的 B 会话也被停掉」，临时员工同样被跨会话牵连。

## What Changes
- 停止语义拆成两档：**会话级**（默认，UI 停止键）与 **agent 级**（删除 agent / 团队成员窗口等无会话上下文的场景）。
- 排队任务代次（epoch）从 `agentId` 改为 `agentId|sessionId`，停止某会话不再作废兄弟会话的排队消息。
- 待答提问按「会话 + 该会话内的临时员工 id」取消，不再按 agent 全量取消。
- 会话收尾的空闲判定改用 `isSessionRunning`（当前会话），不再被兄弟会话的 `isRunning` 拖住。
- 手动压缩的「正在运行」闸门改为按会话判定。
- `POST /api/agents/{id}/cancel` 正式使用 `session_id`；`sub_…` 收件人可被停止（按名册解析归属会话，404 问题消失）。
- 临时员工停止会连带停掉它在本会话内的下级临时员工。
- `tool_runs` 的「可见 / 可关闭」对**同 agent 与其临时员工**按会话隔离（团队成员是跨会话的独立 agent，维持既有口径）。
- 前端停止请求携带当前会话；提问卡片按「当前 agent + 当前会话」过滤，去掉全局单闸 `_asking`。
- 临时员工提问的归属改写到会话主人（`agent_id` / 卡片落库归主人，`subagent_*` 保留它自己的身份），前端因此既能按 agent 过滤、又能在主人会话里看到并作答。

## Impact
- Affected specs: agent 消息机（AC-2 / C3 / C8）、per-session 状态（2026-11-25）、临时员工名册（跨会话不保留）、手动压缩、`tool_runs`。
- Affected code:
  - `plugins/tree.agent/lib/src/agent/conversation_service.dart`（`cancelAgent:811-835`、`_epoch:317-318`、`_cancelQueuedMessages:2444-2471`、`_drainMessages:2351-2410`、`_enqueue:2552-2587`、`_submitInbound:2240-2299`、`_enqueueResumed:619-636`、`handleStop:797-803`）
  - `plugins/tree.agent/lib/src/agent/question_broker.dart`（`cancelForAgent:257-264`）
  - `plugins/tree.agent/lib/src/runtime/agent_runtime.dart`（`cancel:688-731`、`_agentCompact:1757-1775`）
  - `plugins/tree.agent/lib/src/delegate.dart`（cancel 路由 `967-983`、compact 路由 `509-533`）
  - `plugins/tree.agent/lib/src/tool/tool_runs_scope.dart`（`listVisible:36-46`、`closeVisible:48-79`）
  - `plugins/tree.agent/lib/src/store/subagent_registry.dart`（`handle:94`、`records:86-91`）
  - `plugins/tree.ui.default/lib/io/api_service.dart`（`cancelAgent:2598-2605`）
  - `plugins/tree.ui.default/lib/ui/widgets/message_panel.dart`（`_handleStop:2079-2100`、`_handleAskUserQuestion:1985-2034`）

## ADDED Requirements

### Requirement: 会话级停止
系统 SHALL 支持「只停止某 agent 在指定会话里的工作」，且不影响同一 agent 的其它并行会话、也不影响其它 agent。

#### Scenario: 停止 A 会话，B 会话继续
- **WHEN** 同一 agent 的会话 A、B 同时在跑，用户对 A 按停止（请求携带 `session_id=A`）
- **THEN** A 的在途轮次被取消并收到「已停止本轮生成」提示，B 的轮次继续跑完并正常收尾

#### Scenario: 停止 A 会话不级联团队成员
- **WHEN** TOP agent 在会话 A 有在途轮次、并已派活给团队成员
- **THEN** 会话级停止只取消 TOP 在 A 的轮次与它在 A 召的临时员工；团队成员（跨会话的独立 agent）不被停止

#### Scenario: 停止临时员工视角
- **WHEN** 用户在临时员工视角按停止，请求收件人是 `sub_…` 且带当前会话 id
- **THEN** 只停止该临时员工（含它在本会话内的下级）在当前会话的轮次；不返回 404，也不影响会话主人或其它会话

### Requirement: 会话级取消副作用
系统 SHALL 让「停止」的副作用（作废排队 task、取消待答提问、代次递增）限定在目标会话内。

#### Scenario: 兄弟会话排队消息不被作废
- **WHEN** 会话 A、B 各有排队 task，用户停止 A
- **THEN** A 的排队 task 被标 `cancelled`，B 的排队 task 仍按序执行

#### Scenario: 兄弟会话提问不被取消
- **WHEN** 会话 A、B 各有一个待答提问（含临时员工提问），用户停止 A
- **THEN** 只取消 A（含 A 会话内临时员工）的提问，B 的提问保持待答

### Requirement: 工具运行按会话隔离
系统 SHALL 让 `tool_runs` 的列表与关闭对「本 agent 与它的临时员工」只看本会话的运行，拒绝跨会话关闭。

#### Scenario: 跨会话关闭被拒绝
- **WHEN** agent 在会话 A 调用 `tool_runs action=close`，handle 指向它在会话 B 的运行
- **THEN** 返回 `isError: true` 的可读拒绝原因，B 的工具运行不受影响

## MODIFIED Requirements

### Requirement: 会话收尾的空闲判定
`_drainMessages` 在一轮排空后 SHALL 按 `isSessionRunning(agentId, sessionId)` 判定是否把**该会话**迁到 `idle`；兄弟会话仍在跑不得阻止本会话变空闲。

### Requirement: 手动压缩的运行闸门
手动压缩（REST `POST /api/agents/{id}/compact` 与工具 `agent.compact`）SHALL 只在**同会话**有在途轮次时返回 `agent_working`；其它会话在跑不得拒绝本次压缩。

### Requirement: 停止帧的会话字段
`ConversationService.handleStop` SHALL 读取 `session_id` 并走会话级取消（WS `stop` 虽已下线，接口语义保持一致）。

## REMOVED Requirements

### Requirement: agent 级「一刀切」停止的默认语义
**Reason**: 多会话并行下，UI 的停止键代表「停止我正在看的这条会话」，agent 级全停是误伤。
**Migration**: UI 停止键传 `session_id`；无会话上下文的入口（删除 agent、团队成员窗口）继续走 agent 级停止。
