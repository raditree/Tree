# 计划：临时员工消息**不进主消息流**（SUB-FEED-OUT）

> 状态：**已实施（S1~S5 全部落地，2026-11-29）**。口径：默认 UI 插件 `1.0.35` → `1.0.36`；
> tree.agent 侧只加 query（无新增路由）。
> 起因：中栏出现一长串 `运行命令×1 / 思考×1 / 写入×1·编辑×1` 的折叠条——本该是一组的内容被切碎（诊断见 §1）。
>
> **落地结果（复验，见 §5 S5）**：同一真实窗口（seq 1596–1712）117 行 → **52 行**（少 56%），
> 折叠条 **34 根 → 4 根**（`×6 / ×21 / ×7 / ×13`）。闸门：`tree.agent` 全量 719 绿；
> 默认 UI 全量 1203 绿；`docs_contract_test` 绿；两侧 `analyze` 零 error（UI 仅剩一条既有
> 测试 warning）。提交：`2823faa`（S1 服务端）/ `ac56aaa`（S2 数据面）/ `735f4f2`（S3 实时面）/
> `adb97f9`（S4 折叠硬化）+ 本仓文档与版本。

---

## 0. 结论

- **一行**：把「不可见的临时员工行」从主消息流的**数据面**移除（服务端 `view=main` 过滤），实时帧按 `subagent_id` / 消息 id 直接进 `SubagentTranscript`；中栏窗口里从此没有"零高度但会断组"的行，折叠恢复「一组一根条」，回包顺带少掉约 1/5 的行。
- **目标**：①折叠不再被切碎；②主消息流每页只装主 agent 的行（带宽 / JSON 解码 / 索引 / `_rebuildWorkingTailExempt` 扫描都少一层）；③临时员工过程的**可见性与实时性不退化**（这一条是本次改造最大的风险面，见 §3.4）。
- **非目标**：不改折叠算法本身（组的定义、文案、锚点事务）；不改 `message_count` 口径；不动模型上下文侧的子代理过滤（`store.messages`）；不动 teammates/成员窗口的口径（见 D3）。

---

## 1. 起因与证据（本轮诊断结论，逐条可复核）

**1.1 症状**：主视图一屏十几根 `×1` 折叠条，且时间上连续的工具/思考行各自成组。

**1.2 数据（真实会话）**：`agt_1795772792671_eb8372_8dd` 的 `conversation.semdb` 里 `messages_display`：

| 窗口 | 行数 | 其中 `subagent_id` 非空（主视图不可见） | 现状口径切出的折叠条 | 隐藏行当透明时的折叠条 |
|---|---|---|---|---|
| seq 1596–1712 | 117 | **65** | **34 根**（几乎全是 `×1`） | **4 根**（`×6 / ×21 / ×7 / ×13`） |
| 全会话 | 2562 | 555 | — | — |

**1.3 代码根因**（三处配合出的"看不见但断组"）：

| 位置 | 事实 |
|---|---|
| `plugins/tree.ui.default/lib/ui/widgets/message_list.dart:993-1000` | `_groupableRaw` 里 `if (visible != null && !visible(m)) return false;` ⇒ 不可见行**不可折叠** |
| 同文件 `:1078` `_computeRunAt` | 前后扩段用 `while (_groupableAt(head - 1)) ...` ⇒ 撞到不可见行**立刻停**，两侧可见行永远合不到一起 |
| 同文件 `:1551-1553` | 不可见行渲染成 `SizedBox.shrink()` ⇒ **零高度、却仍在断组** |
| `plugins/tree.ui.default/lib/ui/widgets/message_panel.dart:2729` | 主面板传 `visible: (m) => !m.isSubagentMessage`，而 `subagent_id` 非空的行与主 agent 的行**交错写在同一个会话流里** ⇒ 几乎每个可见工具/思考行都被夹在两条隐藏行之间 |

**1.4 当初为什么这么写**：折叠控制条钉在 `run.tail`（反向列表里=整组屏上最上面那一格）。若允许 run 跨越隐藏行，`tail` 可能落在隐藏行上 ⇒ 整组连控制条都不显示。把隐藏行一律当边界，是"最省事"的规避，代价就是碎片化（并顺带把折叠的目的——减轻渲染负担——变成了加重）。

**1.5 为什么不能在客户端丢掉这些行**：`MessageFeed` 的不变量是"已渲染内容恒为一段**连续**的全局下标区间"（`message_feed.dart` 的 `localOfGlobal = _rows.first.globalIndex - global`、`_nextGlobal = _baseGlobal + buffered`、`appendOlder` 的 `offset + messages.length != oldestIndex ⇒ 失败`）。客户端丢行会在窗口里**留洞**，滑块分母（`total`）、`locateByGlobal`、`from=` 重锚、裁剪全部偏。**所以过滤必须发生在数据面**，让 `total/offset/has_more` 与页面内容同源。

---

## 2. 方案对照

| 方案 | 内容 | 结论 |
|---|---|---|
| **A（采用）** | 服务端 `GET /api/conversations/{agentId}?view=main` 直接只回主 agent 的行；`total/offset/has_more/at/from/before` 都在过滤后的行集上算 | 一次性根治，且窗口连续下标口径不动 |
| B | 客户端收全部、丢进 transcript、不进 feed | **否决**：窗口留洞，见 §1.5 |
| C | 只改折叠 walk（隐藏行"透明跳过"，`tail` 锚到最旧可见成员） | **降级为可选硬化（S4）**：能治表象，但每页仍白传约 1/5 的不可见行、feed 里长期存着永远不画的 `ChatMessage`（含正文），`_workingTailExempt` 仍按不可见行计数 |

---

## 3. 详细设计

### 3.1 协议（向后兼容）

`GET /api/conversations/{agentId}` 新增 query：

| 参数 | 取值 | 语义 |
|---|---|---|
| `view` | `all`（**缺省**，等于今天的行为）/ `main` | `main` = 排掉 `subagent_id` 非空的显示行；行集变了，`total/offset/has_more` 与 `at`/`from`/`before` 都跟着在**新行集**上算 |

- **口径等价性**：`view=main` ≡ UI 今天的 `!isSubagentMessage`（`models/message.dart:167`），逐字对照，不夹带新判断。
- **路由条数不变**（只加 query）⇒ 路由基线口径（`agent_api_contract.md` 的 40/54/94/72）不动；要改的是那张表的 #1 行（query 与语义列）与样例。
- **已知落点**：`kind=subagent_report` 也带 `subagent_id`，今天在主视图被 `!isSubagentMessage` 隐藏；`view=main` 同样会排掉它 ⇒ **行为不变**。若产品希望"后台子代理完成通知"在主视图可见，是**独立议题**（D4），不在本期。
- **详情/transcript 端点不受 `view` 影响**：`GET …/messages/{id}`（消息 id 全局唯一）、`GET …/subagents/{id}/transcript` 仍能取到被主视图排掉的那些行。
- `at=` 指向一条子代理消息时：过滤后找不到 ⇒ 走既有兜底（取末尾一页）。主视图从不以子代理 id 为导航目标，可接受。

### 3.2 服务端（tree.agent）

| 文件 | 改动 |
|---|---|
| `plugins/tree.agent/lib/src/store/conversation_db.dart:134` | `displayRows({String? sessionId, bool mainOnly = false})`：`mainOnly` 时 finder 用 `Filter.and([session filter, Filter.equals('subagent_id', '')])`——先例见同文件 `:185-196`（`lastTextDisplayRow` 已在用这条 filter） |
| `plugins/tree.agent/lib/src/conversation_store.dart:32` | `conversationPage(..., {bool mainOnly = false})`：`:42` 传下去。`:53 total` 与 `:114 has_more` 基于过滤集，**分页算术一行不改**；`backfillPreviews` 仍只作用于这一页 |
| `plugins/tree.agent/lib/src/delegate.dart:1401-1420` | 读 `view = _queryString(query, 'view')`；`'main'` ⇒ `mainOnly: true`，其它值（含缺省/空）⇒ `false`，非法值打一条日志（不静默改变语义） |
| `docs/pluginization/agent_api_contract.md:59` | 表 1-1 #1 行补 `view`（query 与"只读/分页"语义列）；`:263` 样例补一条 `view=main` |

`messageCountOf` / `lastTextDisplayRow` / `displayRows` 的其它调用方（迁移、计数）**不传 `mainOnly`**，口径不变（会话列表条数仍是"含 temp 但不含 tool"的既有口径）。

### 3.3 UI 数据面（默认 UI）

| 文件 | 改动 |
|---|---|
| `plugins/tree.ui.default/lib/io/api_service.dart:629` | `getConversationHistoryPage(..., {bool mainOnly = false})` → query `view=main`；`:610 getConversationHistory`、`:668 getConversationDisplayRows`（首屏拼页循环）透传 |
| `plugins/tree.ui.default/lib/ui/widgets/message_panel.dart` | 主面板**所有**页面请求统一经一个 helper（新增 `_fetchPage(...)`，内部固定 `mainOnly: true`），杜绝"漏带一处"：`_loadHistory`→`resetTail`(`:1085`)、`_loadOlder`→`appendOlder`(`:1288`)、滑块出窗重锚/`at=` 定位→`resetAround`(`:1356`、`:1436`)、末尾页重对齐→`replacePersisted`(`:3588`) |
| `:2729` | 删掉 `visible:` 谓词（数据面已无 temp 行） |

teammates/成员窗口（`teammates_window_page.dart:662` 一带）**本期不动**（它没有 transcript 机制，见 D3）。

### 3.4 UI 实时面：`SubagentTranscript` 从"抄一份"变成"自己就是实时宿主"

今天子代理过程靠 `SubagentTranscript.sync(_feed.loadedList)`（8 处调用点）从 feed 里抄；feed 不再收这些行之后，必须让实时帧**直达** transcript。

`plugins/tree.ui.default/lib/ui/services/subagent_transcript.dart` 新增：

- `void ingest(ChatMessage m)`：单条 `sync` 语义（按 id 去重；新 id 按时间戳插回有序位置）；
- `ChatMessage? byId(String id)`、`bool has(String id)`；
- `void touch()`：帧后 `notifyListeners()`（流式增量是**原地改对象**，没有别的重建信号）。

`message_panel.dart` 的 WS 分支改为先解析归属、再落地：

| 帧 | 今天 | 改成 |
|---|---|---|
| `message`(`:1907`)、`msg_start`(`:1560`)、`tool_start`(`:1697`)**建对象的三处** | 一律 `_feed.appendTail` | `m.isSubagentMessage` ⇒ `SubagentTranscript.instance.ingest(m)`（不动 `_scrollRevision`）；否则走 feed（原逻辑不变） |
| `msg_chunk`(`:1592`)、`msg_end`(`:1661`)、`tool_end`(`:1735`)**改对象的三处** | `_feed.byId(id) ?? detached` | `_feed.byId(id) ?? SubagentTranscript.instance.byId(id) ?? _detachedById(id)`，写回后再 `touch()` |
| `question_update`(`:1883` 一带) | `_feed.byId(qid)` | 同上补 transcript：**子代理发起的提问**只活在它自己的视角里 |
| `_hasMessage`(`:1941`) | feed / 封口集合 | 再认 `SubagentTranscript.has(id)`——重播去重不能因为"不在 feed"就重建第二条 |
| `_recordUsage`(`:1966`) | `subagent_id` 非空直接 return | **不动**（不变量 18⑥） |

在途与切换（最容易漏、必须一起改）：

- `_captureInFlight`(`:876`) 的取数从 `_feed.loadedList` 改为 **`feed.loadedList + SubagentTranscript 全量`**；`_restoreInFlight`(`:912`) 遇到 `m.isSubagentMessage` 回到 `ingest`（不是 `appendTail`）。
- **顺序陷阱**：`SubagentTranscript.instance.clear()`(`:568`、`:602`) 目前发生在 `setState(_clearWindow)` **之前**，而 `_captureInFlight` 在 `_clearWindow` 内部 ⇒ 必须把摘存提到 clear **之前**（或摘存不经过 transcript）。否则切 agent / 整表重拉时，正在跑的临时员工过程整段丢——正是 `message_panel_inflight_resume_test.dart` 那一类断言。
- **详情同步**：`DetailSelection.refresh(_feed.loadedList)`(`:1629`、`:2667`) 改为 `feed.loadedList + SubagentTranscript 全量`；否则"点开子代理在跑的工具、右栏详情不跟着长"。
- 8 处 `SubagentTranscript.instance.sync(_feed.loadedList)`（`:1110/:1305/:1369/:1410/:1445/:1928/:3593`）**全部删除**（那里已是空转）。
- **历史覆盖**：过程 = 本 UI 生命周期的实时帧 + **进视角时的全量复查**（`_replaySubagentTranscript` → `GET …/subagents/{id}/transcript`，今天就有）。改造后复查从"兜底"变"唯一历史通路"，**行为不变**（进视角即拉），但文档要写清这句。

### 3.5 清理

- `MessageList.visible` 参数退役：`_groupableRaw` 的 visible 判定(`message_list.dart:993-1000`)、`_buildItem` 的零高度分支(`:1551-1553`)、`:155`-`160` 的传参链一并删。
- `visibleStreamMessages`（`subagent_transcript.dart:14`）保留：`conversation_view.dart:38` 仍在用（"主会话视角"的纯函数落点），注释改为"给无服务端过滤的消费方（teammates 窗口 / 视角切换）用"。
- `message_list_subagent_tag_test.dart` 的标签口径不动（teammates 窗口仍不过滤、仍打标），补一句注释说明主面板已无 temp 行。

---

## 4. 不变量（改 / 增）

1. **改**（`plugins/tree.ui.default/lib/README.md:372` 不变量 18①）：主消息流**数据面**就不含临时员工行（服务端 `view=main`），UI 不再"渲染成零高度"；实时帧直送 `SubagentTranscript`，它自己持对象、自己通知。
2. **改**（同文件 `:399` 不变量 19 追加一条）：窗口里**没有不可见行** ⇒ 折叠组的边界只由"模型正文 / 用户消息 / 提问 / 汇报 / 在跑或流式中的行"决定，隐藏行永远不切组。
3. **增**（tree.agent）：`view=main` 与缺省 `all` 只在**行集**上不同；分页元信息（`total/offset/has_more`）必须在各自行集上自洽；详情与 transcript 端点不受 `view` 影响。

---

## 5. 切片（每片独立可提交、可独立验收）

### S1 服务端 `view=main`
- 范围：§3.2。测试：`plugins/tree.agent/test/conversation_db_test.dart`（filter 生效、顺序仍按 seq）、新增 `conversation_page_view_test.dart`（`total/offset/has_more/at/from/before` 在过滤集上自洽；缺省 = all 逐字不变）。
- 验收：TC-SUB-01/02。

### S2 UI 数据面
- 范围：§3.3（api_service + 面板统一 `_fetchPage` + 删 `visible`）。
- 测试：`conversation_history_api_test.dart`（断言请求带 `view=main`）、`message_panel_agent_switch_test.dart` / `message_panel_window_work_test.dart`（分页/重锚/补页不回归）。
- 验收：TC-SUB-03/04。**此片落地后中栏折叠即刻恢复正常**（可先于 S3 单独发布，代价：temp 的实时更新暂时断掉——所以 S2/S3 必须同一版发布）。

### S3 实时面（transcript 自持）
- 范围：§3.4。测试：`subagent_transcript_test.dart`（`ingest/byId/touch` 与去重）、`message_panel_inflight_resume_test.dart`（切走切回过程不丢）、新增 `subagent_live_frames_test.dart`（子代理 `msg_start/chunk/msg_end`、`tool_start/end` 不进 feed、进 transcript、重播不重复）、`subagent_view_test.dart`（视角内实时增长）。
- 验收：TC-SUB-05/06/07/08。

### S4 清理与硬化（可选）
- 范围：§3.5 + 方案 C（折叠 walk 允许跨隐藏行、`tail` 锚到最旧可见成员）。理由：即使有了服务端过滤，也把"隐藏行断组"这颗雷拆掉，未来任何过滤都不会让症状复发。
- 测试：`message_collapse_test.dart` 新增"主行与隐藏行 1:1 交错 20 条 ⇒ 期望 1 根折叠条（去掉硬化则 10 根）"。
- 验收：TC-SUB-09。

### S5 文档 / 版本 / 实测复验
- 文档：§4 三处、`agent_api_contract.md` #1 行、`docs/README.md` 索引、CHANGELOG（**只记断言变化**）。
- 版本：`plugins/tree.ui.default/lib/app_version.dart` 常量 + `pubspec.yaml` 的 `version:`（两处由 `version_info_test.dart` 钉住不漂移）+ `plugins/tree.ui.default/plugin.json`；tree.agent 侧同规则。
- 复验（真实数据）：同一窗口（seq 1596–1712）改造后应得 **4 根**折叠条（`×6 / ×21 / ×7 / ×13`），首屏回包行数 200 → 约 155；`real_session_soak_test.dart` 复跑首帧耗时。

---

## 6. 验收用例

| 编号 | 判据 |
|---|---|
| TC-SUB-01 | 服务端 `view=main`：分页在过滤集上**连续**（`offset + messages.length` 恰好接上前一页；`total` = 主视图行数；`has_more` 与"前面还有"一致），`before`/`from`/`at` 三种寻址都自洽 |
| TC-SUB-02 | 缺省 `view`（不传 / `all`）逐字等于今天的行为（同 fixture 的行集、顺序、`total`、`offset` 全等） |
| TC-SUB-03 | 主面板每一处页面请求都带 `view=main`（四个入口各一条断言；漏带会让 `total` 混口径） |
| TC-SUB-04 | 交错流（工具/思考/文本 × 子代理行）经数据面过滤后，折叠条数 = 只按可见行计算的组数；对照数据：34 → 4 |
| TC-SUB-05 | 子代理的 `message`/`msg_start`/`msg_chunk`/`msg_end`/`tool_start`/`tool_end` 全部不进 `feed.rows`、全部进 `SubagentTranscript.of(id)`，且视角内实时增长 |
| TC-SUB-06 | 重播（断线补发 / 历史整批重建）后 transcript 里同一 id 只有一条、正文不丢 |
| TC-SUB-07 | 详情跟随：transcript 里在跑的工具被点开时，右栏详情随帧原地更新 |
| TC-SUB-08 | 会话切换：子代理在途消息在 `clear` 之前被摘存，切回后接回 transcript（对象同一、正文连续） |
| TC-SUB-09 | （S4）隐藏行 1:1 交错时折叠条仍为 1 根；展开/收起上方零位移（沿用 TC-COLLAPSE-01 判据） |

---

## 7. 闸门

```
# 服务端（S1）
dart analyze plugins/tree.agent
dart test plugins/tree.agent            # 含 delegate / conversation_db / 契约与路由门禁

# UI（S2~S4）
flutter analyze plugins/tree.ui.default
flutter test plugins/tree.ui.default     # 全量；重点 message_collapse / message_feed /
                                         # message_panel_* / subagent_* / real_session_soak

# 文档与仓库
dart run tool/check_plugin_repo_contract.dart
# 文档契约（docs 表 / 索引一致性）按仓内既有测试跑一遍
```

核心（`packages/tree_core`）与协议包（`tree_protocol`）**零改动** ⇒ 不涉访问控制门禁；只加 query，路由条数不变。

---

## 8. 风险与回滚

| # | 风险 | 对策 |
|---|---|---|
| R1 | **混口径**（某一处页面请求没带 `view=main`）：`total` 与页面内容不同源 ⇒ 滑块位置/长度、`from=` 重锚、`at=` 定位整段偏（TC-SC 家族的症状会回来） | 面板侧只留一个 `_fetchPage()`（禁止各处自己拼参数）+ TC-SUB-03；S2 与 S3 同一版发布 |
| R2 | 临时员工过程"变少了"：切走切回后只剩复查结果 | `_captureInFlight`/`_restoreInFlight` 覆盖 transcript（含**clear 顺序**修正）+ TC-SUB-08 |
| R3 | 子代理发起的**提问**答不了 | `question_update` / `_hasMessage` 补 transcript 认领 + TC-SUB-05；子代理提问本来就在它自己的视角里作答 |
| R4 | 右栏详情停在旧内容 | `DetailSelection.refresh` 合并来源 + TC-SUB-07 |
| R5 | 回滚成本 | 三个开关面：服务端 `view` 缺省 `all`；UI 侧 `kMainFeedView = main/all` 常量；S2/S3 分开提交 ⇒ 单独 revert 任一可回到"零高度行"的今天 |

---

## 9. 待拍板

| 编号 | 事项 | 建议 |
|---|---|---|
| D1 | query 参数名与缺省 | `view=main|all`，缺省 `all`（不用 `scope`，避免与报文头 `scope` 字段串味） |
| D2 | 是否一并做 S4 硬化（折叠 walk 跨隐藏行） | **做**：约 30 行 + 1 个用例，把"隐藏行断组"这颗雷永久拆掉 |
| D3 | teammates/成员窗口是否同口径 | **本期不动**（它没有 transcript 机制，且列表里靠 `subagent_*` 标签区分） |
| D4 | `subagent_report`（后台完成通知）是否应在主视图可见 | 另开议题；本期保持"主视图不可见"的现状 |
| D5 | 版本推进与发布节奏 | 默认 UI `1.0.35 → 1.0.36`；S2+S3 必须同一版（否则 temp 实时更新会短暂断掉） |
