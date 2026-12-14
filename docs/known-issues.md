# Tree desktop 已知问题记录

> 记录"发现了但还没处理 / 正在处理"的问题：**现象 → 根因 → 证据 → 修复方向 → 状态**。
> 每条独立成节；处理完把状态改成"已修复（日期 + 验证方式）"，**条目保留**，便于回溯。
> 记录原则：只写**验证过**的事实（代码行号、日志、实测输出）；推测一律标注"推测"。
>
> **编号约定（2026-10-26）**：新增条目取当前最大号 +1，不要复用/猜号。历史上有一次重号：
> 「集成终端迁移后无承接方」原误编为 #31（与「压缩总结正文不是合法 JSON」撞号），已改为 **#37**。

---

## #1 模型全程不挂 Spec（链路三处断裂）

**状态**：根因 1、3 **已修复**（2026-10-01）；根因 2（目录迁移）**未处理**。
**影响**：Spec 体系（任务型规范）实际未生效——索引里的规范模型看不到/不选，选了也不进上下文。

### 现象

- 长任务整场只调 1 次 `spec`（或 0 次），`session.json` 的 `selected_spec_ids` 长期为空；
  每轮工具结果里 `- "[Warning]spec 未选择"` 反复出现，模型持续无视。
- 现场样例 `ses_1790784272959_5f498a_3`（2026-10-01）：**143 次工具调用**
  （terminal 90 / read 33 / grep 13 / write 5 / **spec 1** / set_todo_list 1），
  唯一那次 `spec select` 发生在最后（L227，06:39:12），模型 L226 思考原文：
  *"Also handle spec warning — I should select general-task spec since this is a multi-step task."*
  —— 是被 Warning 逼出来的，不是被流程要求的。会话开头 L2 思考：*"先挂 spec？先看工作空间再说。"*，之后再没回来。
- 对照：上一会话 `ses_1790778341529_eb6ccb_3` 一开工就挂了 3 个（`spec-1788670137` / `flutter-fastapi` / `spec-1789268032`）。

### 根因 1：参考实现的「⑧ 已选 Spec 全文」章节没有移植

参考实现每次重建 system prompt 时，把本会话 `selected_spec_ids` 指向的规范**全文**注入：

| | 参考实现（`server/`） | 本仓库 |
| --- | --- | --- |
| ⑦ Spec 索引 | `agent/chat.py:719-722` | 有（`workspace_prompt.dart:60` `specIndexSection`） |
| **⑧ 已选 Spec 全文** | **`agent/chat.py:724-729`** → `_build_selected_specs_text()`（`chat.py:806-826`）→ `_read_spec_full_text()`（`chat.py:785-803`），读 `selected_spec_ids` 注入全文 | **完全没有** |
| 注入时机 | compact 后重建 system prompt 时刷新：`llm/llm.py:1564-1586`（rebuilder 由 `agent/chat.py:178` 挂上） | 压缩后确实会重建提示词（`conversation_service.dart:815`），但重建出来的内容里没有它 |

tree_core 里 `selectedSpecIds` 的读者只有三处，**没有一处进上下文**：

- `packages/tree_core/lib/src/tool/status_text.dart:37`（每轮工具结果的状态行）
- REST `GET /api/agents/{id}/specs`
- 前端 spec 面板

上下文装配处确认：`conversation_service.dart:787` 只传 `systemPromptWithWorkspace(agent)`；
`llm_agent_engine.dart:255-266` 只发 `system + 摘要 + 历史`。

**后果**：`spec select` 对上下文零影响，唯一痕迹是那一轮工具结果的全文；压缩一轮就被摘要吞掉，
此后不会再有重建注入。工具描述、`select` 的 note（`spec_service.dart:369`）、系统提示词
（`workspace_prompt.dart:64`）三处都承诺"实际注入发生在下次重构 context"——目前是**空头承诺**。

### 根因 2：自定义 Spec 目录迁移漏了（`<workspace>/spec/` → `<workspace>/.self/spec/`）

旧实现与参考一致，自定义 spec 落 `<工作空间>/spec/<id>.md`（`git show HEAD` 里 `SpecService.specDir = 'spec'`）；
新实现改成 `.self/spec/`（`spec_service.dart:109`），**没有搬文件、也没有只读兼容**。现场：

- `E:\programs\Tree\desktop\spec\` → 5 个自定义规范（`flutter-fastapi` / `flutter-tab` / `flutter` / `spec-1788670137` / `spec-1789268032`）
- `E:\programs\Tree\desktop\.self\spec\` → 只有 3 个内置（general-task / hard-task / team-meeting）

实测（真实数据根 + 该 agent 装配 `systemPromptWithWorkspace`）：**system prompt 3637 字符，
Spec 索引只有 3 条内置**。⇒ 上下文中已选的自定义 spec 从索引消失，
而旧会话 `selected_spec_ids` 仍指向它们（悬空引用，再 `select` 只会得到「Spec 不存在」）。

### 根因 3：提示词把"必须挂"改成了"可以不挂"

参考的工具定义（`server/prompt/versions/1.0.0/tools/builtin.yaml:100-107`）：

> **何时不用: 无。必须调用**，即使单文件修改也必须先 **read 并 select** easy spec 再开始任务
> **前置依赖**: 在搜索更多 spec 前必须先从四个内置基础 spec 中选择一个或多个

且参考 `task-paradigm.md` 的四个分型（easy / complex / hard / team-meeting）**每个都对应一个内置 spec**，
"必须挂"永远有对象。本仓库三处同向松绑：

1. 删掉了 `easy-task` → "小任务"这个分型**没有任何规范可挂**；
2. `agent/system_prompt_file.dart:191` 明写"**小任务**…**不必挂规范**"；
   `agent/workspace_prompt.dart:64` 写"没有合适的就不挂（不要硬凑）"；
3. 同时每轮工具结果仍无条件注入 `- "[Warning]spec 未选择"`，而提示词里的
   `[Warning] 负责规则` 又要求"立即行动"。

两条指令互相打架：一边说小任务不用挂，一边把"没挂"标成必须处理的 Warning ⇒
模型学会忽略这条 Warning ⇒ general/hard 任务一起漏挂。

另外，参考里 `select` 的前置（必须先 `read`，见 `server/tool/spec_tool.py:74-76` 的
`_read_spec_ids`、`:298-304` 的拒绝逻辑）在本仓库被删掉了（`select` 直接返回全文），
于是"读规范全文"不再是任何流程的必经步骤。

### 修复（2026-10-01，只做根因 1 + 3）

**根因 1 — 补上 ⑧「已选 Spec 全文」注入**（对齐参考 `chat.py` 第 ⑧ 章）：

- `agent/workspace_prompt.dart`：新增 `selectedSpecsProvider(agent, sessionId)` 与
  `selectedSpecsSection()`；`systemPromptWithWorkspace` 多一个 `sessionId` 参数
  （`selected_spec_ids` 是**会话级**的），段落顺序 = 软约束 → ⑦ 索引 → ⑧ 已选全文。
- `spec/spec_service.dart`：新增 `selectedSpecsSnapshot(agentId, sessionId)`（同步快照，
  没热就返回空 + 后台补一次，与 `indexSnapshot` 同一套路）与 `refreshSelectedSpecs()`
  （读会话里的 `selected_spec_ids` → 逐个取全文 → `### Spec: <id>` 拼接；**悬空 hook 跳过**）。
  `select` / `create` / `update` 成功后立即写热快照；REST 改选择（`PUT .../specs/selected`）
  也会立即刷新。
- `server/core_server.dart`：接上 `selectedSpecsProvider`，close 时按身份解绑。
- **两处装配同口径**：`ConversationService._contextOf` 与
  `CompactionService.estimateContextTokens` 都传 `sessionId`，避免压缩阈值失真。

**根因 3 — 收口自相矛盾的挂载口径**：

- `tool/spec_tool.dart` 描述补上"何时用：几乎没有例外……会改动文件或需要多步执行的任务不允许跳过"；
- `agent/system_prompt_file.dart`（种子）把"小任务……不必挂规范"改成
  **"问答与查阅（唯一可以不挂的类型）"**，并写明"开工第一步是判型并挂规范，不允许先探索再说"；
- `agent/workspace_prompt.dart` 的索引段去掉"没有合适的就不挂（不要硬凑）"这张
  **无限期免挂通行证**，改成与 `[Warning]spec 未选择` 一致的判定条件。

**生效提醒**：`.self/system_prompt.md` 是**已存在的文件**，种子改动只对新建/缺失的工作空间生效。
现有工作空间要让新口径生效，需要在右栏点一次「重置系统提示词」（会先备份成 `.bak.<n>`）。

**测试**：`workspace_prompt_test`（⑧ 段：provider / 显式参数 / 空则不注入 / sessionId 透传 / 段落顺序）、
`spec_service_test`（select 后提示词即带全文、冷缓存按会话恢复、悬空 hook 跳过）。

### 剩余（根因 2，未处理）

- **B. 迁移 + 兼容**：把 `<工作空间>/spec/*.md` 迁到 `.self/spec/`（不覆盖已有 `.self` 文件），
  或索引同时只读旧目录；现场仍是 `spec/` 5 个自定义规范 vs `.self/spec/` 3 个内置。


---

## #3 压缩触发过早：估算口径 ≠ 实际发送口径

**状态**：已修复（2026-10-01；单测覆盖两条口径）
**影响**：用户设 512000 上下文 / 80% 压缩，实测在真实上下文约 1/3 时就触发压缩。

### 现象

设置 `max_seqlen_override = 512000`、阈值 0.8（触发线 409600 估算 token），
但长会话在**真实 prompt_tokens 还在 20 万上下**时就压了，用户怀疑"哪里用了默认值"。

### 排查结论：不是默认值

- `maxSeqlenFor` **优先**用 `agent.maxSeqlenOverride`（512000），兜底值 128000 未被用到；
- `thresholdFor`：库里存的是 `compress_threshold: 0.0`（= 未覆盖）→ 默认 **0.8**，与用户意图一致。

### 根因：估算把"从不发给模型的东西"也算进去了

以现场会话 `ses_1790784272959_5f498a_3` 实测：

| 项目 | 字符数 | 计入估算？ | 真的发给模型？ |
| --- | --- | --- | --- |
| 思考消息（kind=thinking） | **456,747** | ✅ | ❌ 引擎不回灌（`llm_agent_engine.dart` 的 `if (ref.isThinking) continue`） |
| 超门控的工具结果（4 条） | **312,431** | ✅ 按**全文** | ❌ 只有 ~300 字符预览 + 提示 |
| 其余工具结果 | 315,230 | ✅ | ✅ |
| 正文文本 | 872 | ✅ | ✅ |

- 估算：`(456,747 + 872 + 627,661) / 2.64 ≈ 411k` → 越线 409,600 ⇒ **触发压缩**
- 实际发送：`(872 + 315,230 + ~2,800) / 2.64 ≈ 121k`

即估算里有 **~290k token 的"幽灵上下文"**（思考 173k + 被门控结果 117k），
所以"估算 411k / 端点真实 20 万"能同时成立——两个数根本不是同一个口径。

### 修复（2026-10-01）

1. **思考按开关计入**：`estimateContextTokens` 只在"回传思考"开启（见 #4）时计 thinking，
   关闭时与引擎一样排除；总结输入（`_summarize` / `_digest`）同样过滤，
   避免把从不发送的 CoT 从摘要后门塞回上下文。
2. **工具结果按门控后计**：新增 `ToolResultGate.forModelChars()`（同步、不落盘）
   与 `estimateTokensFromChars()`，估算与发送共用同一条规则。
3. `CoreMessage.isThinking` 补齐（原来只有 `CoreMessageRef` 上有）。

**测试**：`compaction_test.dart` 新增两条"估算口径 = 实际发送"。

---

## #4 思考（reasoning_content）不回传

**状态**：已修复（2026-10-01；已接线到设置页现成的开关）；**2026-10-03 复发一次并加严修补**
（判据是"键在不在"、空串即可——见本节末尾）
**影响**：官方 DeepSeek 端点在"带 tools"的请求里要求原样回传历史 `reasoning_content`，
缺失会让同会话后续请求持续 400。

### 根因

参考实现（`server/llm/llm.py`）是**回传**的，注释还写明了动机：
"thinking 内容原样回写进 assistant 消息，供下一轮上下文回传网关，**避免同一 assistant
消息进入下一轮时网关 400**"；带 tool_calls 的那条 assistant 消息（L1086-1088）与
无 tool_call 的最终回复（L1283-1285）都回写，`tests/test_thinking.py` 两个分支都有断言。

desktop 移植时只搬了解析（显示思考卡片），**没搬回写**：历史里的 thinking 一律 `continue`。
所以现状是"一直不回传"——当前网关容忍，换成官方端点才会 400。

### 修复

接线到**设置页现成的**「思考模型（thinking）」开关（模型配置 `thinking`，参考实现也正是
用它 gate 回写：`thinking_text = ... if self.thinking else ""`）：

1. `LlmMessage` 增加 `reasoningContent`，`toWire()` 在 assistant 消息**顶层**输出
   `reasoning_content`（与 `content` 同级），`charCount` / `estimatedTokens` 一并计入；
2. `_buildMessages` 开启时把历史思考**攒起来挂到下一条 assistant 消息**上——
   包括带 `tool_calls` 的那条（它是引擎在 `flushTools` 里现拼的）；关闭时维持原行为；
3. 开关说明写进设置页（含代价）+ 与 #3 的估算口径联动。
4. **三级可设置**：模型级 = 设置页「自定义模型」的 `thinking`；**agent 级覆盖 = 右栏「模型信息」的
   「回传思考」下拉**（跟随模型 / 开启 / 关闭，三态）、成员页「模型配置」也有同一项。
   存储为 `agents/<id>.yaml` 的 `thinking_override`（`null` = 不覆盖），
   PATCH 的键是 `thinking`，生效顺位 = **agent 覆盖 → 模型默认**；
   上下文估算与压缩阈值走同一个 `passBackReasoningFor(agent)`。

**默认关闭**：现网关不需要，且回传会把思考每轮重发（现场会话 ≈ +173k 输入 token）。
开启后复用思考链能让后续思考更短、成功率更高，属用户按端点/成本自行取舍——
所以做成三级开关（模型默认 + 每个 agent 可覆盖），而不是一次性全局决定。

**测试**：`llm_agent_engine_test.dart` 两条（开启时挂到两种 assistant 消息上 / 默认关闭时
请求体里不出现该字段）。

### 2026-10-03 复发：判据是"**键在不在**"，不是"有没有正文"

**现场**（会话 `data/agt_1790845986535_e7df51_3/ses_1790927742041_b5d93d_72/messages.jsonl`，
契门，10:10:41 —— 逐条来自落库文件，非推测）：

| # | 时间 | kind | 内容 |
|---|---|---|---|
| 871 | 10:10:38.069 | tool | `set_todo_list`（本轮最后一个工具结果） |
| 872 | 10:10:41.499 | **user** | `[来自 凌川] ①②③④ 已全部落进 M4_REPORT.md…`（**插话**，打断在途那一轮） |
| 873 | 10:10:41.505 | text | 被打断那一轮的收尾正文（`## 汇报：第三方独立复核通过（4/4）…`，**没有思考卡**——这一跳模型没产出思考） |
| 874 | 10:10:41.966 | text(`llm_hidden`) | `模型端点返回 HTTP 400：…reasoning_content…`（插话触发的新一轮，请求以 873 收尾） |

⇒ 与 recon 的 **D6** 形态逐字相同：**请求以"没有 `reasoning_content` 的 assistant"收尾**。
"批中途注入"（recon-addendum）那条路已经堵住，这一条是**新的可达路径**：插话落在收尾正文
**之前**落库，而那条正文这一跳**根本没有思考**可挂。

**补测（第五轮探针，`.output/probe_thinking_empty.ps1`，4 个最小请求、`max_tokens=16`）**：

| 用例 | 形状（带 `tools`） | 结果 |
|---|---|---|
| H1 | 末尾 `assistant(text)` + `reasoning_content: ""` | **200** |
| H2 | 末尾 `assistant(tool_calls)` + `tool`，assistant 带 `reasoning_content: ""` | **200** |
| H3 | 末尾 `assistant(text)`，**整个键不给** | **400**（与现场报错逐字一致） |
| H4 | 末尾 `assistant(tool_calls)` + `tool`，带 `reasoning_content: "先读文件"` | 200 |

**结论（比 11.1 更精确）**：端点只检查**键在不在**，不检查内容。所以
"这一跳没有思考可回传"的正确表达是 `reasoning_content: ""`，**省略键才是 400**。

**修复**：思考模型的**每条 assistant**（历史翻译那份 + 工具循环在途那份）一律带这个键——
有思考正文就带正文，没有就带空串；非思考模型（`thinking: false`）一个键都不发
（OpenAI 系端点拒绝不认识的字段）。打标与消息位置无关，前缀缓存因此也不会因为
"同一条消息这次在末尾、下次在中间"而变字节。

**测试**：`test/reasoning_key_test.dart`（7 条：线协议空串/正文/缺键三态、往返保住标记、
真机现场形态、G1/G3 形态、有思考卡时仍回传正文、非思考模型不发键、`LlmSession` 在途那一跳）；
`test/notice_translation_test.dart` 的"防御哨兵"改成断言"带空串键"（原来只断言"留了日志"）。

---

## #2 压缩降级：`Bad state: 模型没有返回总结内容`

**状态**：已修复（2026-10-01；总结**复用原模型输出长度** + 沿用 agent 思考档位；单测 9/9、真实端点实测）
**影响**：压缩退化成截断摘要（要点可能不全），长任务上下文信息损失；反复出现。

### 现象

用户侧提示：

> 上下文已压缩，但总结模型调用失败，本次用的是截断摘要（要点可能不全）；下一次压缩会重新尝试完整总结。
> 失败原因：Bad state: 模型没有返回总结内容

> ⚠ **1.0.1 起文案变了**（唯一生成点：`packages/tree_core/lib/src/agent/conversation_service.dart`
> 的 `_notifyCompacted()`，自动压缩与手动压缩共用同一条口径）：
> 首行是 `上下文已压缩（来源：内置压缩｜插件中转站），当前 N 条`；降级原因（`但总结模型调用失败…失败原因：…`）
> 与"插件未接管"原因作为**后续行**附在同一条通知里。注意两档口径**不合并**：
> 早退型没接管（总开关关 / 没订阅该点位）**不写进**会话通知，但 REST 响应的 `relay_skip_reason` 仍然**全量**。

### 已确认的代码事实（行号按**修复前**的版本；修复见下）

- 抛出点：`packages/tree_core/lib/src/llm/llm_summarizer.dart:71`
  —— `summary.isEmpty` 就抛 `StateError('模型没有返回总结内容')`。
- 该实现**只收集 `LlmTextDelta`**（`llm_summarizer.dart:62-68`），忽略：
  - `LlmThinkingDelta`（`llm_types.dart:251`，正文是 thinking 时拿不到内容）
  - `LlmFinishEvent`（`llm_types.dart:280`，拿不到 `finish_reason`，无法区分"截断"与"真空"）
- 请求形状（`llm_summarizer.dart:52-60`）：只发一条 user 消息、`temperature: 0.2`、
  `max_tokens = min(成员 max_output_tokens, 2048)`（`_outputBudget`，`llm_summarizer.dart:84-88`）；
  **没有传 `reasoning_effort`**，也没有任何"关思考/限思考"的手段。
- 编解码只读 `choices[0].delta.content`（`openai_codec.dart:90-95`）：若端点忽略 `stream: true`
  返回**非流式**体（内容在 `message.content`），整轮**一个事件都不会产生** ⇒ 同样是"没有返回总结内容"。
- 线上模型配置 `config/models/deepseek-v4.1-flash.yaml`：`thinking: true`、`max_output_tokens: 65536`、
  `max_seqlen: 65536`；该 agent 覆盖 `reasoning_effort: high`。
  注意 `CoreModelConfig.thinking` 目前**未被任何请求路径消费**（仅解析与落盘），属既存事实。

### 复现结论（2026-10-01 真实端点实测）

用与核心**完全一致**的请求体（`stream:true` + `stream_options.include_usage` + `temperature:0.2`，
输入取真实会话的 12k 字总结输入）打 `deepseek-v4.1-flash`，三种变体对比：

| 变体 | 结果 | 正文 | 思考 | finish_reason | completion_tokens | 用时 |
| --- | --- | --- | --- | --- | --- | --- |
| A 现状 `max_tokens=2048` | **失败** | **0 字** | 4870 字符 | `length` | 2048（全花在思考上） | 12.2s |
| B `max_tokens=8192` | 成功 | 2470 字 | 9975 字符 | `stop` | 5092 | 26.5s |
| C `max_tokens=2048` + `reasoning_effort=low` | 成功 | 1799 字 | 1485 字符 | `stop` | 1432 | 8.6s |

> 变体 C 只用来验证"压思考"确实有效，**不是**采用的方案：总结要保持 agent 原有的思考模式（见下）。

**根因确认**：`max_tokens` 是"思考 + 正文"的**总预算**；2048 被思考吃满 ⇒ `finish_reason=length`
且正文一个字都没开始 ⇒ 抛 `StateError('模型没有返回总结内容')` ⇒ `_summarize` 回退成截断摘要并标 degraded。
输入越长思考越久，所以这**不是偶发**——长会话几乎必然失败（对应用户看到的"多次出现"）。

### 修复（2026-10-01）

`packages/tree_core/lib/src/llm/llm_summarizer.dart`：

1. **预算直接复用原模型的输出长度**：删掉"总结该短"这个独立口径（曾是 2048），
   改用模型/成员配置的 `max_output_tokens`（配置为 0 时不发送 `max_tokens`，与对话引擎同口径）。
   总结是 agent loop 的延续、摘要会成为后续每一轮的上下文底座，不该有比对话更紧的输出上限。
2. **沿用 agent 的思考档位**：请求带 `config.reasoningEffort`（与对话引擎同一来源、含成员级覆盖），
   修掉"对话用 high、总结不带档位"的不一致。
   （中途试过"另立 16384 口径"与"`reasoning_effort=low` 降档重试"，两个都按
   "总结要保持原思考模式、且不另立口径"撤销。）
3. **诊断**：消费 `LlmThinkingDelta` / `LlmFinishEvent`；正文为空时错误里带上
   `finish_reason` / 思考字数 / 输出上限，不再只有一句"没有返回总结内容"。

**修复后实测**（走生产入口 `LlmSummarizer.summarize`，真实端点 + 同一 12k 字输入）：

- 线上配置（模型 `max_output_tokens=65536` → 请求同值）+ 成员 `reasoning_effort=high`：
  **一次通过**，23.2s，总结 **2154 字**。
- 对照（修复前的 2048 预算）：思考 4870 字符吃满预算、`finish_reason=length`、正文 0 字 ⇒ 失败。

测试：`test/llm_summarizer_test.dart` 8/8 通过（含"首轮只有思考 → 降档重试成功"、
"两次都空 → 错误带 finish_reason"、"传输失败不重试"）；`tree_core` 全量 605 通过 / 1 跳过
（3 例 `mcp_client_liveness_test` 是并发压测下的既知抖动，单独跑 5/5 通过）。

### 遗留观察（未处理）

- **非流式响应体**：`SseParser` 只认 `data:` 行（`sse_parser.dart:24-42`），
  `OpenAiCodec.decodeChunk` 只读 `choices[0].delta.content`（`openai_codec.dart:90-95`）。
  若端点忽略 `stream:true` 返回普通 JSON（内容在 `message.content`），整轮**一个事件都不会产生**
  ⇒ 同样表现为"没有返回总结内容"。当前端点上未观察到（HTTP 200 + 正常 SSE），
  仅作为同类症状的**可能来源**记录，本轮未改传输层。
- **输出上限就是成员配置的那一个**：线上 agent 的 `max_output_tokens=0`（用模型默认 65536）。
  若有人把成员输出上限显式设成 2048，总结仍会因"思考吃满"失败——那是该配置的必然结果
  （错误信息现在会指明原因），不再是总结侧的独立口径。
- `CoreModelConfig.thinking`（模型 yaml 的 `thinking: true`）目前**没有任何请求路径消费**
  （只解析与落盘）——将来若要单独给总结关思考，这是现成的开关位。

---

## #5 插件面板「切到 agent 就没了 / 刷新就回不来」

**状态**：已修复（2026-10-01；前端 team 过滤 + 核心态缓存重放；前端 170 通过、核心 719 通过）
**影响**：Q12 插件布局在真机上**实际不可用**——插件声明了槽位也看不到面板；能看到的窗口只有"应用刚起来、还没选任何 agent"那一段。

### 现象（用户实测）

> 一开始有的，但我切到 tree 后好像就没了（我不确定是发消息前就没了还是发消息后没了）

补充：刷新 / 重连 GUI 后也不会回来（要等插件进程重启）。

### 根因 1：空 `team_id` 被当成"只属于未选 team"

槽位的 team 归属有两条来源，前端把它们当成了同一个东西：

| | 值 | 来源 |
| --- | --- | --- |
| 插件声明的 team | **空串** | `plugins.yaml` 的 `scope`（示例插件与默认配置都是空映射） |
| 当前 team | **非空** | `Agent.teamScopeId`：agent 自身 `team_id` 为空时**回退到 agent 自身 id**（`lib/ui/models/agent.dart:66`） |

`PluginUiRegistry._visible` 原是精确相等：`slot.teamId == _teamId`。于是"空 = 不限定归属"的槽位被拿去和"具体 team"比相等 ⇒ 永不匹配。选 agent 之前 `_teamId` 是空串、恰好相等 ⇒ 看得见；一连上 agent（`main_page.dart` 的 `_setTeamScope(targetAgent.teamScopeId)`）⇒ 全部滤掉。
**即：没在 `plugins.yaml` 里声明 `scope.team_id` 的插件面板永远不呈现。**

**修复**：空 `team_id` 与插件配置同义 = **不限定归属** ⇒ 任何 team 下都呈现（`slot.teamId.isEmpty || slot.teamId == _teamId`）；限定 team 的槽位仍要求精确匹配，跨 team 隔离不变。

### 根因 2：声明只发一次，核心不缓存

`ui/manifest` 只在插件 `hello` 之后发一次（示例插件 `_do_startup`），而 `PluginBus` 的广播是"当下有谁在听就发给谁"；前端 `PluginUiRegistry` 是内存态。所以下面三种时序都会让面板**永久消失**（直到插件进程重启）：前端刷新 / 重连；插件比前端先就绪（启动竞态）；前端断线期间插件重启。

**修复**：核心缓存每个插件**最后一个生效**的 UI 帧（`PluginUiCache`，挂在 `PluginBus` 的**唯一广播出口**上——这样执行站 `ui.push` 的卡片也自动入缓存），新连接注册时**只重放给那一条连接**（`CoreServer._replayPluginUi`，不广播：否则每次有人重连都会让所有连接重刷面板）；插件下线（`_disconnect`）即作废缓存。

### 修复途中踩到的坑（已由测试钉住）

`PluginUiCache.record` 最初按"帧里读到的 team_id"判归属是否变化。`plugin_status` / `plugin_event` **不带** `team_id` ⇒ 被当成"归属变成空" ⇒ 把刚存下的 manifest 整条作废 ⇒ 缓存永远是空的、重放永远没内容（真机表现与修复前一样）。现在**先按帧类型挡在外面**，非 UI 帧不参与归属判定。

### 验证

- `test/plugin_ui_registry_test.dart`：新增真机回归（空 scope 插件的 activity/panel 槽位在 `agent 回退 id` 作 team 作用域时可见、跨 team 切换仍可见、而限定 `t2` 的槽位在 `team-2` 下仍隐藏）。
- `test/plugin_ui_bridge_test.dart`：缓存 8 例（重放顺序 manifest 先于 update、同类型只留最后一个、多插件字典序、归属变化作废、下线作废、非 UI 帧不得清缓存）。
- `test/plugin_ui_replay_test.dart`（新）：真插件 → 真核心 → 真 WS——后连客户端收到补发的 `plugin_ui_manifest` 且**既有连接一帧都不多收**；插件下线后新连接不再收到该插件槽位。
- 全量：`tree_core` 719 通过 / 1 跳过，前端 170 通过，`tree_protocol` 29 通过，三处 analyze 零 issue。
  （`-j 4` 并发跑时 `message_interrupt_test` / `questions_api_test` 各有 1 例假失败，单独跑与默认并发全量均通过——属并发压测下的既知抖动，非本次改动引入。）

---

## #MCP 服务「首次信任确认」是死链（`needs_confirmation` 从未下发）

**状态**：**未处理**（2026-10-02 记录；用户口径：与 MCP 传输/懒连接那次改动分开，另开任务）。
**影响**：MCP 面板上"非可信启动器注册的服务需用户确认后再启动"这条安全链路**完全不生效**——
不会提示、不会拒绝启动，`McpTrustStore` 里存的口令也没人读。

### 现象

- 面板代码读取 `service['needs_confirmation']`，但核心从不返回该字段 ⇒ 恒为 `false`
  ⇒ `_confirmTrustIfNeeded()` 直接 return，`_promptTrust()` / 徽标永不出现。
- `McpTrustStore.checkLaunch(...)`（"宿主侧据此拒绝启动"的判定）**没有任何生产调用点**，只有单测在调。

### 根因与证据

- 核心全仓 grep `needs_confirmation` **0 命中**（`packages/tree_core`、`packages/tree_core_cli`）：
  `McpServerConfig.toApiJson()` 只给 name/transport/command/args/url/headers/builtin/enabled/scope。
- `lib/io/mcp_trust_store.dart` 只有定义与测试引用：`grep checkLaunch|isTrusted lib` 的命中全在
  `mcp_trust_store.dart` 自身与 `mcp_config_panel.dart` 的展示态计算。
- 信任结果存在**前端本地**（SharedPreferences），而"拒绝启动"必须发生在**核心**——两者之间没有通道：
  这是 M6a 留下的设计缺口（不是实现 bug）。

### 修复方向（待定夺）

1. 判定：由核心计算 `needs_confirmation`（需先定口径：所有 stdio 服务首次都要确认 / 仅非白名单启动器 /
   仅非面板渠道注册的服务）；
2. 存放：确认结果落到**核心侧**（`mcp.yaml` 该条目加 `trusted`），否则核心无从"拒绝启动"；
3. 执行：`McpService._connect` 前检查，未受信 ⇒ 拒绝连接 + 可读错误（文案沿用 `checkLaunch` 的语义），
   面板一键确认（新增 REST 动作或复用 POST 注册带 `trusted`）；
4. HTTP 传输不执行本地命令 ⇒ 不参与该流程。


---

## #6 重建的历史与「实发那一份」不逐字一致 → 长会话前缀缓存只命中 system 提示词

**状态**：**已修复**（2026-10-02；`tree_core` 816 通过 / 0 失败，新增回归用例钉住不变量）。
**影响**：长会话每发一条新消息，端点（DeepSeek 上下文缓存）只命中 ~12k token —— 正好是
system 提示词 + 压缩摘要，其余 **373k 全部按未命中价计费**；工具循环的每一跳同理。
即"发消息启动 tool loop 会对消息产生破坏性更改"。

### 现象（真机）

- 同一会话连续两次请求：`373,899 / 1,027` 与 `373,857 / 1,068`，**缓存命中都只有 12,288**。
- 数据现场：`%APPDATA%\Tree\data\agt_1790406811628_73afa9_44\ses_1790864583576_01e5cd_3`
  （905 条消息 / 水位线 192；system 提示词 12,018 字符 + 摘要 2,293 字符 ≈ 12k token）。

### 根因：`_buildMessages` 是**重新推导**，而不是复用"当初发出去的那份字节"

端点前缀缓存只在**逐字相同**的公共前缀上命中。重建路径有四处与实发不同（每一处都足以
让缓存从该条消息起整段落空）：

| # | 消息 | 实发（`LlmSession`） | 重建（`LlmAgentEngine._buildMessages`） |
| --- | --- | --- | --- |
| 1 | assistant 的 `tool_calls[].function.arguments` | 模型**原始流式串**（`llm_session.dart:376-383`，含空格/原样转义） | `jsonEncode(解析后的 Map)` → 规范形态，字节不同 |
| 2 | `role: tool` 的 content | `sessionStatusText`（含 `结果返回时间：<秒>`，`status_text.dart:13-18`）+ 门控结果 | 只有门控结果（状态前缀整段丢失） |
| 3 | 超长结果的重定向文件名 | `.self/results/<DateTime.now()>_<每次 run 从 1 起的序号>.<工具名>.result`（`llm_result_gate.dart` 原 `_nextPath`） | 每轮换名字 ⇒ 每轮**重写一份内容相同的文件**，提示里的路径逐轮变化 |
| 4 | 同一跳的"正文 + tool_calls" | **同一条** assistant（content + tool_calls） | 拆成"正文一条 + tool_calls 一条"；`reasoning_content` 还被 `trim()` 重排 |

证据（各处实测）：

- 消息 1：用真实数据 + 真实引擎重建请求，第 2 条消息（system/摘要之后第一条）就是那条
  `tool_calls` assistant：实发 `{"file_path": "notes/hello.txt", "start_line": 1}`、
  重建 `{"file_path":"notes/hello.txt","start_line":1}`。在有 373k 上下文的真机会话里，
  这条消息正好紧跟 system+摘要 ⇒ 缓存命中停在 ~12k。
- 消息 3：`E:\programs\Tree\desktop\.self\results\` 里 **42 个文件只有 14 份不同内容**；
  同一份 23,081 字符的 read 结果被写成 `20261002_103401_001` … `20261002_121305_001`
  **共 13 个文件**（`_cache` / `_seq` 是"每个 run 一个门控实例"，历史翻译每轮都会重跑一遍）。
- 复现用例：`packages/tree_core/test/llm_prefix_stability_test.dart`（修复前两条用例分别在
  消息 2 / 消息 3 处报"与上一轮实发不一致"；修复后全绿）。

### 修复（2026-10-02）

1. **落库"送模型的那一份"，重建时原样取用**（不再重新推导）：
   - `CoreMessage.toolArgumentsRaw` / `toolResultForModel`（`records.dart`，键
     `tool_arguments_raw` / `tool_result_for_model`，空则不写，老会话文件零变化）；
   - 实发时定稿：`LlmSession` 把原始参数串与"状态前缀 + 门控结果"随事件带出
     （`AgentToolStart.rawArguments` / `AgentToolEnd.modelContent`），
     `ConversationService` 落库；重建优先取这两份，缺了才回退旧口径。
2. **重定向落点改成内容指纹**：`.self/results/<工具名>_<FNV-1a 64 指纹>.result`
   （`ToolResultGate.fingerprint`，纯整数运算、无新依赖）——同一份结果永远同一个路径，
   不再每轮堆文件，提示文本逐字稳定。
3. **同跳正文与 tool_calls 合成一条** assistant、`reasoning_content` 逐字保留（不 trim、
   不插分隔符）：重建出来的消息序列与实发的**结构**也一致。

### 遗留（须知）

- **修复前落库的老消息**没有 `tool_arguments_raw` / `tool_result_for_model`，只能按旧口径
  推导 ⇒ 老会话里那些消息所在位置仍会对不齐。等它们被压缩 / 滚出窗口（或手动压缩一次，
  保留窗只剩新的几轮）后，缓存命中就能恢复到接近全量。
- 若端点把 `tool_calls.arguments` 原样规范化输出（与 `jsonEncode` 同形），老消息第 1 处
  差异不存在；第 2、3、4 处差异与端点无关，必然存在。

---

## #7 本地执行被「等输入」的子进程永久挂死（裸 `echo` 触发）

**状态**：**已修复**（2026-10-02）。三处：① `-NonInteractive` + 关掉子进程 stdin；
② 本地**软**超时 → hook 模式（超时不再杀进程、转后台并在结束时唤醒 agent）；
③ terminal 提示词写明 hook 模式可以"做别的事 / 直接结束本轮等唤醒"。
回归用例：`tree_local_exec/test/exec_no_interactive_hang_test.dart`、`exec_soft_timeout_test.dart`、
`tree_core/test/terminal_soft_timeout_test.dart`。**需重建核心 exe 才对安装版生效**。

**影响**：一次 terminal 调用就能把整轮会话卡死——**没有超时、没有取消路径**，模型只能干等，
用户看得到「工具执行中，请稍候…」却永远不会返回。

### 现象（真机）

- 2026-10-02 13:01:23，会话 `ses_1790864583576_01e5cd_3` 发起
  `echo "=== 上轮文件最近提交 ==="; git log --oneline -3 -- …; echo; echo "=== README/known-issues … ==="; …`，
  到 13:15 仍未返回（>13 分钟），UI 一直「工具执行中」。
- 进程现场（`Get-CimInstance Win32_Process`）：`pwsh.exe` PID 39276（父进程 `tree_core.exe`）活着、
  CPU 0.65s、**4 秒内读写计数一个都不动**、没有任何子进程；同轮 `conhost.exe` 是它的 console。
- 把它的 console 附上来读屏（`AttachConsole` + `ReadConsoleOutputCharacterW`）只有三行：

  ```
  cmdlet Write-Output 位于命令管道位置 1
  请提供以下参数的值:
  InputObject:
  ```

  —— PowerShell **正在等 stdin 输参数**（读屏时探针自己的输出正好接在 `InputObject:` 光标后，可佐证光标停在那里）。

### 根因：两条各自"合理"的设计叠在一起

1. `echo` 在 PowerShell 里是 `Write-Output` 的别名，而它的 `-InputObject` 是**必填**参数：
   裸 `echo;`（无参数）⇒ PowerShell 弹参数提示并**读 stdin**。
2. `LocalWorkspaceIO.exec` 用 `Process.start(..., runInShell: false)`，Dart 侧给子进程的 stdin 是
   **一条永不写入、也永不关闭的管道**（没有任何一处关过它）；而本地执行的活性判据是
   「进程还活着」（`local_workspace_io.dart:435-437`，M9 1.1 明令取消静态总时长硬超时）
   ⇒ 没人喂输入、也不判超时 ⇒ **永久等待**。

即：**只要命令里有任何一处会读 stdin 的写法（裸 `echo`、`Read-Host`、git 凭据提示、`pause`/`choice`、REPL），
本地执行就会永久挂住。**

### 证据（可复现）

用包自己的 `Shell.argsFor` + `Process.start` 逐条实测（一次性探针已删，结论固化进新用例）：

| 用例 | 命令 | 结果 |
| --- | --- | --- |
| A | `echo; echo after-bare-echo` | **10s 不返回**（超时后杀掉），stdout 空 |
| B | `echo "hello"; echo "world"` | 593ms 退出，码 0 |
| C | 现场那条命令（含裸 `echo;`） | **10s 不返回**，stdout 已吐出首个 `echo` 与两条 `git log` 结果 |
| D | 同 A，但 spawn 后 `stdin.close()` | 707ms 退出，stderr `Write-Output: … 缺少一个或多个必需参数: InputObject。` |
| E | 同 A，参数加 `-NonInteractive` | 699ms 退出，同上 stderr |

### 修复（2026-10-02）

1. **`Shell.argsFor` / `Shell.argsForScript` 加 `-NonInteractive`**：PowerShell 的参数提示、
   `Read-Host` 之类**立刻变成错误**，而不是等输入（D/E 实测）。
2. **spawn 后立刻关掉子进程 stdin**：`LocalWorkspaceIO.exec`（`await process.stdin.close()`）与
   `TerminalHooks.start`（后台 hook 同理）——原生子进程（git 凭据、`pause`、REPL）也只拿到
   EOF 报错，不再静默挂死。

### 验证（2026-10-02）

- `tree_local_exec`：**159 通过 / 1 跳过**（新增"裸 echo 不挂"与"软超时交出活着的进程"两组用例），
  `dart analyze lib test` 干净；
- `tree_core`：**823 通过 / 1 跳过**（新增 `test/terminal_soft_timeout_test.dart`：软超时转后台 +
  结束回调唤醒 + 提示词断言），`dart analyze lib test` 干净。

### 兼容层：裸 echo 直接补成空串（2026-10-02）

`-NonInteractive` + 关 stdin 只是"让它别再挂死"，根因还在：模型照 cmd 习惯写裸 `echo;`。
与 `&&` / `||` 的处理同一路数，现在在包装层直接兼容：

- `Shell.translateBareEcho` 把**命令位置上无参**的 `echo` / `write-output` 补成 `echo ''`
  （cmd 语义：输出一个空行）。只认命令位置，且后面必须紧跟 `;` / 换行 / `|` / `)` / `}` / 行注释 / 结尾，
  所以 `echo hi`、`echo $x`、`function echo {}`、引号内的 `echo` 一律不动；拿不准（引号不闭合、
  here-string、块注释）整体原样返回——与 `translateLogicalOperators` 同一条"保守回退"口径。
- 接线顺序：**先** `translateBareEcho`（在模型原始命令上认命令位置最准）**再**折叠 `&&` / `||`。
- 于是三层防护：① 兼容翻译（不再进入交互）；② `-NonInteractive`（其余提示立刻报错）；
  ③ 关掉子进程 stdin（原生子进程只拿 EOF）。第 ④ 层才是 300s 软超时转后台。
- 用例：`test/shell_translate_test.dart` 新增"裸 echo 兼容翻译"组（补空串 / 不动的情况 / 保守回退 +
  包装层接线），`test/exec_no_interactive_hang_test.dart` 新增"裸 echo 真的输出一个空行"（真机跑）。

### 遗留项：本地软超时 → hook 模式（2026-10-02 已实现）

原来只有远端 `adoptDetached` 有"不终止、转后台"的兜底；本地是"进程活着就永不超时"，
所以卡死的命令只能靠手杀。现在本地也接上了：

- `LocalWorkspaceIO.exec(timeout:)` 的语义改回可用，但是**软**的：到点仍在跑就
  **不杀进程、不丢输出**，抛 `LocalExecStillRunning`（携带 `RunningLocalExec`：pid、退出码 future、
  输出快照）；`Duration.zero`（默认）= 永不软超时（老行为）。
- terminal 接住它：`TerminalHooks.adoptRunning` 把**还活着的本机进程**登记成后台任务——
  `HookTask.process` 非空 ⇒ `hook_action=cancel` 杀得掉；退出时补写"完整输出"到日志并回调
  `onFinished` ⇒ 经 `conversation.wake` 自动唤醒 agent；返回文本写明"本轮不必继续等它：可以
  接着做别的事，或者**直接结束本轮**，结束时自动唤醒你"。
- 缺省软超时 **300s**（`timeout_seconds`，0 = 永不软超时）；**没接 hook 时不启用**——登记不了
  后台任务时，老口径"一直等"反而更诚实。
- 提示词（terminal 的工具描述）同步写明：`hook` 模式下可以接着做别的事、或者直接结束本轮
  （结束 tool loop），任务结束会把 `[terminal hook]` 完成提示注入会话把你唤醒。

仍留在桌上的：

- 事故里那两次已发出的命令都是**手动杀掉**（`taskkill /PID <pid> /T /F`）才让会话继续的；
  修复只对重建核心之后新起的命令生效。
- SSH 失联转后台的 `detached` 任务**不会**自动唤醒（本机拿不到远端退出），返回文本现在也如实
  写了这一点，避免模型干等。

---

## #8 核心重启后「冷 → 热」的 Spec 快照让 `[0]` 换字节 ⇒ 整条前缀缓存作废（0 命中）

**状态**：**已修复**（2026-10-02；按用户要求把系统提示词**按会话钉住**）。
**影响**：核心重启后的前 1~2 条消息会**整条前缀 miss**（68k 会话按全价付一次）；修复前用户连续遇到两次。

### 现象（用户第三次反馈，含对我的关键更正）

- 用户原话：**"压缩后是 32k，跑了一圈后再发消息变成了 68k。再发消息结果 0 命中"**。
- 卡片：`68,049 / 1,132`（无缓存行 = 0 命中）→ `73,560 / 1,205`（缓存 72,832）→
  `72,874 / 462`（缓存 71,936）。**同一轮内**第 2/3 跳 98.7%~99%（历史逐跳稳定），
  只有"新消息的第一跳"整条 miss。
- 我第一版结论（"压缩那一跳的固有代价"）**是错的**：压缩把 prompt 从 490k 压到 32k，而对不上
  的那一跳是**压缩之后又跑完一轮**才发的（用户更正）。

### 根因：⑦ 索引 / ⑧ 已选全文两处快照是**异步**补热的

`SpecService` 的 `indexSnapshot()` 冷的时候返回 `renderIndex(_builtinDocuments())`（只有内置模板）
并起一个后台全量扫描；`selectedSpecsSnapshot()` 冷的时候返回**空串**（整段不注入）再后台补扫。
它们拼进 `systemPromptWithWorkspace()`，也就是消息序列的 `[0] system`。

真机量化（本机数据 + 真实代码，2026-10-02）：

| | ⑦ Spec 索引 | ⑧ 已选 Spec 全文 | 两段合计 |
| --- | --- | --- | --- |
| **冷**（重启后、还没扫过） | 623 字（只有 4 条内置模板） | **0 字** | 865 字 |
| **热**（后台补扫完成） | 908 字（多出工作空间的 `desktop` / `flaky`） | **7,388 字**（`general-task` 全文） | 8,567 字 |

第一处不同在第 **645** 字 ⇒ 从 `[0]` 里那一点往后**全部**是新字节；而 `[0]` 在消息最前面，
整条前缀（含 68k 历史）因此全部对不上 ⇒ 0 命中。时间线也对得上：核心 13:34:56 重启（冷），
第一轮用冷串（32k），后台扫完，**下一轮**用热串（68k）⇒ 0 命中。

### 修复（2026-10-02，按用户要求定稿：**中间不切 system prompt**）

用户原话：**"要求在中间不切 system prompt（用快照），system prompt 只在会话初始化或
compact 后，发消息不引起系统提示词更新"**。据此实现：

1. **按会话钉住**：`ConversationService._systemPrompts`（键 `agentId|sessionId`）。
   `_contextOf` 取的是**钉住值**，不是每轮现拼。
2. **只有三处重建**：
   - 会话初始化（本进程第一次为该会话拼装）；
   - **compact 之后**（每轮入口的自动压缩 + 工具循环内压缩都算）——此时前缀本来就要重写，
     重建不额外亏；
   - `invalidateSystemPrompt`：用户**显式**改 agent 配置（`PATCH /api/agents`）或重置工作空间
     （`POST …/reset`）时调用。**发消息永远不调它**。
3. **重建前先热 ⑦/⑧ 快照**：`SpecService.ensureSnapshots(agentId, sessionId)` 只在冷的时候真的扫一次，
   由 `ConversationService.promptStatePrewarm` 在**拼 `AgentRunContext` 之前** await（必须在这里：
   `systemPrompt` 进引擎前就拼好了）。这样重启后的第一轮直接拿到"热串"，与重启前逐字相同，
   跨重启也不再白丢一次。

### 这个决定的直接后果（须知）

- 会话**中途** `spec select / create / update` 不再立即改变系统提示词：
  `spec select` 仍会把规范全文作为**工具结果**返回（当轮模型看得到），但 ⑧ 章进 system 要等下一次
  compact。这是"发消息不重建"的必然代价；如果希望"显式挂规范立刻生效"，可以在 `spec` 工具成功时
  也失效一次（那属于用户/模型的显式动作，不是发消息）——**目前未做，待定夺**。
- 每跳 usage 仍不落库（`messages.jsonl` 只记每轮最后一跳），排查只能靠卡片 + 落盘行对数字。

### 配套策略：工具表**按"发消息"刷新**，不进钉住（2026-10-02 用户要求）

用户原话：**"system prompt 不中途重建，但 MCP 与 plugin 产生的工具至少要在每次发消息时刷新"**。

- 工具表在请求体的 `tools` 字段里，**不参与消息前缀** ⇒ 每次刷新不伤缓存；
  系统提示词在第 0 条消息里 ⇒ 一变就整条前缀作废。两者因此是不同处置：一个钉住、一个每轮现取。
- 现状（未改代码，本来就是刷新语义）：`LlmAgentEngine.run` 每次运行都调
  `toolRunner.specsFor(agentId, sessionId)`；`WorkspaceToolRunner.specsFor` 现取
  `McpService.allTools()` 与 `PluginTool.dynamicSpecsFor(...)`（后者是"缓存 + 失效点"，
  插件上线 / 下线 / 重启后下一次取用即更新）。源码里那句注释就是这条口径：
  "**工具表刷新处**（模型每轮生成前都走这里）"。
- **防回归用例**：`test/tool_list_refresh_test.dart`——第二轮"服务就绪"后新工具
  （`mcp__demo__ping`）必须立刻出现在该轮请求的 `tools` 里，**同时**系统提示词仍是第一轮那串
  字节。谁把工具表缓存进"钉住的上下文"，这条就红。既有的插件侧覆盖见
  `test/plugin_tool_table_test.dart`（上线/下线 ⇒ 工具表变化 + 缓存失效点）与 `plugin_hot_apply_test.dart`。
- 范围：**同一轮内**（tool loop 的后续跳）工具表在 `LlmSession` 里固定——符合"每次发消息刷新"；
  若要"每一跳都刷新"需在 `LlmSession` 每跳重取（tools 不在前缀里，不影响缓存），**目前未做**。

### 验证（2026-10-02）

- 新增 `test/tool_list_refresh_test.dart`（工具表每轮现取 + 系统提示词不变）。
- 新增 `test/system_prompt_pin_test.dart`：① 外部来源（Spec 索引 provider）变了，第二轮**仍是同一串
  字节**；② `invalidateSystemPrompt` 之后才重建。
- `tree_core` 全量 **823 通过 / 1 跳过**，`dart analyze lib test` 干净。

---

## #9 leader 在团队会话里 `wait_for` 后再无回复 + 成员干活的会话与用户所在会话不一致

### 现象（用户真机，2026-10-02 14:30–14:32）

Test 团队（leader `agt_1790848305616_be41c9_3`，成员 Developer `member_1790922416419_8ad203_d`）：

1. 用户在 **Test 的团队会话**里说"让他写一个 hello world 的 .http"：leader 派发成功（`message send_message`
   卡片刻着成员 id），接着 `wait_for` 卡片返回 `outcome: completed`——**然后这个会话就再没有
   任何回复**（用户原话："wait_for 结束后 Test 竟然没被唤醒"）；
2. teammates 窗口里 Developer 全程像"没反应"（进度页/日志 Tab 都是空的）；
3. Developer 的交付回信出现在 **Test 的默认会话**里，而不是用户发消息的那个会话（用户原话：
   "Developer 的回信被发到了 Test 的默认会话"）。成员自己则是在**它自己的默认会话**里干完的活。

### 证据（本机数据）

- `data/agt_...be41c9_3/ses_1790921516531_3927f4_3/messages.jsonl`：最后一条就是
  `tool_name=message / action=wait_for` 的工具结果（14:31:08），其后再无任何 agent 消息。
- `data/member_...8ad203_d/session_default/messages.jsonl`：Developer 干活全过程（派活消息 + write + read +
  terminal + 汇报 + 最终文本）——**不在团队会话里**。
- `data/agt_...be41c9_3/session_default/messages.jsonl`：`[来自 Developer] 【任务完成】…`（14:31:00）
  与 Test 的回复（14:31:13）——回信落到了**默认会话**。
- `workspaces/member_...8ad203_d/.self/activity.log`：只有两行 `[start(成员)]/[done(成员)]`，
  证明成员**确实执行了**（不是没接单）。

### 根因 1：打断只按 agent 找在途轮次，跨会话也会被掐掉

- `ConversationService._interruptForNewMessage` 从 `_running[agentId]` 取在途 token，`deliver()`
  （团队消息，`conversation_service.dart` 的"团队消息也是有人对它说话"分支）与 `user_message` 一样
  会调用它；
- 取消是**协作式**的：`llm_session.dart` 的轮次循环开头就是
  `if (isCancelled()) { yield AgentDone(cancelled: true); return; }` ⇒ 被打断那一轮在**下一次 LLM 跳之前**
  就收尾，工具结果之后不会再有正文；
- `conversation_service.dart` 收尾时 `cancelled && token.interrupted` **刻意不推**"已停止本轮生成"
  （插话语义：用户刚发的话就是上下文）——于是另一个会话里表现为"答复凭空消失"。
- 本机时序完全对上：leader 14:30:42 起 `wait_for` → 14:31:00 成员回发触发 `deliver()`（落 leader 默认会话）
  → 在途 token 被置 cancelled → 14:31:08 `wait_for` 返回并落 tool 结果 → 下一跳发现 cancelled ⇒ 直接收尾。

### 根因 2：agent 侧派活的会话缺省与用户侧不一致

- `message` 工具的 `session_id` 缺省是 `session_default`（`TeamMessageDispatcher._sessionOf`）；
- 用户侧接口 `POST /api/agents/{leaderId}/teammate/{memberId}/message` 则**带当前会话**
  （`lib/io/api_service.dart` 的注释写得很清楚："不传则落到默认会话，成员进度不会出现在当前 teammates 窗口"）；
- `TeammateDetailPage` 的历史（`getConversationHistory(memberId, sessionId)`）与实时帧（`session_id`
  不等于当前会话就丢弃）都按当前会话过滤 ⇒ 派活落到成员默认会话、回信落到 leader 默认会话时，
  用户在团队会话里两头都看不到。

### 修复（2026-10-02）

1. **运行链改成会话级：同一 agent 的不同会话并行**（`packages/tree_core/lib/src/agent/conversation_service.dart`）：
   运行键从 `agentId` 改成 `agentId|sessionId`（`_RunToken` 记 `agentId` + `sessionId`，`_chains` / `_running`
   都按它索引）⇒ **跨会话的消息既不打断、也不排队**（两条链并行发言），同一会话内仍串行、仍会插话打断
   （同一会话的流式片段交错会污染前端 `msg_chunk` 追加）。配套三处：
   - `_interruptForNewMessage(agentId, sessionId:)` 只找本会话那条链，并且只 `questions.cancelForSession`
     （别的会话可能也在等人回答，不能一起取消）；
   - `cancelAgent`（`stop`）是 **agent 级**的：该 agent 的每个在途会话都要取消（epoch 仍按 agent 作废排队任务）；
   - `agent_status` 的 `idle` 只在"该 agent 一个在途轮次都不剩"时才广播——前端 working 集合是按 agent 记的，
     否则会话 A 先结束会给还在跑会话 B 的 agent 误报"空闲"。
   理由：各会话历史互相独立，在途那一轮**根本看不到**别的会话的消息；跨会话打断只会白白毁掉那一轮的答复。
2. **派活/回发继承发起会话**（`packages/tree_core/lib/src/tool/message_tool.dart`）：
   `MessageTool.run` 在 `session_id` 缺省时补 `invocation.sessionId`（`ToolInvocation` 本来就带会话），
   显式传 `session_id` 的调用方仍然优先；schema 描述同步改为"缺省 = 发起这一跳的会话"。
   派活落发起会话后，成员的执行与回信都留在同一个会话里，teammates 窗口与主会话都能看到。
3. **成员与 team leader 共享工作目录**（新增 `packages/tree_core/lib/src/team/team_workspace.dart`）：
   `teamWorkspaceFor(agent, lookup)` 一路向上解析到团队 TOP，返回 `owner` + `owner.workspace_dir`；
   **成员自己 yaml 里的 `workspace_dir` 不生效**（否则"共享"就成了可被旧配置悄悄覆盖的软约定）。
   四个解析点全部改走它：CLI 的 `WorkspaceToolRunner.resolveWorkspaceDir`（**工具根**）、
   CLI 的 `TeamMessageDispatcher.workspaceDirOf`（文件投递 / 活动日志）、`FileService.rootFor`（文件面板）、
   以及系统提示词里的 `teamWorkspaceProvider`（接线在 `CoreServer.start`，`close` 时按身份解绑）。
   TOP 自身 owner == 自己 ⇒ **既有 agent 的工具根与提示词字节完全不变**（不碰前缀缓存）。
   旧成员无需迁移：它是 `workspace_dir: ""`，解析时自然跟到 TOP。
4. **成员在左栏的可见性（同日二改）**：先判"成员不独立出现在左栏"（列表只喂 `teamId` 为空的顶层
   agent），同日**二改为允许出现**——左栏列出全部 agent，`railAgentsOf` 只决定顺序（顶层在前、成员紧跟
   它的 TOP，找不到 TOP 的兜底列在末尾），不再过滤；`_agents` 本来就完整，按 id 找 agent（提问导航 /
   执行器注册 / 删除）不受影响。其余口径不变：成员仍复用 leader 的工作目录与 SSH（见第 3 条）。
5. **移除「消息切入设置」**：`ApiPaths.settingsMessageCutin` 常量、`CoreSettings.messageCutinDirect`
   （字段 / getter / setter / applyMap / toMap / extra 白名单）、`core_server` 的
   `GET|POST /api/settings/message-cutin` 两个端点与 `_getMessageCutin`/`_setMessageCutin`、
   前端的 `ApiService.set/getMessageCutinDirect` 与设置页「消息切入模式」卡片（含本地
   `message_cutin_direct` prefs）全部删掉；三个测试里的对应用例同步清理。
6. **私有状态按 agent 分栏：`<共享根>/.tree/<agent_id>/.self/`**（新增
   `packages/tree_core/lib/src/agent/private_workspace_io.dart`）：规范与工具提示里写的
   `.self/…` 是**模型口径**，由 `PrivateWorkspaceIO`（同时装饰 `WorkspaceIO` 与 `WorkspaceFiles`，
   在 `WorkspaceToolRunner._ioFor` 包一层 ⇒ 工具、Spec、系统提示词、结果门控、插件文档播种
   全部生效，本地与 SSH 共用一份）**单向**翻译成 `.tree/<agent_id>/.self/…`；活动日志路径
   （`memberLogPath` / `_activityPath`）同步改到该分栏。用装饰器而不是改常量：`.self` 这条口径
   散在规范文本、工具描述与 `SpecService.specDir` / `SystemPromptStore.promptPath` /
   `kPluginGuideWorkspacePath` / `ToolResultGate.resultsDir` 里，装饰器让它们一个都不用改。
   核心启动时把旧 `.self` **一次性迁移**到 TOP 的分栏（`migrateLegacySelfDir`，幂等）。
7. **成员跟随 leader 的 SSH**（`teamSshConfigFor`）：成员自己没有 `ssh:` 配置时用团队 TOP 那份

## #11 源码编辑器（着色 / 编辑保存 / 分屏）的边界与取舍

- **只编辑纯文本**：图片 / PDF / Office 这类复杂格式一律只读（写回去等于毁文件）；含 NUL 的二进制同样只读；
  **被截断的大文件**也只读——保存等于把文件截短。三种拒因都在标题栏如实写出来，不是灰着不给点。
- **分屏里同一个文件的两个窗格共享一份缓冲**（不是两份各写各的缓冲）：同一个 `CodeEditingController` + 一份
  `dirty` / `saving` / `loadedSize`（`lib/ui/services/editor_buffer.dart`），一边打字另一边立刻可见，
  谁保存都只发一次 PUT 且两边一起变成已保存 ⇒ **不存在"两份缓冲互相覆盖"**。此前"非活动窗格强制只读"的口径已被推翻；
  控制器归缓冲所有，同文件双开时先关掉的那个窗格不会 dispose 它，两个窗格都关掉才释放。
- **外部改动靠 `if_size` 检测**：保存时带上"我读到的那份大小"，磁盘现值不符 ⇒ 409 ⇒ 让用户在
  「覆盖保存（force）/ 放弃我的改动并刷新 / 取消」里选，绝不静默覆盖别人的改动。
- **编码跟随工作空间 IO**：UTF-8 文件写 UTF-8；原本不是 UTF-8 的按原代码页写回，**绝不静默转码**
  （宁可失败，也不把用户的 GBK 文件变成乱码）；新内容 > 1 MiB 时按 UTF-8。
- **自动保存只有"失焦"与"离开"两种触发**（可在设置里关掉改成纯手动 Ctrl+S），**没有定时器**：
  定时写入会打断正在输入的思路，而"每次按键都写盘"会把编辑器变成磁盘压力源。
- 前端把"源码"这一档叫**代码视图**（着色 + 可编辑），"文本"那一档仍是只读的 `SelectableText`。

## #12 集成终端（Ctrl+J）：PTY 平台层与远端（SSH）分支
### PTY 平台层的五个反直觉现象（真机踩出来的，都反直觉且都已修）

1. **`LocalAlloc` 不清零会偶发崩**：`STARTUPINFOW` 用 `LMEM_FIXED`（不清零）分配时，`lpDesktop`/`dwFlags`
   是垃圾值，`CreateProcessW` 会在 `wcslen(垃圾指针)` 上访问违例（0xC0000005）——首次调用拿到新页（全零）
   侥幸能过，第二次拿到复用页就崩。必须 `LMEM_ZEROINIT`。
2. **`HPCON` 要当值传**：`UpdateProcThreadAttribute(..., PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE, hPC, sizeof(HPCON), ...)`
   ——传 `&hPC` 会让子进程以 `0xC0000142 STATUS_DLL_INIT_FAILED` 立刻退出（微软示例与 node-pty 都是当值传）。
3. **必须 `dwFlags |= STARTF_USESTDHANDLES` 且三个 `hStd*` 都留 NULL**（官方示例里没有）：不加的话伪控制台属性
   等于白设，子进程会挂到**调用方自己的控制台**上——cmd.exe 把横幅打到宿主控制台、随即以 0 退出，
   而伪控制台那头只收到一串开关模式的空序列。
4. **读 isolate 的 `ReceivePort` 必须显式关**：不关的话 Dart VM 认为还有待处理事件，`dart run`/测试进程不退出。
5. **自定义文本输入连接必须带 `viewId`，否则文字被静默丢掉**（用户 2026-10-04：「模拟终端现在中英文都无法输入」；
   本条属**前端**踩的引擎坑，与 PTY 同一条"终端能打字"的链）。Windows 端 `TextInput.setClient` 会校验
   `client_config` 里的 `viewId`，缺了直接回错误（`Could not set client, view ID is null.`，见
   `shell/platform/windows/text_input_plugin.cc`）⇒ 平台侧 `active_model_` 一直是空的，而
   `FlutterWindowsView::SendText` → `TextInputPlugin::TextHook` 在 `active_model_ == nullptr` 时**直接 return**
   ⇒ 键盘交出来的 WM_CHAR 全被丢掉。Dart 侧 `TextInput.attach` 是 fire-and-forget，错误不会冒到界面上，
   现象就是"终端一个字都打不出来"。修法：`attach(viewId: View.of(context).viewId)`，并由
   `test/terminal_panel_test.dart` 钉住发给平台的配置。
   同一链路上还有第二个反直觉点：**键事件被判 `handled` 就不再派发文字**（`keyboard_manager.cc` 的
   `HandleOnKeyResult`：`if (handled) { return; }` 之后才 `DispatchText`）——所以终端对可打印字符必须判
   `ignored`、让平台把 WM_CHAR 交给输入法通道；两条合起来才是"终端能打字"的完整契约。

### PTY 的其余取舍

- **POSIX 分支没在真机验证**（本机 Windows）：只保证编译通过与参数形状有据可依（Linux `script -qefc`，
  macOS/BSD `script -q /dev/null`）；**script 后端做不到改尺寸**（拿不到 pty 主设备 fd），只记日志不抛，
  README 已如实标注；对应测试是跳过状态。
- **关会话时子进程的退出码是 `0xC000013A`（STATUS_CONTROL_C_EXIT）而不是 0**——这是
  `ClosePseudoConsole` 的正常表现，不是失败；接口不暴露 pid，验证的是「close 后 exitCode 在 15s 内收口」。
- **ConPTY 不是逐字节透传**：它自己维护屏幕缓冲、把子进程输出重新编码成 VT 序列再给我们（cmd.exe 能正常显示
  就是因为它）。所以"原始字节"指的是**我们这一层不解码、不清洗**——测试只断言"ESC 序列原样到达 +
  灌非法 UTF-8 不崩且会话继续可用"，没有断言非法字节逐字节重现。

### 远端（SSH）分支：真实边界与未验证项

**状态（2026-10-26 校准）**：本节记录的接线位置已被 A5 删除——`packages/tree_core/lib/src/terminal/`
整目录不存在，核心不再持有 PTY。**现行实现见 [known-issues #37](#37-集成终端迁移后无承接方pty-数据面延后)**：
SSH 终端由 `ssh_executor` 复用 `tree.agent` 已登记的租约，会话走 REST、输出走广播站。
**真机 sshd 链路仍未验证**（门控测试只在具备环境时跑）；下文保留为当时的事实与取舍记录。

**影响（修复前）**：Ctrl+J 的集成终端此前对**所有** SSH agent 一律回"暂不支持"；跟随团队 TOP SSH 的**成员**更糟：
判据只看 `agent.sshConfig`，成员自己那份是空的 ⇒ 被当成"本机"，在**本机工作目录**里起一个终端。

#### 先前的错误结论（已推翻）

旧口径写的是"SSH 通道只有一次性 exec，没有伪终端与流式会话"（`packages/tree_core/lib/src/terminal/`
的注释与 README、`lib/README.md` 的不变量 14、`CHANGELOG`）。**这对协议本身是错的**：SSH 的 session
通道支持 `shell` 与 `exec`，两者都能带 `pty-req` 拿真 PTY，dartssh2 也有 `SSHClient.shell()` /
`execute(..., pty:)`。实际缺的只是"我们没接线"，不是"远端做不到"。

（本仓库此前没有 #12：这条旧结论只散在上面的几处注释/文档里，没有进本文件。这次把它**收进来并改写成真实
边界**；`lib/README.md` 的不变量 14 属前端侧文档，按分工由协调者同步，本条目是权威口径。）

#### 现在的实现（判据与形状）

- 判据改成**有效 SSH**：`teamSshConfigFor(agent, store.agent) != null`（成员跟随团队 TOP 的 SSH）。
  本机 cwd 仍走 `files.rootFor(agent)`；远端分支的 cwd 由 `SshWorkspaceIO` 自己解决，核心不解析远端
  路径、也不回传本机路径（远端分支的 `terminal_ready.cwd` 是空串）。
- 形状：tree_local_exec 的 `SshShellChannel`（原始字节输出 / 写入 / 改尺寸 / 退出码 / 幂等 close），
  dartssh2 实现是 `DartSshTransport.openShell`，经 `SshWorkspaceIO.openShell` 透传（**复用缓存的那条
  连接**），再由 tree_core 的 `SshPtyAdapter` 接到 `PtyProcess`。
- `command` 为空 ⇒ `shell(pty:)` 开远端**登录 shell**；非空 ⇒ `execute(cmd, pty:)`，即远端登录 shell 以
  `-c` 执行（就是 `ssh -t host '<cmd>'`），退出码是**命令**的。**不用"把命令写进 shell 通道"**：真实
  dartssh2 的 `SSHClient.shell()` 没有 command 参数，写进 PTY 后拿到的退出码属于 shell，命令跑完 shell
  还活着，与本地 PTY（命令跑完即退出）语义不一致。
- 远端工作目录：`SshWorkspaceIO.openShell` 把**自己的远端根**作为工作目录；`shell` 请求没有 cwd 参数，
  因此登录 shell 分支会写一行 `cd '<远端根>'`（**这行会被远端 shell 回显**，如实标注）。

#### 真实边界（远端 sshd 侧）

- 远端 sshd 必须允许 `shell` / `pty-req`：`PermitTTY no` / 受限的 `ForceCommand` 会被
  `SSHChannelRequestError` 拒绝，我们把它包成可读的 `WorkspaceIoException`（终端回 `terminal_error`），
  **不会**静默降级成无 TTY 的一次性 exec。
- 只请求 `pty-req` 的 **term type / 行列 / 像素尺寸**（`SSHPtyConfig`），**不带 termios 模式**
  （`sendPtyReq` 的 `terminalModes` 参数没有被 `SSHPtyConfig` 暴露）⇒ 远端拿到的是默认终端模式。
- **没有 X11 转发、没有 ssh-agent 转发**：`SSHClient.shell()` 只在显式传 `x11:` / `agentHandler` 时才
  请求，我们都没接（远端 `git push` 之类若依赖 agent 会失败）。
- 输出是**原始字节**（不解码、不清洗，与本地 PTY 同口径）；PTY 模式下 stderr 通常被 sshd 并进 stdout，
  实现仍把 stdout + stderr 两路都灌进同一个流，一块字节都不丢。
- 判活复用既有 `SshLiveness`：终端输出有数据流动时记一次心跳（"数据在动 = 链路活着"），心跳本身仍由
  `DartSshTransport` 的定时器负责；`close()` **只关这条会话通道**，绝不 `SSHClient.close()`
  （SFTP / exec / 文件面板与它共用连接）。
- `exitCode` 一定收口：远端退出 / 对端关会话 / 链路断开 / 我们主动 close，四条路径都给结果，拿不到退出
  状态时给 **-1**（与 `DartSshTransport.run` 的 `?? -1` 同口径）；`close()` 幂等。

#### 还没验证的（谁要做谁看）

- **没有真机 SSH 目标验证过**：`DartSshTransport.openShell` 一行都没在真 sshd 上跑过。现有覆盖是假通道
  契约单测（`packages/tree_local_exec/test/ssh_shell_channel_test.dart`）与假 starter 的终端服务单测
  （`packages/tree_core/test/terminal_service_test.dart`），它们证明的是形状与生命周期，不是"远端真的能
  打字"。门控真机用例（`TREE_SSH_TEST_HOST/USER/KEY`）目前仍只覆盖 SFTP + exec，**没有** shell 通道。
- 登录 shell 分支的 `cd '<远端根>'` 回显，以及非 POSIX 远端（Windows OpenSSH）下 `cd ... && ...` 的行为，
  都没有验证过。
- SSH 分支**收不到** `command`（`SshPtyStarter` 签名里没有它）⇒ 远端一律登录 shell；要"命令终端"
  得先扩这个签名，**不要**为了它退回本机执行。

## #13 核心启动被外设预热拖住（界面看到的是「核心进程未能启动」）

**现象**：偶发（而且确实越来越频繁）地停在
「核心进程启动失败：Bad state: 等待核心进程握手超时（25s）」。

**根因**（不是玄学，也不是"核心整体变慢"）：核心进程的 stdout 首行握手是界面判"核心可用"的**唯一**依据，
而 CLI 的启动序列把两件**外设预热**排在了握手之前：
1. `mcp.refresh()` —— 逐个连 MCP 服务并 `listTools()`；MCP 客户端的**首次连接没有超时参数**
   （`mcp_client.dart` 的类文档写着"跑多久由心跳说了算"），一家半死的服务就能把它挂住
   （最终由判活窗口 ~30s 收口）；
2. `plugins.start()` —— 逐个 spawn 插件再 `listTools(timeout: 20s)`，而且是**串行**的：两家不通就是 40s。
两段相加超过界面的 25s 握手超时 ⇒ 用户看到"核心进程未能启动"，而核心其实还在老老实实连外设。

**修法**（断言见 `packages/tree_core/lib/src/server/README.md` 不变量 13）：
- 握手**不再等**外设：绑定回环端口、打印握手之后，才 `unawaited` 地开始预热；
- 预热**并行 + 有界 + 绝不抛**（`boot_warmup.dart`，预算 3s；超预算只记日志，未结束的任务继续在后台跑）；
- 模型真正干活那一轮由 `LlmAgentEngine.awaitReady` 有界等一次预热——否则会出现"第一轮悄悄少掉
  插件/MCP 工具"这种更难查的回归；
- 每一段都往 stderr 打 `[core:boot]` 分段耗时，"启动慢"从此是可归因的数字；
- 回归测试：`packages/tree_core_cli/test/cli_serve_test.dart` 用**两个永不回协议的假外设**（插件 + MCP）
  钉住"握手必须在 15s 内发出"（旧路径 ≥50s）。实测修复后该用例握手耗时 **3514ms**（含 `dart run` 编译在内）。

**边界（须知）**：
- 预热超预算时，那一轮对话**暂时**不带插件/MCP 工具（日志会写明），预热完成后自动补上
  （插件上线本来就会让工具表失效重建）；
- 预热窗口内界面拿到的插件快照可能是空的，`plugin_status` 增量到达后会自行合并；
- MCP 首次连接的最终上限仍由**判活窗口**（心跳间隔 × 连续未响应拍数）决定，不是由这里的 3s 预算决定：
  预算只管"界面与对话不再等它"。

## #14 中栏右侧「滑块乱跳」（自绘滑块旁边还活着一条原生 `Scrollbar`）

**现象**（用户 2026-10-03，附 58×374 截图）：主对话框（中栏会话区）右侧的滑块乱跳；同一条窄带里能看出
"两条短棒"，一条稳、一条跟着滚动乱动。

**根因**：`571c7cd`（"中栏改成按全局下标寻址的消息窗口"）把右侧滑块**自绘**成 `MessageScrollbar`
（按全局下标算几何；文件头还专门写明"原生 `Scrollbar` 跟随估算范围，窗口化列表里必然乱跳，故自绘"），
但**没有关掉原生那条**：桌面 `MaterialScrollBehavior.buildScrollbar` 会给每个竖向 `Scrollable` 自动包一条
Material `Scrollbar`，而全仓库没有任何 `ScrollConfiguration` / `ScrollBehavior` 覆写 ⇒ 中栏 `ListView` 上
两条滑块并存。原生滑块几何来自**已构建内容**的滚动范围（窗口化列表里那是估算值，随补页/淘汰变化）
⇒ 它必然乱跳，且与自绘那条落在同一条 14px 窄带里。

**证据**：

- 截图逐像素：背景 `#030705` = `brandBlack`；x=28..33 那条 6px 整条竖线 `#2B7A4B` = `brandDivider`
  （深色 `dividerColor`）⇒ 中栏右边缘的分隔条 `DraggableDivider`（`main_page.dart`，`width: 6` + `dividerColor`）。
  它左侧 8px 宽、颜色 = `onSurface@0.3` 的圆角短棒正是 Flutter 暗色原生 `Scrollbar` 的空闲态拇指
  （`flutter/lib/src/material/scrollbar.dart` 的 `idleColor`，`_kScrollbarThickness = 8.0` + 2px 边距 ⇒ x∈[18,26]），
  另一条 6px 宽、`onSurfaceVariant@0.4` 的是自绘 `MessageScrollbar` 的拇指（`right: 4, width: 6` ⇒ x∈[18,24]）
  ——两条拇指同处一条窄带、y 不同，就是用户看到的"两条短棒"。
- 组件测试（平台设为 windows）：中栏 `ListView` 的 `Viewport` **有** `Scrollbar` 祖先（旧代码）。

**修复**：

- 中栏列表上显式关掉原生滚动条：
  `ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false))`
  —— 只关滚动条（物理 / 越界指示 / 拖拽设备保留）；不做全局改造，其它面板仍用原生滑块。
- 顺带修掉拖拽两侧不互逆（同一症状的另一半，用户同日要求一并修）：
  `messageScrollbarIndexAt` 作为绘制几何的**严格逆**（旧口径画的分母是 `total - visible`、反解的乘数是
  `total`，差 `total/(total-visible)` 倍）；拖拽期间把几何输入与拇指位置**钉住**（以指针为准、松手再对齐真实下标）。
- 拖到最底下 = `total - 看得见的条数`（与"贴底"同义），中栏据此**直达底部**。

**验证**：

- `test/message_scrollbar_test.dart` 新增 4 条（都在旧代码上红过）：① 中栏列表子树上不许再有原生 `Scrollbar`
  （且列表照样能滚）；② 指针走 100px、拇指必须走 100px —— 旧口径走 **132px**（= 100/75 倍，平台已设 windows、
  镜头为鼠标指针）；③ 反解严格互逆（轨道顶 / 底 / 中间，含 6% 下限与短会话）；④ 反解单调不减。
- 回归：`test/message_list_scroll_test.dart`、`test/message_list_viewport_stable_test.dart`、
  `test/message_window_test.dart` 全绿；`flutter test` 全量 + `flutter analyze lib test` 零告警（见收尾汇报）。
- 断言落点：`lib/README.md` 不变量 19③。

**状态**：已修复（2026-10-03，验证方式见上）。

**遗留（本次不改）**：拖拽落点仍是估算（`下标 × 占位槽高度 88px`），真消息高度与占位槽不同 ⇒ 松手后拇指
会跳到列表的**真实**位置（一次，不是持续抖动）。要做到"拖到哪就精确到哪"得让列表按已知的真实高度反推落点
（密度修正），属于另一处取舍，未在本次范围内。

## #15 集成终端：中文输入的**拼音原文**漏进 shell（+ 同批补上选中 / 复制粘贴）

**现象**（用户 2026-10-03，附截图）：中文输入下模拟终端出 bug。截图里提示符后面是
`E:\programs\Tree\desktop>nninini1hn。hni。hani。h已亻尔晗《尔台和2《尔晗nnin《`
——拼音字母、中文标点（`。` `《`）、选字用的数字与若干已定字**混在一起被当成命令打给了 shell**；
同屏还能看到 IME 候选窗（`3 呢 / 4 拟 / …`），说明输入法本身是工作的。

**取证方式**：截图逐像素看不出字形，改用 **Windows 自带 OCR**（`Windows.Media.Ocr`，PowerShell 5.1 + WinRT，
无第三方依赖）读出上句原文；再按本机 SDK 的引擎版本（`bin/internal/engine.version` = `af7e796e…`）取
**同版本**引擎源码（`shell/platform/windows/text_input_plugin.cc`、`shell/platform/common/text_input_model.h`、
`shell/platform/windows/text_input_manager.cc`）核对机制。

**根因**：前端输入法通道（`lib/ui/services/terminal_ime_input.dart`）为了"不回显"**改写了平台侧模型**——
每次收到值后把 `TextInputModel` 置成"只剩未转发的尾巴 + **把选区强制折到末尾** + 重新标 `composing` 为
`[0, len)`"。而引擎侧的事实是：

- 平台送来的永远是**模型整段文本** + `composingBase/Extent`（`SendStateUpdate(*active_model_)`）；
  **提交那一刻不发状态**，随后的"结束组字"事件（`ComposeEndHook`）发的是"整段文本 + composing 无效"；
- `TextInputModel::AddText`：**选区折叠时是"在光标处追加"，选区非折叠时才"替换选区"**
  （`text_input_model.h` 原文）——IME 提交正是靠"组字区被选中"来完成替换。

于是提交退化成**追加**：残留拼音留在模型里，跟提交结果一起被整段送回来；我们按 `composing` 无效把它当成
已定字**整段转发** ⇒ 截图那一串。同一处还有第二半：模型里已经有交出去的内容时，整段回流会被**重复**转发。

**修复**（断言见 `lib/README.md` 不变量 14）：

- 输入法通道改成两条硬口径：**只补差额**（自己记住"已交给 PTY 的前缀"，只发新定下来的那一截；组字尾巴一个字不发，
  尾巴若被引擎连在结果前一起送回来也剥掉；结果 == 组字时按长度判据不误剥）+ **原样回显**（一个字都不改地
  `setEditingState`，模型与 IME 的认知才一致）。**改写平台侧模型 = 拼音漏进 shell**，这条线不要再碰。
- 顺带把"光标那一格在哪"报给平台（`setEditableSizeAndTransform` + `setMarkedTextRect`）：Windows 的
  `TextInputManager::MoveImeWindow` 就是拿 `caret_rect_` 摆 `ImmSetCandidateWindow` / `ImmSetCompositionWindow`
  的；不报就用**上一个可编辑控件**（被 Ctrl+J 顶掉的 composer）的陈旧矩形 —— 截图里候选窗出现在终端底部、
  而提示符在顶部，正是这个。
- **同批补齐两项缺能力**（用户同一句里一起提的"没法选中文字，没法复制粘贴"，属"没实现"而非 bug）：
  左键拖拽选区（绝对行号锚定，输出/回滚都不丢锚点，resize 清选区）+ 复制（Ctrl+Shift+C / Ctrl+Insert /
  有选区时的 Ctrl+C）+ 粘贴（Ctrl+V / Shift+Insert / 右键菜单，`\n`→`\r`，`?2004` 时包 `ESC[200~…ESC[201~`）。

**验证**：

- `test/terminal_ime_input_test.dart`（15 条，其中"引擎把残留组字 + 结果整段送回来 ⇒ 只发新定字"这条在旧实现上红过：
  旧实现发的是 `['ni你']`，正确是 `['你']`；另有"平台重发整段只补差额""收缩不重发""原样回显"三条防回归）。
- `test/terminal_selection_test.dart`（7 条纯逻辑）+ `test/terminal_panel_test.dart`（新增 9 条；把面板接线临时拆掉后
  其中 6 条红：拖拽选中、两条复制键路、三条粘贴路、单击清选区）。
- 全量 `flutter test` + `flutter analyze lib test` 零告警（见收尾汇报）。

**状态**：已修复（2026-10-03）。

**遗留（如实记录，我无法在本环境肉眼验收）**：候选窗定位这条是**按引擎源码推的**（本机 SDK 不带 C++ 源码，
依据取自已核对版本的 GitHub 源），需要在真机上确认候选窗贴住了终端光标；若仍偏移，下一步是按 `caret_rect_`
的坐标系（`SetCaretPos` 用客户区像素）再校一次缩放。

## #16 Tree 的终端里"新建的 reparse point 跟随不了"⇒ 那里的 `flutter build windows` 必然失败

> **2026-10-03 下半场推翻过一次结论**（保留教训）：先前写成"环境侧、不是代码缺陷、代码改不了"——
> 那只是**一半**。链接确实是"不受信任的装入点"（这一半是 OS 行为，改不了）；另一半**在我们自己的
> 进程上下文**：Tree 那条进程链带着 RedirectionGuard 的 `Enforce`，而它来自**提权的安装器**，
> 完全可以在我们这边修掉。下面是坐实后的机制、修法与验证。

**现象**（用户 2026-10-03）：同一个命令、同一个仓库——
`dart run tool/package_windows.dart --installer --flutter <flutter.bat>`——
**在 Tree 的集成终端里失败**（CMake：`add_subdirectory given source
"flutter/ephemeral/.plugin_symlinks/<插件>/windows" which is not an existing directory`），
**在用户自己开的终端里成功**（55.1s 出 `Tree.exe`，随后 zip 与安装包都出来）。
用户原话：「Tree 的 terminal 和我（用户）直接在本机使用的 terminal 在行为上有分歧」（后来又报「上一轮修复没修好吗」）。

### 真正的机制（2026-10-03 实测坐实）

**① 被拒绝的是"非管理员创建的重定向点"**：Windows 11 的 **RedirectionGuard**
（`PROCESS_MITIGATION_REDIRECTION_TRUST_POLICY`，`winnt.h`）：

| Flags | 含义 |
| --- | --- |
| `0x1`（`EnforceRedirectionTrust`）| **拒绝跟随**文件系统上"非管理员创建的"重定向点（并记录该尝试） |
| `0x2`（`AuditRedirectionTrust`）| 只记录、**仍然允许** |
| `0x0` | 不受影响 |

`flutter pub get` 以**非提权**身份创建的 `windows/flutter/ephemeral/.plugin_symlinks/*` 正是
"非管理员创建的重定向点"——这一半是 OS 行为，谁也改不了（本机实测：我们从零新建的链接一样是"不受信任"）。

**② 拒不拒绝，取决于进程自己的策略，而策略沿调用链传播**。实测矩阵（同一个链接、
`GetProcessMitigationPolicy(过程, 16)` 读数 + 实际跟随）：

| 进程 / 上下文 | 策略 | 跟随 `window_manager` 链接 |
| --- | --- | --- |
| `Tree.exe`（正在跑的那个，13:58:35 起） | **0x1** | — |
| `tree_core.exe`（它的子） | 0x1 | — |
| Tree 终端里的 `cmd` / `pwsh` | 0x1 | **FAIL**（`无法遍历该路径，因为它包含不受信任的装入点`，errno 448 / `ERROR_UNTRUSTED_MOUNT_POINT`） |
| 经 WMI 起的 `powershell`（父 = `WmiPrvSE`） | 0x1 | FAIL ⇒ **不只是直接父子继承，调用者上下文也会传播** |
| `explorer.exe`（4 个实例全测） | **0x0** | — |
| **用户手开的 `cmd`（14:58 那个，父 = explorer）** | **0x0** | **OK**（那次打包成功，55.1s） |
| 任务计划起的 `powershell`（父 = svchost） | **0x0** | OK |
| 经 `explorer.exe <文件>` 起的命令 | **0x0** | OK |

**③ 污染源是安装器**：那个 `Tree.exe` 是 **13:58:35** 启动的（正好在安装收尾之后），它的父进程
（pid 31032）已退出 = **安装器**。安装器是**提权**进程，而 RedirectionGuard 的设计目的正是防
"低权位置 → 高权位置的重定向提权"，所以**提权进程默认带着 Enforce**，并把它传给整棵子树
⇒ Tree 的核心、集成终端、以及用户在终端里跑的构建命令全部被污染。

**④ 这条策略清不掉、也不能给子进程关掉**（都实测过）：

- `SetProcessMitigationPolicy(ProcessRedirectionTrustPolicy, 0)` → **`ERROR_ACCESS_DENIED`(5)**，
  读数纹丝不动（安全缓解是"粘"的）；
- `winnt.h` 里**没有** `PROCESS_CREATION_MITIGATION_POLICY*_REDIRECTION_TRUST_*`
  （连 `POLICY2_*` 那一组都没有这一条）⇒ `PROC_THREAD_ATTRIBUTE_MITIGATION_POLICY` 没有创建期开关；
- 顺带排除（免得再走一遍）：把 `.plugin_symlinks/*` 从链接**换成真实目录副本**也不行——Flutter 工具
  每次 `flutter build windows` 都会调 `createPluginSymlinks`，它的判据是
  `if (link.existsSync()) continue;`，而 Dart 的 `Link.existsSync()` 对**真实目录返回 false**
  ⇒ 它会去 `createSync` 撞 `PathExistsException`（errno 183）**直接崩**（实测过一次，现场已还原）。

⇒ **唯一干净的办法：换一个干净的父亲**——让 explorer 重新把自己拉起来（实测 explorer 派生的一切都是 0x0）。

### 修法（已实现）

- **`windows/runner/main.cpp`**：启动时自检 `GetProcessMitigationPolicy(16)`：
  - `--tree-rt-selfcheck`：**只**打印 `tree-rt-selfcheck: flags=0x… would-relaunch=…` 后退出（不起 Flutter；
    打包自检与回归用例用它）；
  - 带着缓解（`flags != 0`）且不是重启来的 ⇒ `ShellExecuteW(nullptr, L"open", L"explorer.exe", "<自己的 exe 路径>")`
    重新拉起自己并退出（**必须让 explorer 当父亲**：直接 ShellExecute 自己的 exe 仍是本进程创建，缓解照旧继承）；
  - 起不来、或重启后仍带着 ⇒ 往 **stderr** 留一句可读的话（不静默）后**照常启动**（绝不把用户挡在门外）；
  - 这两个标记不会传给 Dart 层。
- **`tool/installer/tree-desktop.iss`**：安装后的"启动 Tree"改经 `explorer.exe`（断掉污染源，配注释说明理由）。
  **必须写全路径 `{win}\explorer.exe`**：第一版写成裸名 `explorer.exe`，`[Run]` 把它当**相对路径**
  （去 `{app}` 下找）⇒ 安装收尾弹「Unable to execute file … CreateProcess failed; code 2（找不到文件）」
  （用户 2026-10-03 真机截图）。改成全路径后用**小安装器**实测过 Inno 语义：安装日志显示解析为
  `C:\Windows\explorer.exe`，`[Run]` 条目执行后目标进程 `RT=0x0000`、父链 `RT=0x0000`、能跟随那些链接 ✓。
  两条顺手记下的经验（免得再踩）：`postinstall` 条目在**静默安装下不执行**（Finished 页不显示）；
  `DefaultDirName={tmp}` 那种"临时安装"的目录在安装结束就被清掉，而 explorer 是**异步**拉起的
  ⇒ 被拉起的脚本会"文件已不在"（真安装用的是 `{app}`，不受影响）。
- **终端侧的可读防呆**（上一轮做的，本轮补全）：命中**两种措辞**时弹一次指引——① 系统措辞
  `不受信任的装入点` / `untrusted mount point` / `无法遍历该路径`；② **CMake 措辞**
  `add_subdirectory given source … which is not an existing directory` **且**同时出现 `.plugin_symlinks`
  （单看是通用措辞，判据是"两半同时命中"）。**上一轮只认了 ①**，而用户实际踩到的正是 ② ⇒
  那次"加了提示"在真实路径上根本没弹出来（本轮补上，用例：`test/terminal_output_notice_test.dart`
  两条 CMake 场景 + `test/terminal_panel_test.dart` 的分帧用例；旧防呆上这些用例全红）。
  指引文案也一并**改正**：从"先去管理员终端 `flutter pub get`"改成"退出 Tree 从开始菜单重开一次
  （新版本启动时会自愈）／先在系统终端里跑这条命令"。

### 验证

- 机制：上表的策略读数 + 跟随测试 + "用户手开 cmd 成功 / Tree 终端失败"的对照；
- 修法依据：经 `explorer.exe` 启动的进程实测 **`RT=0x0` 且跟随 OK**（即使从被污染的上下文发起）；
- 代码：`test/redirection_guard_test.dart`（**门控**：非 Windows 或没有构建好的 `Tree.exe` 时跳过）
  钉住自检契约。**先红证据**：旧 exe（13:57 那版）不认 `--tree-rt-selfcheck`，什么都不打印并去起界面；
  新 exe 打印状态行且带上缓解时 `would-relaunch=1`。

### 状态

**已修复**（2026-10-03：runner 自愈 + 安装器改走 shell）。

**生产路径旁的证据**（用户 2026-10-03 装完新包后）：正在跑的
`D:\app\Tree Desktop\Tree.exe` 是 `RT=0x0000`、父进程 = `explorer`（15:55:58 启动），
它的 `tree_core.exe` 也是 `0x0000` —— 也就是**新装的这条链是干净的**，终端里那些构建命令不会再被拦。
（安装器自己那次"启动 Tree"因为上面的裸名 bug 报了错、没拉起来；用户是从开始菜单起的 —— 结论不受影响。）

### 遗留（如实记录）

- **已经在跑的那个 Tree 实例**仍带着缓解（它是从提权的安装器继承的）。重装/升级后由新安装器经 shell
  启动即干净；手动办法是**退出 Tree，再从开始菜单启动**（explorer 派生 ⇒ 0x0）。
- 若 shell 那条链本身也不干净（例如整个会话由提权进程派生），自愈重启也救不了；那时 runner 会在 stderr
  留痕，终端侧给指引——这条链路在用户态修不掉（策略既清不掉、也没有创建期开关）。
- **教训（保留）**：先前用"不继承上下文的 WMI 进程也失败"来说明"与继承无关"——今天实测 WMI 起的进程
  **`RT=0x1`**（调用者上下文会传播），那个对照实验选错了对象，结论因此偏了半边。

### 前端全量测试里的一条并发偶发：`file_tree_viewer_sync_test`「重命名」

**现象**：`flutter test`（整仓、并发跑）时 `test/file_tree_viewer_sync_test.dart` 的
「打开文件后在树里**重命名**它：窗格路径跟着改并按新路径重拉」会**偶发**红；
**单跑该文件 8/8 全绿**。2026-10-03 一天内出现三次（每次都在全量、且每次都是同一条）。

**危害**：它会把"真的失败"淹没掉——今天已两次需要人工判断"这条红是不是它"。

**待办**：收敛成确定性用例（方向：给这条用例独占临时工作空间 / 等待稳定后再断言 /
把"按新路径重拉"的等待从轮询改成显式同步点）。修之前，全量出现这条红时**先单跑确认**。

## （历史）当时的证据与排除项

- 现场取证：`Test-Path <链接>\windows` = `False`、`cmd dir` = File Not Found；现场自造
  `mklink /J`、`mklink /D`（C:→C:、E:→E:）创建"成功"但同样跟随不了；系统预置链接
  （`C:\Documents and Settings` → `C:\Users` 等）正常；`.NET` 抛的原文是
  「无法遍历该路径，因为它包含不受信任的装入点」。
- 排除项（仍然有效，别再重复排查）：不是链接数据坏了（`fsutil reparsepoint query` 与能用的系统链接同构）；
  工作区路径上没有 junction；C:/E: 都是 `DriveType=3` 的本地 NTFS；`fltmc`/`fsutil fsinfo` 的
  Access denied 只是没提权（当初误读为"被虚拟化"，已在文档更正）；**不是**仓库代码设了缓解
  （PTY 的 `CreateProcess` 属性表里只有 `PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE`）；
  **没有**针对 `Tree.exe` 的 IFEO / AppCompat / Exploit Guard 注册表项，`runner.exe.manifest`
  里也没有缓解声明（⇒ 不是"按映像"，是继承来的）。


## #17 SSH 的远端命令环境 ≠ 用户 ssh 登录环境（agent 看不到 nvcc 这类工具）

**现象**（用户 2026-10-03）：「我发现 SSH 下也有类似情况（上次我有 nvcc，另一个 agent 没有）」。

**根因**：工具命令走 SSH 的 **exec 通道**（`DartSshTransport.run` → `client.runWithResult(cmd)`），
按 sshd 的语义那是**非交互、非登录** shell（`$SHELL -c '<cmd>'`）——`/etc/profile`、`~/.profile` 里
"登录时才加载"的 PATH（CUDA / conda / 自建工具链）全都不在 ⇒ agent 看不到用户 ssh 进来时明明有的
`nvcc`。而**交互终端**（Ctrl+J 的远端分支）走 `shell(pty:)`，本来就是**登录 shell**，所以那边看起来是对的
——"同一个远端，两条路两个环境"，这正是用户觉得"行为有分歧"的地方。

**修复**（断言见 `packages/tree_local_exec/README.md` 不变量 15）：远端命令**默认套一层登录外壳**
`bash -lc '<cmd>'`；`bash` 不在退 `sh -lc`；都探测失败就**原样发**（与旧行为完全一致）并留日志；
**一次连接只探测一次**并缓存；模板可用 agent yaml 的 `ssh.login_shell` 替换（必须带 `{cmd}` 占位）或写空串**关掉**，
非法模板只跳过那一档；命令一律 **POSIX 单引号转义**。配套把 `resolveRemoteRoot` 改成**带标记**
（`printf __TREE_HOME__%s "$HOME"`）取远端 HOME——登录外壳会读 profile，欢迎语不再污染解析。

**验证**：`test/ssh_login_shell_test.dart`（9 条：单引号穿壳 / 模板渲染与非法模板跳过 /
`bash → sh → 原样发` 的回退 / 空串关掉 / 结论缓存 / reset）；`test/ssh_workspace_io_test.dart` 的
`resolveRemoteRoot` 组（含新命令形状）；`tree_local_exec` 全量通过；`tree_core` 1005 条通过。

**遗留**：**真机 sshd 未验证**（本机没有可连的远端，与 #12 同一限制）：`bash` / `sh` 探测与登录外壳
在真实远端上的表现需要一次真机确认（门控用例 `TREE_SSH_TEST_*` 目前只覆盖 SFTP + exec，**没有**覆盖
这条包装）；profile 若往 stdout 打欢迎语，那些字会混进命令输出（真嫌吵就 `ssh.login_shell: ''` 关掉）。

## #18 Tree 的终端/工具继承 core 的环境，与"用户自己的终端"不同口径

**现象**（用户 2026-10-03，与 #16 同一句话引出来的另一半）：同一条命令在 Tree 的终端与用户自己的终端里
行为不同。实测两份具体差异：agent 的 shell **多了**
`C:\Program Files\WindowsApps\Microsoft.PowerShell_7.6.6.0_x64__8wekyb3d8bbwe`（连带把 shell 选成了
**MSIX 打包版 pwsh**），**少了** `C:\Program Files\GitHub CLI\`（于是 agent 里 `gh` 不见了）。

**根因**：core 进程"被谁拉起来就继承谁的环境"，而本地 exec / 本地 PTY / 后台 hook 脚本全都继承 core 的那一份；
用户自己的终端拿的是**登录时的环境**（机器级 + 用户级注册表按 Windows 的规则合成）。

**修复**（断言见 `packages/tree_local_exec/README.md` 不变量 14）：按登录口径重建环境
（`HKLM\…\Session Manager\Environment` + `HKCU\Environment`；`Path` = 机器级 + `;` + 用户级；
同名用户级覆盖机器级；`REG_EXPAND_SZ` 按合成后的表展开，查找表带上继承值；**注册表里没有的继承变量原样保留**；
任何一步失败**整体退回继承**并留痕），接线四处：本地 `exec`、`git`、本地 PTY、后台 hook 脚本。

**验证**：真注册表实跑对比（重建后那条 WindowsApps 消失、`GitHub CLI` 回来、无残留未展开的 `%` 段）
+ 13 条纯函数用例；`tree_core` 1005 条 / `tree_local_exec` 全量通过。

**遗留**：本条只覆盖"环境变量"这一半；**reparse point 那条**（#16）是操作系统的安全缓解，
环境重建管不了（实测换 5.1、换 cmd、换不继承任何上下文的 WMI 进程都一样跟随不了）。
另外 MCP 服务与插件宿主仍继承 core 的环境——它们是"工具进程"不是"用户的终端"，本次没动
（避免顺手改坏既有配置），若也要对齐，按同一处 builder 接上即可。



## #19 中栏：右侧拇指不上滑跟手 / 拖到中段落点很怪且那一段不渲染 / 松手拇指"回落"

**现象**（用户 2026-10-03，push 新 Tree 之后）：① 页面上滚，右侧拇指不动；② 可以拖动拇指上滑，但很怪，
且有些部分不渲染；③ 拖动松手后拇指回落到底部或顶部，中间页面却不跟着回落。

**根因（三条同源，已用探针实测坐实，脚本在 `.self/probe/`）**：

1. **窗口区间只在"父组件重建"时才上报**。`_MessageListViewState` 只在 `build` 里注册一次帧后回调
   （`_flushWindow`），而**滚动不重建父组件**（`ListView` 的懒构建只重建子项）⇒ 滚动期间**一次都不上报**：

   ```
   P2 阅读模式下滚到中段 pixels=219512 reports=[[2496,4999],[2496,2508]]   ← 只有重建那一下补了一次
   P2 滚轮/拖拽 120px：pixels 219512 → 219632，reports=[]                    ← 滚动期间零上报
   ```

   拇指的几何输入就是这个上报值 ⇒ 症状①（不动）与症状③（松手交回"旧坐标"⇒ 弹回旧位置，而内容其实已经动了）。
   附带缺陷：`_builtFirst/_builtLast` 只在 `build` 里重置，两次重建之间是**并集**（上例报了 [2496,4999]，
   真值 [2496,2508]）⇒ 面板会去补一片根本不在视口附近的段。
2. **落点是"下标 × 占位槽高度(88)"**，而已加载消息的真实高度各不相同（实测 user 单行 ≈ 68px、长回答几百 px），
   从 0 开始算误差会一路累积 ⇒ 拖到哪都不太准；且拖拽期间同样不上报（同根因 1）⇒ 拖过去的那一段
   **永远停在占位槽**（"有些部分未渲染"）。
3. **缺口横跨视口时不做高度补偿**：补页把占位槽换成真消息会改变高度；面板只在"整页都在视口上方"时
   `padAboveStamp++`，而视口本身就在缺口里是常态 ⇒ 视口上方长高把用户正在读的一段整体推下去。

**探针给出的关键事实**（`sliver_seek_probe_test.dart`）：`jumpTo` 的像素落点由我们算的值直接决定
（sliver 不校正），但 `maxScrollExtent` 是估算值（实测同一次会话内 437424 / 439424 / 435424 来回变）；
占位区里 `pixels / 88` **就是**全局下标（实测 2495.8 vs 上报的 first=2496）。

**修复**（断言见 [lib/README.md](../lib/README.md) 不变量 19②③）：

- **窗口坐标变成一等公民**（`MessageWindowCoordinate`）：每帧刷新，由**滚动通知**与 itemBuilder 两侧驱动；
  权威区间取自渲染树里 SliverList **这一趟真的布局过**的子项（`childScrollOffset != null`——被
  `AutomaticKeepAlive` 留在树里的屏外子项不算，itemBuilder 收集的区间只作兜底）。
- **拇指直接监听坐标**（`ValueListenableBuilder`）：滚动只重绘拇指、不重建列表（丝滑）。
- **落点按坐标算**（`pixelOffsetForIndex`：以视口第一条为锚点、占位区 88px/条）+ 松手/点击后
  **反馈校正 ≤3 次**（`MessageSeekCorrection`：两点割线反推真实步长；用户一动就放弃）。
- **缺口在视口顶切开**（`splitGapAtViewportTop`）：先补"视口及以下"（不改变视口上方高度），
  再补"整段在视口上方"那份（走既有高度补偿）。
- **补页 + 淘汰同一时刻只跑一趟**（反复触发只覆盖"最新坐标"，一趟内请求串行；视口附近已加载好时
  第一道 `gapsFor` 就是空 ⇒ 滚动零网络、零 `setState`）；淘汰口径 400 → **200**（"仅缓存坐标附近"）。
- 顺带：`_itemKeys` 超过 2000 条时按"还在槽位表里"清一次（长会话里它只增不减）。

**验证**：`test/message_window_coordinate_test.dart`（14 条纯函数：坐标 / 落点 / 校正 / 切分）、
`test/message_list_scroll_test.dart` 新增 3 条（**在旧代码上全部红过**：滚动不上报、松手不回跳、点哪到哪）、
`test/message_scrollbar_test.dart` 跟着改成"坐标输入"。

**状态**：已修复（2026-10-03）。

**遗留（如实记录）**：① 补页把**视口内**的占位槽换成真消息时，那一段自身的高度会变（视口顶锚得住，
顶以下的内容仍会往下让一点）——占位高度本来就不是真高度，这一条改不掉，要彻底解决得给占位槽
一个"按已见消息平均高度"的估计值（未做，属于另一处取舍）；② 面板的补页流程没有端到端用例
（需要假核心 HTTP），本次只验证到"坐标上报 / 切分逻辑 / 列表侧补偿"三层，真机核对清单见
`docs/development.md` 的手工核对项。

## #20 终端：拼音原文又漏进 shell（我们自己的 `setEditingState` 回推打掉了引擎的组字态）

**现象**（用户 2026-10-03：「模拟终端又出问题」，与 #15 同一症状）。截图（`.input/20261003/`）用
Windows 自带 OCR（`Windows.Media.Ocr`，无第三方依赖）读出：

```
E:\programs\Tree\desktop>nninininfizZfit09i。hani。ha。hni。hinil
3 呢  4 拟  5 倪  6 妮  7 泥  8 腻  9 谫
```

= 拼音原文进了 shell，且**没有换行**（正说明它不是"回车执行的命令"，而是被当成**定字**发出去的文本）。

**先排除"旧构建"**：`D:\app\Tree Desktop\Tree.exe` 是 10-02 的，但 Flutter Windows 的 Dart 代码在
`data/app.so` —— 它是 **10-03 13:57** 的，晚于 #15 的修复提交（13:12）⇒ 跑的就是含修复的构建，
**这是真回归**。

**根因（同版本引擎源码坐实）**：引擎版本 `af7e796e…`（`bin/internal/engine.version`），取同版本源码
（`engine/src/flutter/shell/platform/{common/text_input_model.{h,cc}, windows/text_input_plugin.cc}`，
落地在 `.self/probe/engine/`）：

```cc
// text_input_plugin.cc（kSetEditingStateMethod 分支）
active_model_->SetText(text->value.GetString());   // ← 只传 text，其余走默认参数
...
active_model_->SetComposingRange(TextRange(composing_base, composing_extent), cursor_offset);

// text_input_model.h
bool SetText(const std::string& text,
             const TextRange& selection = TextRange(0),
             const TextRange& composing_range = TextRange(0));   // ← 默认：折叠在 0
// text_input_model.cc
bool TextInputModel::SetText(...) {
  ...
  composing_range_ = composing_range;
  composing_ = !composing_range.collapsed();     // ← 折叠 ⇒ composing_ = false
}
bool TextInputModel::SetComposingRange(const TextRange& range, size_t cursor_offset) {
  if (!composing_) return false;                 // ← 组字态已没，救不回来
  ...
}
void TextInputModel::AddText(const std::u16string& text) {
  DeleteSelected();
  if (composing_) { text_.erase(composing_range_.start(), composing_range_.length()); ... }
  text_.insert(...);                             // ← composing_ 为假 = **追加**
}
```

#15 的修复把输入法通道改成了"**原样回显**"（每次 `updateEditingValue` 都 `setEditingState(value)`）。
而 `setEditingState` 走的是上面那条**默认参数**路径 ⇒ 每一次状态回流都把引擎的 `composing_` 打成 `false`，
随后的 `SetComposingRange` 因 `!composing_` 直接返回 false ⇒ **组字态被抹掉**。于是 IME 下一轮的
`AddText`/`UpdateComposingText` 从"替换组字区"**退化成"追加"**：拼音不断堆在模型里、每一轮"."又把"。"追加进去；
我们的"只补差额"（`_forwarded`）把多出来的部分当**新定字**转发给 PTY ⇒ 截图那一串（连 `ComposeCommitHook`
里的 `CommitComposing()` 也因组字区已被重置为折叠而成了 no-op）。

**修复**：输入法通道**绝不回推**（唯一一次是 `attach()` 时发一次空状态把模型清干净）；
"只补差额"与"残留组字前缀剥除"保留。断言见 [lib/README.md](../lib/README.md) 不变量 14。

**验证**：`test/terminal_ime_input_test.dart` 新增「组字期间**不许**回推 `setEditingState`」
（用 mock platform messenger 数 `TextInput.setEditingState` 的出现次数；**旧代码上必红**：Expected 0 / Actual 1）
与「attach 只发一次"清空"」；原有 15 条时序用例继续绿。

**状态**：已修复（2026-10-03）。

**遗留（如实记录）**：这条的最终确认要真机跑一次中文输入（本地无自动化手段驱动真 IME）：
在终端里打拼音 → 选字 → 按回车，shell 里应只出现选中的字。若仍有残留，下一步是在 `updateEditingValue`
里加一条**可开关的诊断流水**（记录 text/composing/forwarded/preedit），拿真机序列再定位。

## #21 终端：清屏键无效（只把 `Ctrl+L` 发给 shell，而 cmd 没有这个绑定）

**现象**（用户 2026-10-03：「清屏键无效」，与 #20 同一条消息里报的）。

**根因**：工具条那颗「清屏（Ctrl+L）」只做 `_sendInput(<int>[0x0c])`——把 `Ctrl+L` 送给 shell 就完事了。
但那是"交给 shell 办"的路子，而 **shell 未必有这个绑定**：本机默认 shell 是 `cmd.exe`
（#15/#16 的截图里提示符就是 `E:\programs\Tree\desktop>`），cmd 没有 Ctrl+L ⇒ 按下去什么都不发生。
（顺带：终端自己的 `VtScreen` 完全有能力清屏——`ED2`/`ED3` 都实现了，回滚历史上限 2000 行。）

**修复**：`_clearScreen()` = **本地立刻清**（往 `VtScreen` 喂标准序列 `ESC[2J` + `ESC[3J` + `ESC[H`：
清屏 + 清历史 + 游标归位，并复位回滚视图与选区）**＋ 仍然把 `0x0c` 送给 shell**
（bash / PSReadLine 会自己重画提示符，两者叠加不冲突）。工具条按钮与 `Ctrl+L` 走同一条路。
断言见 [lib/README.md](../lib/README.md) 不变量 14。

**验证**：`test/terminal_panel_test.dart` 新增 2 条（按钮 / Ctrl+L 各一条：屏上不许再有非空白字符、
`historyLength == 0`、且 `0x0c` 确实发出去了）——把 `_clearScreen` 临时退回"只发 0x0c"时**两条都红**
（Expected false / Actual true）。

**状态**：已修复（2026-10-03）。

**遗留**：cmd 这类"自己不重画提示符"的 shell 上，清屏后提示符要等下一次输出才回来（本地清屏是确定的，
提示符是否立刻回来取决于 shell 自己）——如实记录，不做"替 shell 补画提示符"这种越界的事。

## #22 SSH 下 `terminal hook=true` 把**远端路径当本机路径用**（现场报 `No such file`）

**现象**（SSH 端 agent 2026-10-04 现场）：「`hook=true` 那条路看不到我远端工作空间的文件——对确实存在的
脚本报 `No such file`，**不可用于监视远端训练**；只有『同步命令 + 小 `timeout_seconds`』能用。」

**根因**：后台任务的启动实现（`TerminalHooks.start`）**只知道本机**：`io.resolve('.output/hook_x.log')` 在
SSH 下返回的是**远端绝对路径**（`/home/u/proj/.output/…`），而它拿这个路径去 `dart:io` 的
`File(...).parent.create()` / `File(scriptPath).writeAsString()`（写到了**本机**盘符根下），再把同一个远端
路径当 `Process.start(workingDirectory:)` 的工作目录起**本机**进程 ⇒ 目录不存在，直接 `No such file`。
即便侥幸建出来，跑的也是本机进程，不是远端那条命令。同一条缺陷还波及 `adoptRemote` / `adoptDetached`
（SSH 软超时 / 失联转后台）：它们的日志写入与 `renderStatus` 的尾部读取也都走 `dart:io`，远端日志读不到。

**证据**：`packages/tree_core/lib/src/tool/terminal_hooks.dart` 的 `start`（旧实现用 `File` + `Process.start`）；
`packages/tree_local_exec/lib/src/ssh_workspace_io.dart` 的 `resolve`（POSIX 拼接、返回远端绝对路径）；
`WorkspaceIO` / `SshTransport` 当时都**没有**"起了不等"的原语。

**修复**（2026-10-04）：
- `tree_local_exec` 新增并列原语 `BackgroundExecHost`（`background_exec.dart`）：本机 = 脚本 + 重定向直写日志；
  远端 = `nohup` 起在远端 + 日志落**远端工作空间** + 退出码写**哨兵文件**（本机 3s 轮询，含 `GONE` 可辨退出码）；
- `TerminalHooks` 退化为"纯台账"（执行/日志全走 io），并新增**落盘台账**（`<数据根>/hooks`）+ 重启**接续**
  （启动即探哨兵，已结束就**投递回原会话**，未结束就重挂轮询；agent/会话不存在如实记日志）；
- 后台 hook 登记进运行中工具表（`watchdog:false` / `crossCall:true`）：右栏「正在执行的 tool」**看得见、用户关得掉**；
- 顺带修好 `adoptRemote` / `adoptDetached` 的同源日志缺陷。

**验证**：`packages/tree_local_exec/test/background_exec_test.dart`（本机真起真杀；远端用假 transport 钉命令形状、
哨兵轮询、`GONE`、`attachBackground` 不重跑、`cancel` 如实）、
`packages/tree_core/test/terminal_hooks_ssh_test.dart`（唤醒 / 面板关闭路由 / 接续投递回原会话 / 工作空间不可用如实上报）、
`hook_ledger_test.dart`（原子写与损坏容错）；既有 4 个本机 hook 测试全绿（零回归）。

**状态**：已修复（2026-10-04）。

**遗留（如实）**：**真 SSH 链路未端到端验证**——本机没有可连的 sshd，只保证命令形状、协议与恢复逻辑在
假 transport 下正确；`nohup` / `tail` / `kill` 在真实远端主机上的行为需在真机上复核。另外远端 `cancel`
是**尽力而为**（`kill -TERM` 进程组 + 单进程；拿不到 pid 时如实返回 false），且远端 pid 可能被复用 ⇒
`GONE` 判定以**哨兵文件**为主判据。

**真机复核（2026-10-04 补充）**：已在真机 `open@192.168.0.208:/mnt/space`（`hostname=open`、UTC、
`setsid` 存在）上端到端复核：命令确实在**远端**执行、日志落在远端工作空间、退出码与产物正确 ⇒ 上一条
"未端到端验证"的遗留**已消除**；复核同时发现 #23（远端 `hook=true` 不立即返回）。

## #23 SSH 下 `terminal hook=true` **不立即返回**（阻塞到命令结束，hook 退化成同步调用）

**现象**（2026-10-04 真机）：`hook=true` 起的远端命令**确实在远端跑**（#22 已修），但**工具不立即返回**——
`startBackground` 阻塞的时长 ≈ 命令时长：实测 `sleep 25` 阻塞 **25.09s**，返回时日志早已写满、产物也已生成。

**根因**：远端命令形状 `mkdir -p … && cd <root> && { nohup sh -c '…' > <日志> 2>&1 < /dev/null ; } & echo $!`——
`&` 挂在**组**上，但组内的 `nohup` 仍以前台跑完，承载组的子壳要等它结束才退出；而该子壳仍握着
**SSH 通道的 stdout/stderr** ⇒ 通道直到命令结束才 EOF ⇒ `SshTransport.run` 直到命令结束才返回。
（原注释里"三路重定向 ⇒ 通道立刻收工"的推断不成立：重定向加在**内层命令**上，没加在**承载它的子壳**上。）

**证据**（ssh CLI，`sleep 6`，基线 `true` = 262ms）：当前形状 **6283ms**；`nohup … & echo $!` 6270ms；
`setsid nohup … & echo $!` 6277ms；`( setsid sh -c '…' >L 2>&1 </dev/null & ) ; echo $!` 606ms（`$!` 落空）；
**`( setsid nohup sh -c '…' >L 2>&1 </dev/null & echo $! )` 266ms ✅**。
生产代码路径（`SshWorkspaceIO.startBackground`）修复前 `sleep 25` → `RETURN_MS=25090`；修复后 → **76ms / 74ms**。

**修复**（2026-10-04）：命令形状改为
`mkdir -p … && cd <root> && ( setsid nohup sh -c '<cmd> ; printf %s $? > <哨兵>' > <日志> 2>&1 < /dev/null & echo $! )`
——后台化与 `echo $!` 都放进**子壳**：子壳立刻退出 ⇒ 通道立刻 EOF ⇒ `run` 立刻返回，pid 仍回到 stdout；
`setsid` 让命令自成**进程组**（pgid == pid），`cancel` 的 `kill -TERM -<pid>` 才落在正确进程组。

**验证**：`packages/tree_local_exec/test/background_exec_test.dart` 钉新形状（并断言**不含**旧形状）；
`ssh_integration_test.dart` 新增门控真机用例「`startBackground` 立即返回」：命令跑 8s 而返回 < 4s、
返回时命令仍在跑、随后拿得到退出码与产物（真机 `/mnt/space` 通过）。

**状态**：已修复（2026-10-04）。

**遗留（如实）**：命令依赖 **`setsid`**（util-linux / busybox 一般都有，纯 POSIX 远端未必）——缺失时该远端
起不了后台命令；暂**不做**静默降级（宁可显式失败），确有需要再加"无 `setsid` 回退"。只在本例真机
（Debian 系）核过 `setsid` 存在，未在所有目标远端逐一核。

## #24 `readFile().text` 吃掉文件**结尾换行**（`write → read` 不保真）

**现象**：门控真机用例 `真 SSH：连接 + SFTP 读写改 + exec + 清理` **一直失败**：写入 `'hello\n世界\n'` 后读回
`text == 'hello\n世界'`——**结尾换行丢了**（`totalLines` 仍是 2，从返回值上看不出异常）。因为该用例门控
（无 sshd 就跳过），这条失败此前从未在本地/CI 暴露。

**根因**：`readFile` 用 `const LineSplitter().convert(text)` 再 `join('\n')` 拼回 `text`。`LineSplitter` 把结尾
换行当**行终止符**吃掉（`'a\nb\n'` ⇒ `['a','b']`），`join('\n')` 就少一个换行。本机
（`local_workspace_io.dart`）与远端（`ssh_workspace_io.dart`）**各写了一遍**，同样的丢失。

**修复**（2026-10-04，用户裁定"改代码保真"）：取行逻辑收成**共用一处** `sliceFileLines`
（`packages/tree_local_exec/lib/src/workspace_io.dart`）：选区覆盖**末行**且原文以换行结尾 ⇒ 补回结尾换行；
只取中段 ⇒ 不补。本机与远端都改调它（防两端漂移）。

**影响面核对**：`text` 的消费方要么是显示（`read` 工具 / 提示词 / spec 预览），要么本来就防御了缺换行
（`message_dispatcher._appendActivity` 有 `if (!existing.endsWith('\n'))`）；**文件面板 / 编辑器**走**原始字节**
（`FileService._contentJson` / `writeContent`），不受影响；既有单测写的内容本来就没有结尾换行，全部仍绿。

**验证**：`local_workspace_io_test` / `ssh_workspace_io_test` 新增「结尾换行保真」组（`'a\nb\n'` 原样读回 /
只取中段不凭空补）；门控真机用例转绿。

**状态**：已修复（2026-10-04）。**遗留**：无。

---

## #25 后台 hook（`terminal hook=true`）从不进「正在执行的 tool」（右栏看不到、关不掉）

**现象**（2026-10-04，用户报）：`hook=true` 起的后台任务在跑时，右栏「正在执行的 tool」页**看不到这一行**，
因此**无法中止**。对照说明"只是没登记，不是 hook 坏了"：完成提示照常注入会话、
`terminal hook_action=status/cancel` 照常可用。

**证据**（本机实测，两次独立读数）：起 `Start-Sleep -Seconds 180`（`hook=true`，
task_id=`hook_1791118115256_18`）后，20:48:44 与 20:49:53 两次 `tool_runs action=list` **都只有
`tool_runs` 自己那一条**——hook 不在表里。⇒ 不止前端看不到，**agent 侧也看不到**，根因在核心。

**根因**（`packages/tree_core/lib/src/tool/workspace_tool_runner.dart` 构造函数）：

```dart
WorkspaceToolRunner({ ... ToolRunRegistry? toolRuns, ... })
    : toolRuns = toolRuns ?? ToolRunRegistry.instance {   // 字段本身初始化正确
  hooks = TerminalHooks(toolRuns: toolRuns, ...);          // ← 裸写的 `toolRuns` 是**形参**
```

Dart 作用域里，构造体内的裸 `toolRuns` 解析到**同名构造形参**（不是刚初始化过的字段 `this.toolRuns`）。
生产调用方 `packages/tree_core_cli/bin/tree_core.dart` 的 `WorkspaceToolRunner(...)` **不传** `toolRuns:`
⇒ 形参恒 null ⇒ `TerminalHooks.toolRuns == null` ⇒ `_register` 里 `if (registry != null)` 不成立
⇒ **hook 从不登记**（`task.run` 恒 null）。一行接线取错名字，整条"可见可关"链路空转。

**修复**（2026-10-04）：`toolRuns: this.toolRuns`（并加注释说明为什么必须显式写 `this.`）。
注意 `tree_core_cli` 不传 `toolRuns:` 是**对的**（生产就该用进程级唯一那份），错的只是搬运时取错了标识符。

**为什么既有测试没兜住**：所有 hook 用例都是 `TerminalHooks(toolRuns: registry)` **直接**构造管理器
（如 `terminal_hooks_ssh_test.dart`），绕过了 `WorkspaceToolRunner` 这条**生产接线**——它们钉住了
"登记表能给 hook 用"，没钉住"生产把表交给了 hook"。

**验证**：新增 `packages/tree_core/test/terminal_hook_registration_test.dart`——**刻意不传** `toolRuns:`
（走生产接线），断言 `hooks.toolRuns` 与 `runner.toolRuns` 是**同一份**、`hook=true` 的后台任务确实登记
（`watchdog:false` + `crossCall:true`、永不进 `stuck_tools`）、`ToolRunRegistry.close` **真终止**本机进程树。
**修复前该用例两条全红**（`hooks.toolRuns == null`、起 hook 后登记表为空），修复后全绿；
`cd packages/tree_core && dart test` 全量绿 + `dart analyze` 零告警。

**影响面**：所有 `terminal hook=true`（本机与 SSH），以及执行站 `terminal.exec` 的后台任务
（用的正是**同一份** hooks：`tree_core.dart` 的 `stationHooks: tools.hooks`）。
**未受影响**：普通工具调用（`_execute` 用字段登记，所以 `tool_runs` 看得见自己）、
hook 的完成唤醒（走 `onFinished`，不经登记表）。

**状态**：已修复（2026-10-04）。**遗留**：UI 端到端要**重建核心 + 重启应用**后由用户复核
（源码级修复 + 单测已过；我未在真实 UI 上亲眼验证）。

---

## #26 `ask_user_question` 被其它消息打断（含 terminal hook 完成提示）

**现象**（2026-10-04，用户报）：模型问一道题、用户还在看题卡时，任何"有人说话"都会把这张卡**取消**——
用户再点作答也没用，那一轮提问等于白问。触发者是**任何**插入消息：用户又发的一条、
`terminal hook` 后台任务的完成提示、团队成员/临时员工的投递。

**断言原文**（用户 2026-10-04）：「任何工具调用执行期间不被插话打断，插入消息（包括
terminal/subagent hook 完成消息）在工具调用期间必须排队等待」。

**根因**（两条，都在"取消信号"这一个量上）：

1. `_interruptForNewMessage` 顺带 `questions.cancelForSession(agentId, sessionId)`
   （`packages/tree_core/lib/src/agent/conversation_service.dart`）——插话直接作废在途提问。
2. broker 的取消轮询拿到的是**软**信号：`AskQuestionRequest.isCancelled` 一路来自
   `engine.run(isCancelled: () => token.cancelled)`，而插话也置 `token.cancelled`
   ⇒ 插话后 `pollInterval`（500ms）内提问就被取消（`question_broker.dart` 的 `flight.poll`）。

即：**"这一轮该收敛"与"正在跑的工具立刻收尾"被当成了同一件事**。前者插话就该生效（流式立刻停、
工具之间收敛），后者只该由人按的 `stop`（或删除 agent / 关服）触发。

**修复**（2026-10-04）：取消信号拆成两条。

- `_RunToken` 新增 `hardCancelled`：`cancelled`/`interrupted` 是**软**收敛（插话与 `stop` 都置），
  `hardCancelled` 是**硬**取消（只有 `cancelAgent` = `stop` / 删除 agent / 关服置）。
- `AgentRunContext.isHardCancelled` 把硬谓词带进引擎 → `LlmTurnSession.run(isHardCancelled:)`
  → **只有工具执行体**看到它（`ToolRunner.run` 与 `AskQuestionRequest.isCancelled`）；
  流式与工具之间的收敛检查仍用软谓词（插话语义不变）。
- 删掉插话路径里的 `questions.cancelForSession(...)`，并删掉 broker 的 `cancelForSession`
  （只给插话用过，留着迟早再被接回去）。
- **代价如实记录**：待答问题期间插进来的消息**排队等到那道题被作答或显式取消**——
  题卡一直可答，「取消提问」与 `stop` 都是显式出口；这正是"工具执行期间不被打断"的另一面。

**验证**：`packages/tree_core/test/llm_question_test.dart` 新增「插话 / hook 完成提示落在提问期间：
提问不被掐掉，插入消息排队等作答」（**修复前红**：断言 `isPending` 时提问已被取消）——
它同时钉住：提问仍在待答、`interruptedRunCount` 已记下插话、插入的两条**没有**开出新的 LLM 跳、
作答后工具结果照常回灌、排队那轮才起跑。配套 `test('stop：在途提问被取消…')` 仍绿
（`stop` 走硬取消 + `cancelForAgent`，立刻收尾）。`cd packages/tree_core && dart test` 全绿、
`dart analyze` 零告警。

**状态**：已修复（2026-10-04；取消信号拆成软/硬两条）。**遗留**：无。

---

## #27 `llm.call` 的 `response_format=json_object` 让"复用对话前缀"的调用零缓存命中

**现象**（2026-10-04，用户提出"怀疑 `llm.call` 这类请求即使复用原消息仍零上下文缓存"）：
压缩插件的总结调用每次都把 `request.messages[:cut]` 逐字复用、`request.tools` 原样透传，
但它在 `usage.jsonl` 里几乎从不命中前缀缓存。本机账本：`turn` 2406 次加权命中 **98.51%**，
`llm.call` 5 次加权命中 **21.21%**；同一会话对照 99.13% vs 2.64%；现场一刻：
21:00:38 `turn` 162094/161408（99.6%）→ 21:05:24 压缩 `llm.call` 151722/**0**。

**根因**（真机实测；**不是**"json 不能带 tool"）：`response_format={"type":"json_object"}`
会让**端点改写提示词**。两端点（`api.deepseek.com`、`token.ai-galaxy.com/v1`）结果一致：

| 实验 | 观测 |
| --- | --- |
| 同一 messages：plain **63** → `+tools` **333** → `+tools+json` **355** → `+json` **85** | 工具定义 **+270** token 两种模式下都在（**没有被丢弃**，故"json 丢 tools"不成立）；json 模式自身恒定 **+22** token |
| 492 token 前缀：plain(0) → plain 重发 **384/256** → 同 messages `+json`(514) **0** → json 重发 **512/380** → plain 再发 **384/256** | 控制臂命中；**只加 `json_object` 就归零**（⇒ 那 +22 token 落在 messages 区域之前/其中，不是追加在末尾）；json 请求有自己的缓存谱系；plain 谱系不受伤 |
| 对照：改 `max_tokens`(8/16)、显式 `response_format={"type":"text"}` | 都仍命中 ⇒ **参数不进缓存键**，唯一变量是 `json_object` |
| 174/196 token 前缀连发 3 次（间隔 6s） | 全 0 ⇒ 该尺寸端点根本不建缓存（**所以"每次 <200 token"的预算内测不出这个问题**） |

官方口径（api-docs.deepseek.com/guides/kv_cache）：命中要求**完整匹配一个已持久化的缓存前缀
单元**、**从第 0 token 起**全匹配、以 64 token 为单位、构建需数秒、best-effort。
唯一一次 llm.call 满命中（10/03 18:21:58，360192/360269）与机制一致——那是**json 谱系内部**的命中。

**为什么既有用例没兜住**：llm.call 相关用例都在断言"参数透传 / payload 形状"，没有一条在
**真端点**上看"引用同一前缀的两条请求命中率"——缓存是端点侧行为，假传输测不出来。

**修复**（2026-10-04，用户选定）：给 `llm.call` 加**可选** `response_format`
（`"text"` / `"json_object"`，也接受 `{"type": …}`；**缺省仍是 `json_object`**，语义与改动前
逐字一致；非法值在进调用器之前就**可读失败**）；`"text"` 的实现是**不发**该字段；压缩插件的
总结调用显式传 `"text"`（输出形状改由追加指令写死）。落点：`execute_mounts.dart`
（解析/透传/回包 echo 生效值）、`llm_json_caller.dart`（`call(responseFormat:)`）、
`core_server.dart`（`_stationLlmCall` 转参）、`examples/plugins/compact_plugin.py`。

**验证**：`packages/tree_core/test/llm_json_caller_test.dart`（新：缺省硬设 json；text 形态请求体
**不含** `response_format`；text 仍解析回包 json）+ `plugin_execute_new_commands_test.dart`
（默认 / `text` / 对象形态 / 非法值可读失败）+ `compact_plugin_e2e_test.dart`（真插件断言总结
调用带 `response_format=text`）+ `python examples/plugins/compact_plugin.py --selftest`。

**状态**：已修复（核心侧 + 插件侧 + 文档口径同步）。**遗留**：
1. ~~端到端省钱效果要重建核心 + 重新打包插件后由真机账本复核~~ **已真机复核**（2026-10-04）：
   22:20 的发布件（核心与 `plugins/compact_plugin.py` 都是新版）重启后那次压缩，`source=llm.call`
   342638 prompt / **342528 cached（99.97%）**；修前同日 21:39:51 的同类调用是 242023/**0**
   （与 #28 是同一笔，两条根因叠在同一次压缩上）；
2. text 形态下输出格式靠指令约束，偶发非法 JSON 会走"插件回 `null` ⇒ 核心回退内置压缩"；
3. 内置总结器（`LlmSummarizer`）本就不复用对话前缀，不在本次范围。

---

## #28 重启后的第一次压缩 0 命中：钉住的系统提示词只活在内存里、且冷启动首次拼装恒缺"工作空间提示词文件"那一段

**现象**（2026-10-04，用户："本次压缩仍旧零命中"；已由 API 后台取证确认为**真 0**）：
核心重启后第一次请求（正好是最贵的压缩）那笔 `llm.call` 的 `cached_tokens` 是 0/null，而重启前同一
会话的 turn 命中 99%。账本现场：21:37:17 turn 262559/**261376** →（21:39:16 核心重启）→
21:39:51 llm.call 242023/**0** → 21:40:45 turn 32358/**6144**（提示词重建后谱系从头积累）。

**根因**（两条叠加；都落在消息序列的**第 0 条**上 ⇒ 从第 0 个 token 起不匹配 ⇒ 真 0，不是部分命中）：

1. **冷启动首次拼装缺段**：`SystemPromptStore.snapshot()` 在缓存未热时 `return cached ?? ''`
   （同时 `_refreshLater` 后台补读）⇒ **本进程第一次**调用恒返回空串；而这段
   （`<工作空间>/.self/system_prompt.md`）被 `systemPromptWithWorkspace` 排在提示词的**最前面**。
   `core_server` 的 `promptStatePrewarm` 只热 ⑦/⑧（Spec 索引 + 已选全文），**漏了这条通路**——
   与 #8 同一类（当时的注释原文就写着"冷热形态切换会让 `[0] system` 换字节 ⇒ 整条前缀缓存作废"）。
2. **钉住值只在进程内存里**（`ConversationService._systemPrompts`）⇒ 每次重启都重建；只要这次重建的
   结果与上一次钉的不同（本次：会话在 21:33 `spec select` 挂了两个规范全文，而旧 pin 是更早建的），
   整条缓存谱系作废。

**证据**：

| 观测 | 值 |
| --- | --- |
| 会话存储 `session.json` 的 `compacted_context[0].content`（= 压缩时那份提示词） | **1980 字**，开头是 `环境：D:\app\flutter-sdk…`（agent 自己的提示词），**3358 字的工作空间段一个字都没有** |
| 核心日志 | `中转站上下文的系统提示词已刷新（22129 字 → 1980 字）` |
| 命中量反证 | 21:40:45 的 6144 token ≈ 新旧提示词**相同的头部**（工作空间文件 + agent 提示词 + 工作空间段 + Spec 索引），断点正好落在 `已选 Spec 全文` 段（那是 21:33 才挂上的） |
| 热身窗口 | 那次压缩的 wire 请求建在 21:39:27（重启后 11 s），MCP 21:39:42 才就绪（日志另有"本轮对话暂不带它们的工具"） |

**修复**（2026-10-04，用户定稿断言：「系统提示词的重建必须在初次对话或 compact 后，断言：若需启用
新的工作空间提示词文件 + agent 提示词 + 工作空间段 + Spec 索引 + 已选 Spec 全文 + 用户可编辑提示词，
必须开新会话或 compact，否则**必用缓存复用旧版快照**」）：

- `CoreSession` 新增 `system_prompt_pinned` / `system_prompt_pinned_at`（落在 `session.json`）；
  取用顺序 = 内存 → **会话记录（逐字复用，不比对来源）** → 兜底现拼（**不落库** + 一行日志）；
  **重建只有两个时机**：① 会话**初次对话**（会话里没钉过）② **compact 之后**；
- `promptStatePrewarm` 补上工作空间提示词文件（`SystemPromptStore.refresh`）：**所有冷热来源**都在拼装
  之前热完；并把 `_ensureSystemPromptPinned` 提到 `_autoCompact` **之前**、`wireRequestProvider` 里也先
  await 一次 ⇒ 压缩的前缀与这一轮真会发的是同一串字节；
- 用户改 agent 提示词 / 重置工作空间**不再**立刻重建（按断言：旧快照继续复用，要生效请开新会话或压缩
  一次）——那两处改为留一行日志说明。

落点：`store/records.dart`、`store/{tree_store,file_store,memory_store,subagent_store}.dart`、
`agent/conversation_service.dart`、`server/core_server.dart`；口径写进
`agent/README.md` 不变量 5。

**验证**：`test/system_prompt_pin_persist_test.dart`（新增 4 例：跨重启 `[0] system` 逐字相同 /
来源变了仍复用旧快照 / 初次对话必须先热完来源 / compact 后重建并重新落库）+ 既有
`test/system_prompt_pin_test.dart`（发消息不重建 / 显式失效后重建）。**先红后绿已做实**：关掉预热 ⇒
第一轮提示词以 `## 工作空间（软约束）` 开头（缺段，与现场物证逐字一致）；关掉落盘 ⇒ "来源变了仍复用"
用例实际拿到的是**重建后**的新来源串。

**状态**：已修复（核心侧 + 文档口径）。**遗留**：
1. ~~真机省钱效果要重建核心 + 重启 + 触发一次压缩后由账本复核~~ **已真机复核**（2026-10-04，用户确认
   + 本机账本/日志）：重建核心（22:20 打包）→ 重启 → 触发一次压缩，那笔 `llm.call` = 342638 prompt /
   **342528 cached（99.97%）**；修前同日 21:39:51 的同类请求是 242023/**0**。核心日志里同一条刷新也从
   修前的 `22129 字 → 1980 字`（反向、缺段）变成 `1980 字 → 22129 字`；新核心 22:20:37 把 22129 字的
   钉住值**落库**（`session.json` 的 `system_prompt_pinned`），压缩后的新谱系 turn 照常 99.9% 命中；
2. **升级后第一次拼装**仍可能与旧进程钉的不同（旧会话没有落库值）⇒ 一次性断缓存，不可避免；
3. **工具表**仍是同一类头部风险（本次那次压缩正好落在 MCP 预热窗口里、少两份工具声明）。不变量 5 的
   既有口径是"工具表每轮现取、不进前缀"，但端点确实把工具定义渲染进提示词（实测：同样 messages 加
   1 个工具定义，prompt_tokens +270）——"不进前缀"只在**客户端拼装**这一层成立。真要保住缓存，需要在
   "外设未就绪"时显式提示或推迟压缩，本次未动。

## #29 SSH 链路判失活之后**永不恢复**（只标记、没有任何重建路径）⇒ 只能重启应用

**现象**（2026-10-05，用户截图：右栏「文件 → 文件浏览」根目录报错整块红字）：

> `SSH 链路失活：连续 1325 次心跳丢失（心跳间隔 10s，阈值 3 次）；连接未关闭，心跳恢复后自动恢复`

同一个 agent 的**一切 ssh 能力同时失效**：`[core:msg] 写活动日志失败（agt_…）：SSH 链路失活…`（core.log 34 行）、
远端命令与 `hook=true` 后台任务被"会话失联"转后台、`read`/`edit` 工具直接失败、文件面板根目录报错。
**远端主机此刻完全可达**（实测 `TCP 192.168.0.208:22` 连接成功 117 ms、ping 通）——所以不是"远端挂了"，
而是**应用自己再也回不去**；用户唯一的出路是重启应用。

**根因**（两层叠加；第二层才是要害）：

1. **触发**：2026-10-05 03:29:47 前后这条 TCP 被掐断（同夜 22:56 另有 `SSHSocketError(… errno = 121)` 记录）。
   触发方**判不出来**（远端 sshd 重启 / 局域网瞬时抖动 / Windows 侧 socket 重置都符合）——这不是本条的重点。
2. **不可恢复（代码缺陷）**：判失活之后**没有任何重建路径**，而一条已经断掉的 TCP **不会自己活回来**：
   - `SshLiveness` 只标记 + 唤醒在途操作，明确"不关连接"；恢复只能靠**一次成功的心跳/读写**（`recordBeat`），
     而死 socket 永远给不出；
   - `DartSshTransport._beat()` 失败只 `recordMiss()`，**没有重连**；`_client`/`_sftp` 还是 `final`；
   - `WorkspaceToolRunner._ioFor` 把每个 owner 的 IO **永久缓存**（`_ios[ownerId]`），只有核心关停 `close()` 才清空；
     全仓也没有"重连 / 缓存失效"入口（`api_paths.dart` 只有心跳参数端点）。
   ⇒ 计数每 10s +1 涨到天亮；文案里那句「心跳恢复后自动恢复」在这种情形下**永远不会发生**（误导）。
   文档当时已经写着"心跳丢失 ⇒ 显式失败**并触发重连**"（`docs/architecture.md` §11）——**代码没做到，是文档-代码偏差**。

**证据**：

| 观测 | 值 |
| --- | --- |
| 计数轨迹（用会话消息的真实时间戳锚定） | 03:30:20 → 3；03:33:54 → 24；03:56:59 → 163；04:39:21 → 417；06:26:07 → 1057 |
| 丢失速率 | **精确 1 次 / 10 秒**（24→163 = 9.96s/次；163→417 = 10.0s/次；417→1057 = 10.0s/次） |
| 截图里的 1325 | 06:26:07（1057）+ 268 拍 × 10s = **07:10:47**；用户粘贴截图的 id 时间 = 07:11:34 ✔ |
| 远端可达性（排障当时实测） | `TCP 192.168.0.208:22` 117 ms 连上、`ping` 通 |
| 进程存活 | `tree_core` pid=17544 自 2026-10-04 22:20:31 起未重启 ⇒ 缓存里的死连接跟着进程活到底 |

**修复**（2026-10-05，用户要求原话：「保持心跳失活判超时的断言，但判超时后重连 + 显式『重连』入口；
同步把"心跳恢复后自动恢复"改成真实语义，给 log 加时间」）：

- **判据一个字没动**：判死仍只看"连续 N 拍心跳窗口内没回包"；退避是**两次尝试之间的节奏**，
  不是静态时长上限，单次建连照旧不设超时（M9 1.1 不变量 4）。
- **自动重连**：`SshLiveness` 新增 `onStale`（**只在跨过阈值的那一拍**通知一次）→ `DartSshTransport` 起
  `SshReconnectPump`（新文件 `packages/tree_local_exec/lib/src/ssh_reconnect.dart`：单飞 + 退避
  `5s→10s→30s→60s`，之后每 60s 一次，直到成功 / `close()`）。**不阻塞调用方**：在途操作照旧立刻显式失败。
  重建"**先建新、再换旧**"：成功才替换会话并清空丢失计数，失败抛可读 `WorkspaceIoException` 且保持失活态。
- **显式「重连」入口**：`ReconnectableWorkspace`（`linkStale`/`linkMessage`/`reconnectLink()`，
  `SshWorkspaceIO` 实现、`PrivateWorkspaceIO` 透传）→ `WorkspaceToolRunner.reconnectSshLink` →
  `POST /api/agents/{agentId}/ssh/reconnect`（`ApiPaths.agentSshReconnect`）→ 右栏文件面板根目录**错误块上的
  「重连」按钮**（`Key('file-tree-reconnect')`；`{agentId}` 取 `teamId`，不是 `workspaceId`= `ws_<id>`）。
- **文案说真话**：`SshLiveness.staleMessage` 改成「…**旧连接已判死、不会自行恢复**（核心会按退避自动重连，
  也可用「重连」立即重建）」。
- **顺手治了排障本身**：`CoreLogSink` 的**落盘行**加行首时间戳（`<ISO8601 带时区> pid=<pid> <原行>`）——
  这次定位只能靠"会话消息的时间戳反推 core.log 行"，因为没有时间戳；stderr 那份**逐字不变**（按 stderr 断言的测试不受影响）。

落点：`tree_local_exec` 的 `ssh_liveness.dart` / `ssh_reconnect.dart`（新）/ `dartssh_transport.dart` /
`ssh_workspace_io.dart`；`tree_core` 的 `tool/workspace_tool_runner.dart` / `agent/private_workspace_io.dart` /
`server/core_server.dart` / `util/core_log_sink.dart`；`tree_protocol` 的 `api_paths.dart`；前端
`lib/io/api_service.dart` / `lib/ui/widgets/file_tree.dart`。口径写进 `tree_local_exec/README.md` 不变量 6、
`tree_core/lib/src/tool/README.md` 不变量 3、`tree_core/lib/src/util/README.md` 不变量 8、`docs/architecture.md` §11。

**验证**：

- `packages/tree_local_exec/test/ssh_reconnect_test.dart`（新）：节拍器单飞 / 退避走完一直用最后一拍 /
  关停后不再试 / 失败原样抛；`SshLiveness.onStale` 只在跨阈值那一拍通知一次（恢复后可再通知）；
  `SshWorkspaceIO` 的 `linkStale`/`reconnectLink` 可见面，**本机后端不实现该能力**（`is ReconnectableWorkspace` 为假）；
- `packages/tree_local_exec/test/ssh_liveness_test.dart`：新增 `onStale` 两例 + 文案钉子（**不得**再出现"自动恢复"）；
- `packages/tree_core/test/ssh_reconnect_api_test.dart`（新，7 例）：200（真的打到链路层、`stale` 复位）/
  400（本机 agent，"用错入口"不该报 500）/ 404（无此 agent）/ 500（重建失败 + 可读原因，且**保持失活态**）/
  501（工具执行器未接入）；路由完备性由既有 `server_test` 的覆盖度用例兜住；
- 前端 `test/file_tree_reconnect_test.dart`（新，3 例）：错误块出现按钮 / 点击打到**真 agentId** 并重拉 /
  失败显示 detail 且不清空内容；
- `packages/tree_core/test/core_log_sink_test.dart`：新增"落盘行首时间戳"（假时钟精确断言 + 形状正则）与
  "时间戳在 `write()` 当下取"两例；**stderr 逐字不变**也有断言。

**状态**：已修复（自动重连 + 显式入口 + 文案 + 日志时间戳；全量测试与静态检查见本次提交的验证记录）。**遗留**：

1. **真机 sshd 未复跑**：本仓库没有可连的 sshd，`DartSshTransport` 里"真建连"那几行**只能靠门控用例
   （`TREE_SSH_TEST_*`）与手工核对**；本次单测钉的是"策略与接线"（假连接器 / 假传输），不是"远端真的能重连上"。
   谁有真机目标，请跑 `packages/tree_local_exec` 的门控用例 + 一次"拔网线再插回"的现场验证；
2. **远端不可达时，显式重连这次 HTTP 请求会一直等**（不设静态超时是既有口径）——前端已给"重连中…"态与禁用点击；
   远端长时间不可达时请依赖传输层的后台退避重连，不要连点；
3. **换会话会让旧 shell 通道失效**（旧 `SSHSession` 被关）：它们按既有口径收口（`exitCode` 给 -1 / 显式失败），
   重连只保证"之后可用"，不承诺"在途的交互终端续命"；
4. **触发方仍未定论**：03:29:47 那次 TCP 被谁掐断（远端重启 / 局域网抖动 / Windows socket 重置）没有本机证据；
   同夜 22:56 的 `errno=121` 与它不是同一条连接（若是，计数本应从 22:56 起涨）；
5. `LivenessTracker`（MCP / WS / LLM 的通用台账）**保持原语义**：那些通道的上游本来就能重建（MCP 懒连接、
   WS 前端重连），本次不清扫它们的文案与行为。

---

## #30 图像上传被中转站 400 拒掉 ⇒ agent「读图片拿不到像素」（只剩路径/base64 文本）

**状态**：已由「**内联 base64 回退**」修复（2026-10-05）。⚠️ 最初的判定根因（"表单缺
`model` 字段"）**已被真机探针证伪**，见下「根因（含实测证伪）」。

### 现象

- 用户勾了 `if_vision` 的模型发图，模型只说"我拿不到图"；核心日志反复出现
  `[core:vision] [vision] 上传失败：HTTP 400 {"error":{"code":"","message":"Model name not specified, model name cannot be empty (request id: …)","type":"new_api_error"}}`。
- 现场：`%APPDATA%\Tree\logs\core.log`，pid=17544 自 2026-10-04 23:12 起、pid=39968 于 2026-10-05 13:22:24/13:24:53/13:30:25 各一条；模型 `deepseek-v4.1-flash` @ `https://token.ai-galaxy.com/v1`（new-api 中转站）。
- 对照：同一台机器上 `deepseek-flash` @ `https://api.deepseek.com`（官方）上传是好的（`config/vision_files.json` 里有 `file-api-…` 记录）。

### 根因（含实测证伪）

1. **真实根因（实测确定）**：那个端点**不支持 Files API**。`packages/tree_core/tool/probe_vision_upload.dart`
   （一次性探针，同一张 70 字节 PNG，只打 `/files`、不发 chat）实测：
   `token.ai-galaxy.com/v1` 对 **不带 `model` / 表单带 `model` / 查询串带 `model`** 三种带法
   **一律 400** `Model name not specified, model name cannot be empty`；同一时刻
   `api.deepseek.com`（官方）**不带与带 `model` 都上传成功**（拿到 `file-api-…`，未知字段被忽略）。
   ⇒ 400 与新老表单无关，**"给表单加 `model`"救不了它**（最初判定的根因被证伪）。
2. 上传失败后 `VisionFileResolver.resolve()` 返回 null ⇒ 引擎只发路径 ⇒ 模型看不到像素
   （`read` 工具那条路则是把 base64 当文本塞进 tool 结果，同样不是像素）。
   ⇒ **真正让图送达的是"失败即内联 base64"这条回退**。

### 修复

- `visionMultipartBody()` / `VisionFileUploader` 增加 `model` 字段，值取该 agent 解析出的
  `CoreModelConfig.modelId`（**不硬编码**；为空时不发该字段）。
  **实测口径**：对官方端点零回归（带与不带都成功）、对那个中转站**无效**（三种带法都 400）
  ⇒ 这一条**不是**本 issue 的解药，保留只为兼容确实要求该字段的 new-api 变体；
  `WorkspaceVisionFileResolver` 的上传器复用键改为 `baseUrl|apiKey|modelId`。
- **回退路径**：端点不支持 Files API / 上传失败（非 2xx、网络错、响应无 `id`、缺 `base_url`·`api_key`）时，
  `resolve()` 返回 `VisionImageRef.inline`，引擎产出
  `{"type":"image_url","image_url":{"url":"data:<mime>;base64,…"}}`（形状依据：DeepSeek 官方 Vision 文档的
  Chat Completions 口径 + 仓内旧后端实现；**不用** `{"type":"file","file_data":…}`——取值形态无文档依据）。
  内联受官方口径**单张 ≤ 32 MiB**（`visionMaxInlineBytes`）限制，超限或读不到字节才退回"提示词里给路径"。
- 三条硬约束不变（只读工作空间 IO / 失败绝不阻断本轮 / 密钥只进 `Authorization` 头）。

### 验证

- `packages/tree_core/test/vision_files_test.dart`：multipart **带 `model` 字段**（纯函数 + 真 HTTP 假端点两层断言）、
  400/网络错 ⇒ 回退内联（`base64`/`contentType`/`dataUrl` 逐项断言）、缺 api_key ⇒ 内联且零请求、
  超内联上限 ⇒ 返回 null；
- `packages/tree_core/test/vision_messages_test.dart`：内联回退时**请求体里出现
  `{'type':'image_url','image_url':{'url':'data:image/png;base64,…'}}`**；
- `packages/tree_core/test/attachments_ws_e2e_test.dart`：真 HTTP + 真 WS 端到端，上传成功断言表单带 `model`，
  上传 500 断言改为内联块且本轮不报错；
- `packages/tree_core/test/llm_protocol_test.dart`：内联块线协议形状 + `tryFromWire` 往返逐字一致。
- **真机探针（2026-10-05，本机；只打 `/files`，不发 chat）**：`token.ai-galaxy.com/v1`
  不带/表单带/查询串带 `model` **三种全 400**；`api.deepseek.com` 不带与带 `model` **均成功**
  ⇒ 既证明"该中转站不支持 Files API"，也证明"加 `model` 对官方端点零回归"。
  探针脚本：`packages/tree_core/tool/probe_vision_upload.dart`（可重跑；输出不含 api_key）。
- 全量：`cd packages/tree_core && dart test` → **1195 passed / 2 skipped，All tests passed**。

### 遗留

1. **内联形状未对真实 chat 端点实测**（本次明确禁止发真实 chat/completions）：依据是官方文档 + 仓内旧实现 +
   端点错误文案；中转站若不吃 `image_url`，该模型仍只拿到路径（不会比修复前更差）。
2. **`read` 工具读图仍是 base64 文本**（tool 结果在线协议里恒为字符串，`llm_types.dart` 的 `LlmMessage.toWire`）：
   要让 agent 用 `read` 读到像素需要改 tool 结果的线形态（多数网关只支持 user 消息含图像），本次未动。
3. **真机探针已做**（结论见「验证」）：它只覆盖 Files API 那一步。**上传成功后的 `file` 内容块引用效果**
   与**内联回退的实际形状**都仍未对真实 chat 端点实测（本次明确禁止发真实 chat/completions），
   依据是官方文档 + 仓内旧实现 + 单测。中转站若连 `image_url` 内联也不吃，那个模型仍只拿到路径
   （**不会**比修复前更差）。
4. **中转站场景下每张图仍会白跑一次 `/files`**（必然 400）后才内联：本轮没做"该端点已知不支持 ⇒ 直接内联"
   的短路/记忆，收益是一次无用的 HTTP 往返（无正确性影响）。

---

## #31 压缩总结「正文不是合法 JSON」⇒ 整包不接管、那笔几十万 token 的钱白花

**状态**：已修（2026-10-05）：报错细化 + 插件侧三段自愈 + 提示词收紧。

### 现象（现场）

- 契门（`agt_1790845986535_e7df51_3`）2026-10-05 13:19 的一次自动压缩**回退内置**：
  `core.log` → `[core:plugin] 压缩中转：插件未接管（回 null），回退内置 compact`，
  紧接着（31s 后）`[core:compact] 上下文已压缩（内置）：总结 499 条，保留 130 条`。
- 同一时刻那笔 `llm.call` 是**成功**的（`usage.jsonl`）：
  `{"at":"2026-10-05T13:19:49.528","source":"llm.call","model":"deepseek-flash",`
  `"prompt_tokens":734428,"cached_tokens":734080,"completion_tokens":4274,"estimated":false,"duration_ms":19467}`
  ⇒ 734k prompt（≈100% 命中前缀缓存）、19.5s 的总结调用**跑完了**，只因正文解析不出 JSON 被整包丢掉。
- 为什么事后查不到真正原因：`core.log` 里 `[core:llm-call]` **一条都没有**，
  会话提示只有一句"插件回 null（原数据放行 = 不改动，未接管）"。

### 根因（两处，都在"代码看得见、日志看不见"的地方）

1. **核心**：`LlmJsonCaller.call()` 解析失败时返回 `{error, text, model}`（**无 `ok`、无 `json`**），
   而 `ExecuteStationMounts._llmCall()` 把 `error` 之外的东西**全丢掉**
   （`StationCommandOutcome.failed(error)` ⇒ payload=null）⇒ 插件拿不到原文，**无法自愈**；
   该分支**不落任何日志**（只有流失败 `failure` 非空才写 `[core:llm-call]`）。
   旧文案还说"站点处硬设了 `response_format=json_object`"——而压缩插件为保前缀缓存**显式传了
   `response_format:"text"`**（见 #27），这条路上根本没发该字段，文案把人带偏。
2. **插件**：`compact_plugin` 只在 `not summary_result.get("ok")` 时 `_decline` 回 null，
   不做任何抢救；"为什么没接管"只进插件内存面板 + stderr，**核心侧只剩"插件回 null"**。

### 真机复现（2026-10-05 18:29）：报错齐了、插件却拿不到原文

上面那版修复装进安装目录（18:27）后**立刻复发**——这次的日志把"上一版漏了哪一跳"说得一清二楚：

| 证据 | 位置 |
|---|---|
| `[core:llm-call] llm.call 回包不是合法 JSON（agent=member_…_b model=deepseek-flash response_format=text 正文 9380 字）：{"background":"任务 20261002-mamba-reuse…` | `logs/core.log` 18:29:44.634 |
| `[core:plugin] 压缩中转：插件未接管（回 null），回退内置 compact；原因：[llm_call_failed] 总结调用 llm.call 失败：…；**原文 0 字**，前 120 字：` | 同上 18:29:44.635 |
| `[core:compact] 上下文已压缩（内置）：总结 483 条，保留 58 条` | 同上 18:30:19.763 |

- 那笔调用本身是**成功**的（界面「本轮调用列表」：插件 `llm.call` 输入 448,317 / 缓存命中 447,616 /
  输出 5,045 / 22.3s），核心也已经把 `text`（9380 字）放进了失败回包；
- **插件却报"原文 0 字"**：`StationCommandOutcome.failedWith(error, payload)` 的载荷在
  `StationInstance.execute()` 的 `ok:false` 分支被丢掉（那里只搬了 `error`）⇒ `plugin_bus` 回给插件的
  `payload` 恒为 null ⇒ 插件"本地修复 / 修复调用"两段都无从下手，当场弃权、回退内置。
- 教训：**"把 detail 放进回包"与"detail 真走到了插件"是两件事**——中间每一跳（执行站 → 插件总线 →
  插件进程）都得有用例钉住；上一版只测到 `ExecuteStationMounts` 的 `outcome.payload`。

### 修复

- **核心：细化报错 + 把产出带回去**
  - 解析失败回包加 `error_kind='json_parse'` / `text`（原文）/ `text_length` / `truncated_suspect`
    （末尾不是 `}`·`]`，或括号·引号不配平）；**文案按实际响应形式分支**（text 形态不再谎称硬设了 `json_object`）。
  - 该分支**落一条 `[core:llm-call]` 日志**：agent / 模型 / 响应形式 / 正文长度 / 是否疑似截断 / 首 200 + 末 100 字。
  - `StationCommandOutcome.failedWith(error, payload)`：命令失败但把 detail 原样回给插件
    （旧的 `failed(error)` 行为逐字不变）。
- **协议（纯增量，向后兼容）**：站点回包允许带可选键 `reason`
  （`{"reply":{"payload":null,"reason":"…"}}`）——`StationReply.reason` → `StationRelayResult.reason`
  → 核心日志 + `relay_skip_reason` / 会话提示。老插件不带该键时行为逐字不变。
- **插件：三段自愈，硬上限 = 1 次额外 `llm.call`**
  1. `salvage_json()`：**免费**本地修复——去 BOM/零宽字符、剥代码块与前后夹话、去尾逗号（**不猜内容、不补字段**）；
  2. 修不了 ⇒ 一次「**判断完整性 + 修 json**」调用：输入只有那段原文，**不发 `response_format`**
     （站点缺省即 `json_object`）、**不带 `tools`**、**不设 `max_tokens`**（设小了就是下一次截断、钱又白花）；
     要求回 `{"complete":…, "reason":…, "summary":{…}}`，`complete=false` 时把截断原因写进摘要；
  3. 仍不行 ⇒ `_decline(code=…)`：原因含 code + 原文长度 + 前 120 字，并经回包 `reason` 交给核心。
  - 抢救回来的摘要**一律显式标注**"⚠️ 由本地结构修复得到 / 由一次 JSON 修复调用补全，可能不完整"。
- **提示词收紧**（`SUMMARY_INSTRUCTION`）：只输出一个 JSON 对象 / 禁代码块与解释 / 四个键必须齐 /
  字符串禁裸换行·禁尾逗号 / **完整优先、不要求少写**（防截断靠"不设小 `max_tokens` + json 契约"，不靠少写）。
- **失败载荷必须穿过每一跳**（2026-10-05 18:35 补，见上「真机复现」）：`StationInstance.execute()` 的
  `ok:false` 分支改为 `payload: outcome.payload`——`failedWith` 写了却没生效的那一跳就在这里；
  同时给 `StationCommandResult.payload` 的文档补上"失败时也可能非空"。
- **`[core:llm-call]` 明细补上解析错误的原话**（`FormatException` 的 message，含 offset）：首尾预览
  看不出"坏在哪个字符"时它是最短的线索（真机两次事故都只剩"正文 9380 字"这类信息）。
- **协议口径同步到指南**：`docs/plugin-development.md` §6.1 写入"失败回包也可能带 `payload`"
  （`llm.call` 失败形状 `{ok:false, error, error_kind, text, text_length, truncated_suspect}`）——
  指南是协议唯一口径，插件按它写自愈。

### 验证

- `python examples/plugins/compact_plugin.py --selftest` → **全部通过**，含新增三例：
  ⑯a 本地修复成功且**零额外调用**；⑯b 截断时**恰好 1 次**修复调用，且该次不带
  `tools` / `response_format` / `max_tokens`；⑯c 都失败 ⇒ 不接管且回包带 `reason`（含 `repair_failed`）。
- `cd packages/tree_core && dart test` 全绿、`dart analyze` 无新增错误（通过数见当次提交说明）。
- **真机那一跳的回归用例（2026-10-05 18:35 补，先证伪再修）**：
  - `test/plugin_execute_new_commands_test.dart` ›「llm.call：解析失败也必须把原文（text）经执行站
    回给插件」：钉住 `StationInstance.execute()` 这一跳（**先把 `station_instance.dart` 的修复 stash 掉、
    该用例即失败**：`payload` 为 null）；
  - `test/compact_plugin_e2e_test.dart`（**真 Python 进程 + 真总线**）三条：
    ① 正文只有尾逗号这类纯语法问题 ⇒ **零额外调用**（本地修复免费）就接管、摘要标注"由本地结构修复得到"；
    ② 真截断 ⇒ **恰好 1 次**修复调用（断言该次不带 `tools` / `response_format` / `max_tokens`）后接管、
    摘要标注"由一次 JSON 修复调用补全 + 模型判定原文被截断"；
    ③ 三段全败 ⇒ 回退内置，且不接管原因里带 `repair_failed`（**不再是"原文 0 字"**）。
    **同样先证伪**：把修复 stash 掉跑 ①，输出与真机一字不差——
    `压缩中转：插件未接管（回 null）…；原因：[llm_call_failed] …；原文 0 字`、`source` 是 `builtin`。

### 遗留

1. **修复调用本身也是模型调用**：它仍可能回坏 JSON（那就只剩"不接管 + 回退内置"），只是多了一次小成本的补救；
2. **原文只经回包传给插件、不落盘**：连插件抢救都失败时，完整原文只存在于 `[core:llm-call]` 的 300 字预览里
   （要完整原文得再加"落盘"能力，本轮未做）；
3. `truncated_suspect` 是**廉价启发式**（不做完整 JSON 词法分析），只用于给修复调用当提示，不作为判据。

## #32 心跳还活、服务端却拒绝新通道 ⇒ 自动重连不触发（git 历史 / terminal 全挂，5 小时不自愈）

**状态**：已修（2026-10-07）：链路级故障也拉起同一份后台重建（**判死判据不变**）+ 执行站 `ssh.reconnect`。

### 现象（现场）

- 契门（`agt_1790845986535_e7df51_3`）2026-10-07 **07:29 → 12:47（约 5 小时）**远端链路不可用：
  - `core.log` 07:29:05.918 → `后台任务失联 hook_1791322445851_76：远端命令执行失败：SSHChannelOpenError(2: open failed)`；
  - 会话 `ses_1790927742041_b5d93d_72` 07:29:15 →「Both calls failed with `SSHChannelOpenError(2: open failed)`
    ⇒ the link is down again」；12:42:59 →「连不上（第三次同样的 `SSHChannelOpenError`）」。
- **UI 是分裂的**：文件浏览（SFTP）**可用**；Git 历史页报「读取远端 Git 历史失败：远端命令执行失败：
  SSHChannelOpenError(2: open failed)」。
- **关键反证**：这 5 小时里 `core.log` **一条 `SSH 链路失活（连续 3 次心跳丢失），开始后台重连…` 都没有**
  （上一次是 10-06 15:38，那次自愈成功）——说明**自动重连根本没被触发**。
- 远端实测可达（`Test-NetConnection 192.168.0.208 -Port 22` → True）。

### 根因

1. **判活（心跳）与"通道能不能开"是两件事**：心跳走 SSH **global request**（不占 channel），
   服务端照常回 ⇒ `SshLiveness.isStale == false`；而服务端此时开始拒绝新的 **session 通道**
   （`SSH_MSG_CHANNEL_OPEN_FAILURE`，reason 2、描述「open failed」，dartssh2 `ssh_client.dart:1473` 抛出）。
2. **自愈的触发面只认心跳判死**（`SshLiveness.onStale` → `SshReconnectPump`），
   于是"心跳正常但新通道被拒"这一类**完全在触发面之外** ⇒ 一次也不重建。
3. **为什么文件浏览活着**：SFTP subsystem 通道是**建连时就开好**的、之后一直复用；
   git 历史 / terminal 工具**每次新开** exec 通道 ⇒ 每次都被拒。二者用的是**同一条连接**
   （`FileService.remoteIoFor` → `WorkspaceToolRunner._ioFor`，其注释明确"避免文件面板一条连接、工具又一条"）。
4. **UI 上还无处可点**：`file_tree.dart` 的「重连」按钮只在**根加载失败**的错误块上挂
   （注释原话："目前只有根加载失败时挂「重连」"）；文件浏览正常 ⇒ 没有错误块 ⇒ 按钮不可见，
   `git_history.dart` 又没有这个按钮。因此现场**没有任何手动恢复入口**（只能重启应用）。
5. **未确证**（如实标注）：服务端为什么开始拒绝新通道——需要远端 sshd 侧（会话配额 / 资源类）才能确认；
   TCP 层与 sshd 传输层都正常。**手动重建（新建 TCP 连接）在 10-05 / 10-06 实测都能恢复**，
   与"新连接有新配额"一致。

### 修复

- **链路级故障也触发重建**：新增 `packages/tree_local_exec/lib/src/ssh_link_fault.dart` 的 `SshLinkFaultRelay`，
  接入 `dartssh_transport.dart`——`run` / `openShell` 一旦以链路级错误失败（走到 `catch` 的一定是执行层 /
  链路层异常：命令非 0 退出是通过 `SSHRunResult.exitCode` **正常返回**的），就置一个连接级故障标记并起一次
  后台重建，**与心跳失活共用同一个 `SshReconnectPump`**（单飞 + 退避 + 可停止）。口径：**判死判据一个字没动**
  （`isStale` 仍只看"连续 N 拍心跳丢失"），这里只扩大"主动重建"的触发面、**不引入任何静态时长上限**；
  **换会话成功之后才清标记**（顺序反了就是"假活"）；本次调用仍**如实失败**（不阻塞调用方），
  文案追加「已触发链路重建，请稍后重试」。SFTP 侧**不改**：那条通道是建连时开的，不受"新开被拒"影响；
  它真坏掉时连接整体已坏，心跳会带走它。
- **执行站新增 `ssh.reconnect`**（`station_ids.dart` / `station_points.dart` / `execute_mounts.dart` /
  `core_server.dart` / `docs/plugin-development.md` §3.1 与 §6.1）：与 REST 端点、右栏「重连」按钮
  **同一份实现**（`WorkspaceToolRunner.reconnectSshLink`），三种结局（成功 / 该 agent 不是 SSH / 重建失败）
  如实表达，未接线时显式失败。

### 验证

- `packages/tree_local_exec`：`dart analyze lib test` 无 issue；`dart test` **261 passed**（4 个门控真机跳过）。
  新增 `test/ssh_link_fault_test.dart` 6 例（一次上报就拉起重连 / 重复上报只记数不叠第二个 / 失败按退避继续到成功 /
  `clear()` 后循环退出 / 关停后不再试 / 日志只喊一次），**先证伪**：把 `report` 里的 `pump.start()` 摘掉，
  「一次上报」「重复上报」「失败重试」三例即红；用例**自己不调 `pump.start()`**，所以"没拉起重连"瞒不过去。
- `packages/tree_core`：`dart analyze lib test` 无 issue；`dart test` **1200 passed / 2 skipped**（新增 `ssh.reconnect` 用例：
  目标透传 + 三种结局如实、未接线可读失败、四元组 fail-closed；另有内置点位清单门禁 **17 → 18**
  （执行 7 → 8）与"13 条命令 → 14 条"的**必要同步**）。
- **未做**：真机端到端（"通道被拒 ⇒ 自动重建 ⇒ 下一次调用成功"）需要一台会拒绝新通道的 sshd 才能复现，
  本机没有；这条只能靠现场复现观测。

### 遗留

1. **"自愈"的边界**：本修复保证"只要有一次操作因链路级故障失败，就一定会重建"；
   若**完全没有调用**（心跳好、也没人用），就不会有重建——那也不构成故障。
2. **服务端为何拒通道仍未知**：若根因是远端 sshd 会话配额被长期泄漏占满，**重建只是绕过**（新连接新配额），
   配额泄漏本身要在远端侧查（本轮未做）。
3. **UI 仍无手动入口**：文件浏览正常时「重连」按钮不显示（只挂在根错误块），`git_history.dart` 也没有。
   本轮按用户圈定的范围（自动重建 + 执行站）**未改 UI**——自动重建修好后正常情况下不再需要手动点。

## #33 打包自检卡死：核心的 stderr 是「没人读的管道」时，收到 shutdown 也不退出

**状态**：已修（2026-10-11）：自检改成**排空两条输出流**；**核心侧行为本身未查根因**（见「遗留」）。

### 现象（现场）

- `dart run tool/package_windows.dart --installer` 在**编译都成功之后**，卡在自检那步：
  ```
    握手 OK：http://127.0.0.1:62556（pid 10032）
  打包失败：TimeoutException after 0:00:30.000000: Future not completed
  #1  _verifyCore (tool/package_windows.dart:466)
  ```
  可**稳定复现**（空闲机器上也复现，不是负载抖动；重启机器/换数据根都一样）。
- 用探针复查：核心进程在写完 `shutdown` 之后 **30s+ 仍然活着**（不是 Dart 的 future 没收口）。

### 根因

**触发条件就是"核心的 stderr 是一个没人读的管道"**。实测矩阵（同一份 `tree_core.exe`，临时数据根）：

| 父进程的读法 | 核心收到 shutdown 后 |
|---|---|
| 不读 stderr（`stdout.first` 取握手行） | **不退出**（30s 超时，进程仍活着） |
| 读 stderr | **160~220ms** 优雅退出（exit=0） |
| stderr **重定向到文件** | **263ms** 退出（exit=0） |

排除项（都实测过）：
- **与 stdout 无关**：把 stdout 持续读满、或 `.first` 提前取消订阅，结果一样；
- **与插件无关**：把发行目录的 `plugins/` 挪走（连 `ssh_executor` 都不存在）仍然复现；
- **不是管道写满**：核心全程 stderr 只有 **几百字符**（实测 700~807），远低于管道缓冲；
- **不是 Dart 父子进程的通病**：用一个极简替身（写 stderr 若干行 + 等 shutdown + `exit(0)`）做同样两格实验，
  **两种读法都 18~19ms 退出** ⇒ 只有真实核心会卡。

### 修复

`tool/package_windows.dart` 的 `_verifyCore`：**排空 stdout 与 stderr 两条流**（stdout 首行当握手、
其余行记下来；stderr 全程收进缓冲），并在超时/非零退出/握手前退出三种失败里**带上 stderr 尾部**。
（真实启动器 `lib/io/core_process_launcher.dart` 一直在 `process.stderr.listen(...)`，所以**只有这个自检踩到**。）

### 验证

- 修后自检打印 `握手 OK` + **`优雅退出 OK`**，`package_windows.dart --installer` **exit=0**；
- 产物：`dist/tree-desktop-1.0.3-windows-x64.zip`（32.4 MB）、`dist/installer/tree-desktop-1.0.3-windows-x64-setup.exe`（24.3 MB）；
- zip 内容核对：`Release/agents/tree_agent-linux-{amd64,arm64}`、`Release/plugins/tree_ssh_executor.exe` 都在，
  且 `plugins/` 下无 `__pycache__` / `*.pyc`。

### 遗留

1. **核心为什么"必须有人读 stderr 才肯退出"没查到底**：Windows 匿名管道语义上，写几百字符不该阻塞，
   所以真正卡住的那一跳（`CoreLogSink.flush()` 的 `IOSink.flush()`？关停路径里某个 await？）**未定位**。
   当前判定为**低影响**（任何正常父进程都会读子进程的输出；本仓的启动器也一直读），因此按"记录 + 修自检"收口。
2. 若将来出现"无人读 stderr 的父进程"（守护进程化、纯后台启动、某些 CI 包装器），**这个坑会再出现**——
   届时应回来把它查成"核心关停不依赖 stderr 被消费"。


---

## #34 「重连中」被当成「判死」：一次网络抖动就让 hook 立刻失败，并在目标机累积执行器

**状态**：已修复（2026-10-11，`v1.0.3+3`；协议 §10 定稿）。
**影响**：SSH 执行器（中转站）链路上，任何一次网络抖动都会让**后台 hook 立刻失败**（本该等到退避耗尽）、
并且**提前回退内置 dartssh2**；恢复网络后在目标机上**多出一个执行器进程**（反复抖动会累积）。

### 现象（用户真机 `open@open`，2026-10-11）

- 物理断网模拟网络抖动 ⇒ **立刻**收到 hook 的失败。用户给的断言是：
  **重试（退避上限 30min）用尽后**才该向 agent 返回 hook 失败。
- 恢复网络后 `sudo lsof ~/.tree/agent/1.0.2/tree_agent-linux-amd64` 看到**两个 pid**
  （旧的不退，又拉了一个）。用户原话："在重新恢复网络连接后直接在目标主机另起了执行器进程"。
- 顺带发现：目标机上是 **`1.0.2`** 目录（当时已经出过 1.0.3+2 的包，见下"附带发现"）。

### 根因 1：插件的"未就绪"与"判死"共用一个 `error_kind`（**主因**）

链路（`v1.0.3+2` 当时的代码，逐跳都有行号）：

1. `packages/tree_ssh_plugin/lib/src/tunnel.dart` 的 `request()`：`state != ready`（**含 `reconnecting`**）
   ⇒ 回 `_notReady(...)`；
2. 同文件 `_notReady` 里写的是 `error_kind: TunnelErrorKinds.tunnelDown` —— **重连中也报 tunnel_down**；
3. `packages/tree_core/lib/src/plugin/plugin_tunnel_link.dart`（`_PluginTunnelSession.request`）：
   `ok != true` 且没有数字 `error_code` ⇒ `throw TunnelUnavailableException(kind, ...)`；
4. `packages/tree_local_exec/lib/src/tunnel_ssh_transport.dart` 的 `_call`：
   `on TunnelUnavailableException { _markDown(...); throw SshLinkStaleException(...) }` ⇒ **立刻判死**；
5. 后台探测 `queryBackground` 走的正是同一条 `_call` ⇒ `_TunnelBackgroundExec._probe` 的
   `_isTunnelDead()` 已为真 ⇒ `_failAsStale` ⇒ **立刻回 hook 失败**，`_settle` 之后**不再探测**
   —— 所以"重连后那个后台任务也没有回来"（再没人来认领它了）；
6. `packages/tree_core/lib/src/tool/workspace_tool_runner.dart` 的 `_ioFor` 在同一瞬间看到
   `tunnelDown` ⇒ 撤换 IO 缓存 ⇒ **提前回退内置 dartssh2**。

⇒ `512a124` 加的"断连不发通知 / 30s 慢探 / 判死才收尾"**只改了核心侧的等待逻辑**，
传输层把"重连中"提前当成了判死 ⇒ 那套忍耐**从未有机会生效**。

### 根因 2：旧执行器不退出（物理断网时它收不到 EOF）

`tunnel.dart` 的 `_attempt()` 每次重连都重新 `spawn`，且**从不**清理上一世 agent（`close()` 的注释
还专门写明"没有额外 kill"）；agent 的生命周期只靠 **stdin EOF**，而**物理断网时对端 sshd 收不到 FIN**
（会话与 stdin 管道都还在）⇒ 旧 agent 阻塞在 read 上不死；`--idle-timeout-ms` 缺省 **0 = 永不**，
只能等 sshd 的 TCP 超时（分钟到十几分钟）。用户 `lsof` 里那两个 pid 就是这么来的。

### 附带发现：1.0.3+2 的包里装着 **1.0.2** 编的插件与 agent

本地实测（同一工作空间）：

| 产物 | 生成时间 | 内含版本串 |
|---|---|---|
| `build/plugins/tree_ssh_executor.exe` | 10-11 **00:35** | `1.0.2` |
| `build/agents/tree_agent-linux-amd64` / `arm64` | 10-11 00:21 / 00:25 | `1.0.2` |
| `dist/tree_core.exe` | 10-11 06:12 | `0.0.0-dev` |
| zip 内 `Release/plugins|agents/*` | 00:35 / 00:21 / 00:25 | 即上表前三个 |

⇒ 升版本到 1.0.3 / 1.0.3+2 时**没有重跑** `tool/build_ssh_plugin.dart` 与 `tool/build_agent.dart`。
再叠加"**核心只发 `config`，插件读 `request['agent']`**（两边的键从来没对上）"⇒ 目标机上的驻留目录名
只能来自**插件自身的编译期版本**，所以显示的正是 `1.0.2`（**不是**"用户跑了旧版"，是我打包的锅；
本轮也已把核心那句从未生效的声明删掉）。

### 修复（`v1.0.3+3`；口径定稿在 [ssh-tunnel-protocol.md](../docs/ssh-tunnel-protocol.md) §10）

1. **新增 `error_kind: tunnel_not_ready`**（`connecting`/`booting`/`reconnecting` ⇒ **确定未执行**），
   核心侧**判死只来自两处**：心跳快照 `state == down`、插件进程已不可用；
   前台请求遇到 `not_ready` ⇒ **等隧道回到 `ready` 再发一次**（兜底预算 `_maxReadyWait` = 30 min）。
2. **插件保活 + 卡死强拆**：`ready` 期间每 20s `agent.ping`（10s 窗口，连丢 3 拍 ⇒ 拆掉重建）；
   `tunnel.reconnect` 走同一探针 ⇒ "进程在但不回帧"也能换掉（此前是 no-op）。
3. **执行器自觉优雅退出**：spawn 总是传 `--idle-timeout-ms 90000`（agent 收到任何帧就重置 ⇒
   健康链路永远到不了；物理断网时靠它自救）。
4. **重建前收掉上一世 agent**：按启动时的一次性 token 在 `/proc/<pid>/cmdline` 里核对后才 `kill`
   （核对不上不杀，零误杀）。
5. **版本口径与出包校验**：核心不再声明 agent 版本；`tool/package_windows.dart` 复制产物前
   校验版本串，不一致**拒绝出包**。

### 验证

- 单测：`packages/tree_ssh_plugin/test/tunnel_keepalive_test.dart`（**13 条**：失败面分类 / spawn 必带静默上限 /
  保活与卡死强拆 / `reconnect` 探针 / token 守卫形状）；
  `packages/tree_local_exec/test/tunnel_ssh_transport_test.dart`（**+4 条**：`not_ready` 等待后**只重发一次**、
  请求级 `tunnel_down` **不判死**、等超预算如实失败、插件不可用才判死）。
- **出包校验负例**（真跑）：拿仍含 `1.0.2` 的产物去出 1.0.3 的包 ⇒ **exit=3**，打印
  "`E:\...\build\plugins\tree_ssh_executor.exe` 里找不到版本串「1.0.3」…… 先跑：dart run tool/build_ssh_plugin.dart"。
- 真机门控（WSL 真 sshd + 真二进制 + 真插件，2026-10-11 实测）：
  - `dart run tool/tunnel_e2e.dart` ⇒ **37 项全过（0 失败）**，其中 ⑧ 段五条钉住本次修复
    （命令行带 `--idle-timeout-ms 90000`、掐断后插件进 `reconnecting` 且请求回 `tunnel_not_ready`、
    自动重连后只剩一个执行器、上一世 pid 已退掉、`SIGSTOP` 卡死被保活强拆并被收掉）；
  - `packages/tree_core/test/ssh_tunnel_e2e_test.dart` ⇒ 全过，含 ⑨ 段
    （起长任务 → 掐断通道 → **hook 的 `exitCode` 没有提前失败** → 自动重连后从落盘台账拿到真实退出码与日志）；
  - 目标机上的实测痕迹：`ps` 里 agent 的命令行是
    `/home/treee2e/.tree/agent/1.0.3/tree_agent-linux-amd64 --root /home/treee2e --token … --idle-timeout-ms 90000`
    （目录名 = **插件自报的 1.0.3**，不再是请求里那个提示）。

### 遗留

- 目标机上的**旧版本驻留目录**（`~/.tree/agent/<旧版本>/`）**不自动清理**（协议 §8 已记）。
  手工删是安全的，但**别删 `~/.tree/agent/state/`** —— 那是后台任务的台账与退出码。

---

## #35 插件重启换了实例 ⇒ 判死判据落空：核心缓存里那条死链路永久坏（"重启插件也没用"）

**症状**（用户 2026-10-11 真机）：左栏面板能用了，但**手动关闭隧道后无法重连**；更奇怪的是
**把 SSH 插件停用再启用也没用** —— 核心日志每 10 秒一条
`[core:tunnel] 隧道 conn-1 心跳失败：插件 ssh_executor 的输出流已关闭`（从 10:48:51 一直刷下去），
而且操作照旧失败。

**根因（两层，都是真 bug）**：

1. **传输层判死判据写窄了**：`_PluginTunnelSession` 把 `PluginHost` **固化在构造期**，而判死闸门看的是
   "**当前**有没有可用插件"（`pluginAvailable`）。插件停用→启用换了进程实例 ⇒ 新实例在跑 ⇒
   查询为真 ⇒ **不判死** ⇒ `FallbackableWorkspace.tunnelDown` 永远 false ⇒
   `WorkspaceToolRunner._ioFor` **永不撤换缓存** ⇒ 这条绑着**已关闭旧实例**的 IO 永久坏。
2. **面板侧没有恢复路径**：`close` 后插件把那条约隧道从台账移除 ⇒ 面板那一行（连同【重连】按钮）
   一起消失；而动作失败**只写 stderr**、界面上毫无反馈 ⇒ 表现就是"点了没反应"。

**修复**：

- 判死 = **这条会话赖以工作的那个中转站实例已不可再用**：`TunnelSession.boundHostAlive`
  （`!_host.isClosed`）‖ `pluginAvailable`；定稿表见 `docs/ssh-tunnel-protocol.md` §10.8；
- 面板动作的**结果 / 失败一律渲染成一行**（`TunnelUiPanel.lastActionNote`），关闭成功后明确写
  "核心下次使用这个工作空间时会重建"；
- `conn_id` 加**进程内随机前缀**（`conn-<rand4>-<seq>`）：插件重启后序号不再重来，杜绝
  "旧会话拿旧 `conn_id` 打到新实例的另一条隧道"（那会静默跨 root）。

**测试钉子**：`tree_local_exec` 两条（`插件换了实例（绑定通道已断、插件整体还在）⇒ 也要判死`、
`实例还在、只是这条隧道拉不到状态 ⇒ 不判死`）；`tree_ssh_plugin` 面板侧三条
（动作结果/失败当行显示、关闭后说明、重连已关闭隧道要看得见失败）+ `conn_id` 形状断言
（`plugin_loop_test` 不再硬编码 `conn-1`，改从 `ensure` 的返回值取）。

**顺带记下**：这类"判据写在'当前状态'上、而对象是'我绑定的那个'上"的错，症状都很像"重启也没用"——
排查时先问一句"**这条链路绑定的是哪个实例**"。

## #36 max_tokens 截断的半截工具参数落库 ⇒ 下一轮历史渲染 HTTP 500，整个会话中毒（重试 5 次全白烧）

**状态**：已修（2026-10-15）：三层自动修复（见 llm README 不变量 15）；传输层截断 500 快速通道保留作兜底。

### 现象（用户真机，2026-10-15 20:29）

- 界面上连屏四条「模型端点调用失败（第 1/5 ~ 4/5 次重试…）」，每次都是同一个 **HTTP 500**：
  `Failed to parse tool call arguments as JSON: [json.exception.parse_error.101] parse error at
  line 1, column 1751: ... missing closing quote; last read: "### 3.2 热重启的两个层次…"`；
- 出事的是一个写长设计文档的工具调用：模型往 `write` 的 `content` 里塞超长正文，65536 token
  生成到底也没写完。

### 根因（实地探测推翻初判）

- **初判错了**：以为 500 发生在生成阶段（截断当场报错）。探测（`192.168.0.208:8080`，qwen）：
  非流式 `max_tokens=96` 与流式 `max_tokens=260` 都是 **HTTP 200** + `finish_reason=length`，
  半截 `arguments` **原样透传**（流式里 delta 正常发到一半截断 + `[DONE]`）——端点对截断本身从不报错；
- 真正的 500 在**下一轮请求**：半截串经 `AgentToolStart.rawArguments → toolArgumentsRaw →
  messages.jsonl` 落库（它存在的理由是历史回灌逐字复现模型原文以命中前缀缓存），下一轮
  llama.cpp 渲染 chat template 时要 `jsonDecode` 历史里每条 tool_calls 的 arguments ⇒ 炸 500；
- ⇒ **确定性失败、会话永久中毒**：重试的是同一份中毒历史，必然断在同一个地方（截图里 5 次
  重试秒秒 500 与时间戳吻合），不修的话这个会话再也发不出任何请求。

### 修复（三层，用户口径：「补全工具调用字段（截断未生成部分用特殊标记），发回继续生成」）

- **修复本体**：`repairTruncatedToolArguments`（llm_types）——状态机扫描 + 有限回退，
  未生成部分嵌 `【⚠️TRUNCATED_BY_MAX_TOKENS⚠️】`，每个候选真过 `jsonDecode` 才放行；
- **会话组装处**（llm_session）：`finish_reason=length` 的跳逐条修复后**照常执行**（前半段落盘，
  marker 当"洞"），工具结果附续写指引（只进送模型那份）；thinking 与前半段都在历史里，
  模型从标记处续写即可——**不必重烧那 60k+ token 的思考**；
- **回灌把关处**（llm_agent_engine）：历史重建时 `toolArgumentsRaw` 先 sanitize（合法逐字放行、
  半截修复/包壳）——**存量中毒会话（包括出事那个）下一次请求即自动救活**。

### 测试钉子

`packages/tree_core/test/truncated_tool_args_repair_test.dart` 15 例（含真机 500 报错里那段半截
markdown 的还原）；`http_sse_transport_test` 『有限重试』组钉截断 500 不重试 +  可操作提示。

---

## #37 集成终端迁移后无承接方（PTY 数据面延后）

**状态**：**已修复（2026-10-25）**——按"REST 管会话 + 广播站推输出"落地，
核心仍不持有 PTY、没有新增流中继数据面。
（编号说明：本条原误编为 #31，与「压缩总结正文不是合法 JSON」重号，2026-10-26 改为 #37。）

### 现象（修复前）

- `packages/tree_core/lib/src/terminal/` 已删除（`terminal_service` / `local_pty_starter` /
  `pty_process` / `ssh_pty_adapter`）；核心不再产生 `terminal_ready` / `terminal_output` /
  `terminal_exit` 帧。
- `local_executor` 只注册 `file.*` / `exec.command`（一次性命令，无 PTY 句柄）；
  `ssh_executor` 的 PTY 依附于隧道内部事件，未向 UI 暴露。
- UI 终端面板仍以旧 WS 帧为入口，收不到任何数据。

### 根因

1. A5 按"核心零领域"删除终端实现，但承接方尚未实现；
2. 原方案（acceptance L-26）要求核心新增「与协议无关的流中继（`stream session`）」——
   这是一条**新数据面**，本期明确不做。

### 落地方式（已实现）

**两个执行器各自申报同形 REST 路由**（前缀按执行器分，核心只做归属转发）：

| 动作 | 本地（`local_executor`） | SSH（`ssh_executor`） |
| --- | --- | --- |
| 建会话 | `POST /api/terminal/local/sessions` | `POST /api/terminal/ssh/sessions` |
| 输入 / 执行 | `POST .../{sessionId}/input` | 同左（`/ssh/`） |
| 取消 | `POST .../{sessionId}/cancel`（写 Ctrl+C） | 同左 |
| 调整尺寸 | `POST .../{sessionId}/resize` | 同左 |
| 关闭 | `DELETE .../{sessionId}` | 同左 |
| 输出推送 | 广播站 `plugin.local_executor.broadcast.terminal` | `plugin.ssh_executor.broadcast.terminal` |

- topic 统一为 `terminal.<session_id>.output` / `.exit`；payload 即原终端帧
  （`terminal_output` 带 base64 `bytes`，`terminal_exit` 带 `exit_code`）。
- 实现位置：`plugins/local_executor/terminal_sessions.dart`、
  `plugins/ssh_executor/lib/src/terminal_sessions.dart`；UI 侧传输面
  `lib/ui/services/terminal_transport.dart`（REST + 按需订阅 `StationClient`）。
- **SSH 凭据**：UI 拿不到密码（`GET /api/agents/{id}` 刻意不回显），所以 UI 在开终端前先调
  `POST /api/agents/{id}/activate`（与 `tree.agent` 自建执行站 `agent_executor` 的
  `executor.activate` 同一实现）：local 只检查设备与工作空间，**ssh 真建连并登记租约**。
  之后终端会话带 `ssh_lease_id` 建立；激活失败（连不上 / 配置不全）在终端工具条给出可读原因。
  `ssh_executor` 仍保留 `host`(+`username`) 匹配兜底，都没命中回 409 并提示先执行一次操作。
- **本地 cwd 解析**（插件内，按优先级）：`body.cwd` → 委派信封的 `workspace_dir` →
  `<data_dir>/workspaces/<agent_id>`（核心默认工作空间口径）→ 插件当前目录。
- PTY 后端按"通用小件复制进插件仓"的纪律随 `local_executor` 分发
  （`plugins/local_executor/lib/src/pty/`，不依赖桌面仓的 `tree_local_exec`）。

约束（保持）：

- 核心只做**路由 + 身份透传**，不认识终端语义，不持有 PTY 句柄；
- 插件崩溃 / 停用 ⇒ 广播站推 `closed`，UI 顶部横幅提示并允许重开（会话不持久化）；
- 输出帧沿用 `StationDelivery.seq` 单调水位，UI 按水位去重 / 跳号记账；
- **不新增 WS 上行帧**：输入走 REST，UI 侧仍保持"功能调用一律 REST"。

### 测试钉子

- `plugins/local_executor` 自检 23 条（含"建会话 → 输入 → 收到 `terminal_output`
  → resize → cancel → close → `terminal_exit`"）；
- `plugins/ssh_executor/test/terminal_sessions_test.dart` 8 条（租约解析 / 409 /
  输入与取消 / 事件转播 / close / 远端失败 502）；
- `plugins/tree.agent/test/agent_executor_activation_test.dart` 5 条（local 只检查、
  ssh 真激活 + 缓存、统一失败形状、REST 200 / 404）；
- `test/terminal_panel_test.dart` 26 条（键盘→字节、帧→屏幕、选区/粘贴/IME 全部保留）。

### 关联

- acceptance：L-24（执行器 PTY）、L-25（执行站契约）、**L-26 已改为"REST + 广播站"并实现**；
- 文档：`agent_pluginization.md` §4.6、`ui-pluginization.md` 不变量 28/29 与终端归属表。

---

## #38 面板只能从发布仓库装插件，离线 zip 无入口

**状态**：**已修复（2026-11-01，桌面仓 `145f565`）**（2026-10-26 记录；对应 acceptance L-10）

### 现象

插件面板只有"从仓库安装 / 更新 / 卸载"；用户拿到离线的 `tree-ui-default-*.zip` 或第三方插件包时，
只能手工解压到插件目录（还要自己保证 `plugin.json` 与自校验字段正确）。

### 根因

核心只实现了仓库通道 `POST /api/plugin/release/{pluginId}/install`，
没有"本地 zip 安装"端点；UI 侧也没有文件选择与上传入口。

### 修复（2026-11-01）

1. `POST /api/plugin/install/local`（`ApiPaths.pluginInstallLocal`，进 `coreOwned` 40 条），
   `PluginDownloader.installFromZip` 与仓库通道共用同一套安装后处理（依赖闸门 → 写
   `plugins.yaml` → 热应用）；目录形态 zip 由 `_normalizeZipEntry` / `_readLocalEntry` 归一，
   卸载同时支持 `plugins/<id>/` 与单文件布局。
2. 面板新增「本地安装」按钮（`FilePicker.pickFile` → `ApiService.installPluginLocal`）。
3. `test/plugin_install_local_test.dart` 13 条（成功安装 / 清单非法 / 解压失败 / 依赖闸门 /
   卸载目录形态 / 旧文件不动）。

---

## #39 从旧版本升级缺少数据接管、备份与回滚

**状态**：已修复（2026-11-01；对应 acceptance L-05 / G-5；桌面仓 `cc1a920` / `cbdd8a5` / `1d05b2d`）

### 现象

插件化后 `agents.yaml`、会话历史（`data/<agent>/<session>/`）由 `tree.agent` 直接读写。
从旧版本升级时没有"迁移前快照 / 失败回滚"路径：插件若在首次接管中途失败，
用户可能看到空 agent 列表或读不出的会话，而原数据没有可回退的备份。

### 根因

存储布局已定为「插件自带 store + 原地接管」，但插件内**没有接管代码、备份与回滚用例**；
且当时 `core_settings` 未拆分（2026-11-01 已按乙方案·分文件完成，细则见
[agent_pluginization.md §4.8.1](pluginization/agent_pluginization.md)）。

### 修复（2026-11-01）

1. **先拆分 settings**（L-22，`cc1a920`）：核心 `core_settings` 分文件，领域键留在插件侧；
   配套门禁「核心 `toMap()` 不得含任何领域键」已落地。
2. **原地接管**：`plugins/tree.agent/lib/src/takeover.dart` 首次启动把 `agents/` 与 `data/`
   各拍一份快照到 `<root>/backups/takeover-<时间戳>/`，顺序 = 复制到 `.part-<时间戳>`
   → 改名成正式目录 → 写 `config/takeover.json` 标记；标记在且备份真实存在才算已接管。
3. **失败不动用户数据**：任一步失败删掉半成品、不写标记、返回可读原因；标记在但备份
   失踪 ⇒ 报失败且**不覆盖旧标记**（保留"那次备份去哪了"的线索，要求人工核对）。
4. **接管失败不阻断业务**：`AgentRuntime` 启动时接管失败只写一行 stderr 并继续使用现有数据
   （避免升级瞬间把用户挡在门外）。
5. **显式回滚入口**：`tree.agent_plugin.dart --takeover-status <数据根>` /
   `--rollback-takeover <数据根>`；回滚把备份覆盖回 `agents/` 与 `data/`（保留接管后新建
   的文件）并删标记，下次启动重新接管。
6. **用例**：`test/takeover_test.dart` 7 条 —— 首次接管备份并写标记 / 再次启动不重复备份
   （标记即幂等键）/ 回滚覆盖旧数据且删标记 / 无接管记录时回滚拒猜路径 / 备份丢失时接管
   报失败且不覆盖标记（回滚同样拒绝）/ 备份不可写时不写标记且用户数据原样 / 状态快照。

---

## #40 性能基线未测：合并发送与首字延迟

**状态**：已建基线（2026-11-01；对应 acceptance L-06 / G-6）；迁移前数据仍不可得

### 现象

插件侧要求"50ms / 32 token 合并发送"、目标"首字延迟差 ≤ 50ms"，
但迁移前后没有同条件对比数据，无法回答"迁到插件后是否变慢"。

### 基线（2026-11-01 实测）

脚本：`plugins/tree.agent/tool/bench_stream_pipeline.dart`（零外部依赖，单文件）。
原始结果：`plugins/tree.agent/tool/bench_baseline.json`。

固定参数：输出 **256 token**（每增量 1 token = 2 字符，`token_scale=2.0`）、
历史会话 **40 条**、每场景预热 1 轮 + 正式 3 轮；管道 = 脚本引擎 → `TokenPacer`
→ `_ChunkPump` → 只记录不发送的 hub（**不含网络、不含真端点**）。
环境：Windows / Dart 3.13.4 / i5-13400。

| token/s | 帧率 | 窗口 | 首帧延迟 | 整轮 | 帧数 | token/帧 均 | token/帧 峰 | 实际帧率 | CPU |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 40 | 25 | 40ms | 47ms | 6408ms | 160 | 1.6 | 2 | 25.0 | 1.0% |
| 40 | 20 | 50ms | 62ms | 6408ms | 128 | 2.0 | 3 | 20.0 | 1.6% |
| 200 | 25 | 40ms | 47ms | 1292ms | 32 | 8.0 | 10 | 24.8 | 0.3% |
| 200 | 20 | 50ms | 63ms | 1282ms | 26 | 9.8 | 13 | 20.3 | 0.9% |
| 1000 | 25 | 40ms | 47ms | 267ms | 7 | 36.6 | 49 | 26.2 | ≈0% |
| 1000 | 20 | 50ms | 63ms | 266ms | 6 | 42.7 | 64 | 22.6 | ≈0% |

### 结论

1. **合并窗口达标**：实际帧率贴着配置值（25fps → 25.0/24.8/26.2；20fps →
   20.0/20.3/22.6），帧窗口 40/50ms 均未越过 50ms 上限。
2. **首帧延迟 = 一个帧窗口 + 7~13ms 调度开销**（47ms vs 40ms、62~63ms vs 50ms）。
   这是管道自身的成本，可作为后续同参数重跑的对照量；**迁移前核心内置实现的实测
   数据已不可得**（A5 已撤走实现且当时未留档），因此"与迁移前差值 ≤50ms"只能先以
   本次数字为基准，下次改动同参数重跑对比——差值 ≤50ms 即达标。
3. **"32 token/帧"只在 token 速率 ≤800 时成立**：合并只按时间窗（`frameWindowFor`
   帧率），1000 token/s × 40ms = 40 token，20fps 时达 64 token（与结果一致）。
   真实模型速率（40~200 token/s）下每帧 1~13 token，远低于 32。原口径出自插件→核心
   **stdio 行式协议**的单行体积；当前走驻留进程广播站，不应为了压到 32 而把帧率反向
   放大（帧越多带宽越差）。**若将来确有 32 上限要求，应在 `_ChunkPump.add` 里按累计
   token 提前切帧，并同批更新 acceptance 口径**，不要在本基线里偷偷改语义。

重跑（同一份脚本、同一组默认参数即可复现）：

```powershell
cd plugins\tree.agent
dart run tool\bench_stream_pipeline.dart --runs=3
```

---

## #41 引导壳无托盘，全部 UI 卸载后只剩控制台菜单

**状态**：延后（2026-10-25 已拍板本期不做；对应 acceptance L-13）

### 现象

引导壳（`Tree.exe`）没有托盘图标，只有控制台菜单（打开主界面 / 退出）。
全部 UI 插件被卸载或未安装时，用户只能对着控制台操作，误关窗口即失去入口。

### 修复方向

托盘图标 + 菜单（打开插件管理页 / 拉起默认 UI 插件 / 退出）；
单独排期，不阻塞其它项。

---

## #42 tree_core 全量测试满负载下假红：判据挂在挂钟上（两处）

**状态**：已修复（2026-10-31）；产品代码无缺陷，两处都是测试同步方式问题。
**影响**：§5.2 门禁每 3~5 次全量就假红一次，后续每个改动片都会被这条假红拖住。

### 现象

`packages/tree_core` 全量 `dart test`（默认并发）偶发 1 条失败，两条用例都翻过：

```
test/ui_station_ws_test.dart: UI 站点总线（集成） 同插件两个窗口订阅同站，各自收到投递（seq 各自从 1 开始）
  TimeoutException: 超时等待两个窗口都应收到；已收到：[station_delivery]

test/plugin_close_no_hard_timeout_test.dart: A 心跳在、只是慢 ⇒ 跑很多拍看门狗也绝不收尸（D8 的正命题）
  Expected: <0>
    Actual: <1>
  心跳在就不是杀人的理由（D8）
```

实测频率：站点那条 5 轮里 2 轮，收尸那条 10 轮里 1 轮。两条单独跑（各 8 连跑）都
100% 通过，只有全量并发时翻车。

### 根因（同一个类别：用例的前提挂在挂钟上，而不是挂在证据上）

- **站点用例**：用固定 `settle()`（40ms）等「核心把订阅帧处理完」，然后由测试自己
  `station.publish`。满负载时另一条连接的订阅帧还没处理，publish 已经跑完：那个窗口
  只收到稍后回带的 `reset`，之后永远等不到那条 `data`。
- **收尸用例**：看门狗每轮 `recordMiss()`，连续 N=3 拍拿不到入站证据才收尸，用例靠
  「15 轮 × 40ms」间接保证证据会到。满负载时测试 isolate 的 IO 被饿过整个判活窗口
  （120ms × 3 = 360ms），丢拍真堆到 3 ⇒ 收尸路径被触发。此前已经把窗口从 120ms 撑到
  360ms 来压抖动，仍然被跨过——**放宽 sleep 治不了这一类**。

两处都**不是产品缺陷**：投递只给通道已建好的订阅是设计语义，真实 UI 一定先拿到订阅
确认（`reset`）再依赖这条流；收尸判据在生产里是 2s × 3 = 6s 窗口，不会被百毫秒级调度
抖动跨过，是用例把窗口压到 360ms，等于顺手测了一遍调度器的抖动幅度。
站点那条曾疑似「第二窗口覆盖第一窗口的回包函数」，已排除——`StationSubscriber.key`
早已含 `channel_id`，同插件多连接彼此独立。

### 修复

把「等挂钟」改成「等确认证据到位」：

- `awaitSubscribed(ws, stationId)`：等点名本站的 `reset` 帧（订阅成功的同步回证）；
- `waitUntil(...)`：注册成功 / 站点注销没有确认帧，改为轮询核心状态；
- `/api/meta` 的 `ui[].connections` 用作窗口增删的可观察量（条例 20）；
- `waitBeatEvidence(bus, id)`：每轮看门狗前先确认 `missed_heartbeats` 已被新入站证据
  清零，丢拍因此永远只到 1、到不了 3；等不到证据就以「前提不成立」明说，
  而不是让看门狗替用例判死。

顺带补掉一处**假通过**：关掉一个窗口后原本立刻 `expect(站还在)`，在核心还没处理完
关闭时属于侥幸；现在先等连接表真的降到 1。

修复合计 **15 轮全量连绿**（其中 5 轮 `-j 16` 超订压测），每轮仍是 618 passed / 2 skipped。

### 追加（同日，同一类的另外四处 + 一处假前提）

第一轮修完再压 15 轮，仍有三处翻车，根因都在同一类上，但形态不同：

1. **自主节拍 vs 用例节拍**：`PluginBus.start()` / `applyConfigs()` 自己会挂一个
   `Timer.periodic(heartbeatInterval, watchdog)`。用例把节拍交给自己 `watchdog()` 手按，
   断言的却是「第几拍才杀」「刚断开不该有任何收尸」这类**按拍数**成立的性质——
   那个自主看门狗在 `await` 期间偷偷记拍，会把整条链（判失活 → 强杀 → 退出确认销账）
   自己跑完。C 实测多出 1 次 `straysKilled`，A 则表现为「等不到新心跳证据」
   （其实是被收尸后从台账里消失了）。这不是窗口不够宽，是**有两个节拍源**：
   修法是把间隔设成 5 分钟（等于摘掉自主看门狗，判活窗口本身没变），节拍归用例管。
2. **恢复类只跑一拍**：`degraded → ok` 的恢复用例 `await bus.watchdog()` 一次就断言
   `health == 'ok'`。pong 要经真子进程往返，满负载时那一拍先超时，丢拍计数又被垫上去。
   改成有界逐拍重试，判据落在可轮询的 `health` 上。
3. **`file_store` 等固定 50ms**：构造器里的 `ensureLayout()` 是 `unawaited` 的，
   改成轮询目录存在性。**注意必须让出事件循环**——用阻塞式 sleep 会把那次异步建目录
   永远排在后面，直接把用例做死。
4. **fixture 的假前提**（这一条最值）：`fixtures/suspendable_plugin.dart` 的「沉默形态」
   只发一个 `event('silent')` 就返回。核心关掉 stdin 之后，这个 isolate 已无任何待处理
   句柄 ⇒ **Dart 虚拟机自己就退出了**，于是「彻底沉默但也不退」这个前提从来就不成立，
   用例只是在赌进程死得比断言慢。补一个空转 `Timer.periodic` 钉住事件循环，沉默态
   必须等核心收尸才退。

改完再压 **15 轮全量连绿**（618 passed / 2 skipped，每轮一致）。

**教训（口径）**：赌「进程死得比断言慢」和赌「挂钟到点证据就到了」是同一件事；
断言的前提要用**核心状态**（台账行、确认帧、可轮询字段）表达，不要用时间和次数表达。

---

## #43 A5 撤了领域实现，没撤点位表：20 条内置命令"申报了、路由得到、执行必失败"，随包插件 compact 四条全踩在上面

**状态**：**已收口（2026-10-31）**。片 1（桌面侧）+ 片 2 / 片 3 / 片 4（两侧）已修；文件与终端
两族在真机上**已经能打通**（`local.*` / `ssh.*` 各 10 条、两侧对称、租约全部在插件侧，
核心那张 `_workspaces` 表与 `workspace/register` 协议面已随片 3 撤除）。
让名的另一半随 **Q-7 (a)** 落地（插件仓 `b21e946`）：`llm.call` / `fs.read` / `tool.call` /
`agent.compact` / `session.rename` 由 tree.agent 在 `agent_tools` 站申报并实现，
compact 四条与 sample 四个演示开关**命令名一字未改**即恢复可用。
方向已拍板走 A，见 [exec_station_contract.md](exec_station_contract.md) §7 Q-5 / Q-7
与 §8.4 落地状态。
**影响**：不是纸面漂移——`compact` 是核心内置插件条目之一（`builtin_plugins.dart:247`），
它的总结调用、必读文件读取、todo 快照三条功能**在 A5 之后就是稳定失败**。
**发现时间**：2026-10-31，做 L-25 契约登记时逐条对照命令表撞出来的。

### 现象

`station/command` 下 `llm.call` / `fs.read` / `tool.call` / `agent.compact` 这类命令，
回包固定是：

```
命令 llm.call 已不在核心平台面（A5 起由 local_executor / ssh_executor / tree.agent 等插件自建执行站承接）
```

压缩插件因此每次都记一条「插件未接管（回 null），回退内置 compact」——
即 **#31 / #27 当年调前缀缓存那套流程现在整段跑不到**。

### 根因（三步，全静态可证，没有侥幸分支）

1. `258a28c refactor(core)!: 卸载领域实现` 删掉核心 52 个领域文件后，
   `ExecuteStationMounts._handle` 只处理 `plugin.*` 与 `station.*` 两族，
   其余一律回上面那句（`execute_mounts.dart:115-119`）。
2. 但**点位申报表没跟着收**：`StationPoints.executes` 仍申报 `fs.*`(7) / `terminal.*`(4) /
   `agent.*`(3) / `llm.*`(1) / `tool.*`(2) / `session.*`(1) / `ssh.*`(1) / `usage.*`(1)
   共 **20 条**（`station_points.dart:232,269,287,300,315,326,338,415`）。
3. `_handleStationCommand` 的查表是**内置点位优先**（`plugin_bus.dart:5101`），
   这 20 条永远命中内置点位 ⇒ 落到第 1 步那个死挂载位置。而插件也**不能认领**它们：
   `_checkExecuteCommands` 见到 `StationPoints.allCommands` 里的名字直接拒
   （`plugin_bus.dart:4281-4282`「是核心内置命令，插件不得自建同名命令」）。

调用方一侧在 A5 时只改了一半：`tree.agent` 的工作空间工具确实换成了本机执行器申报的
`file.*` / `exec.command`（`station_workspace_io.dart:46-108`），
所以文件读写正常；**compact 与 sample 的命令名一行没改**
（`compact_plugin.dart:62-65`、`builtin_plugins.dart:230` 的四个演示开关），
`tree.agent` 里还留着一个发 `ssh.reconnect` 的 `reconnectSsh()`（`agent_runtime.dart:458-465`，
今天没有调用方——UI 的重连按钮走 REST 委派）和一段给 `fs.*` / `terminal.exec`
继续注入 `lease_id` 的分支（`agent_runtime.dart:793-796`）。

### 为什么门禁没兜住

- 插件侧 `--selftest` 都是**进程内直接调实现**（`local_executor_plugin.dart:266-336`
  就是 `executor.execute('fs.write', …)`），不经核心路由，所以旧名字在自检里照样绿；
- `plugin_station_test.dart` 这类用例是**测试进程自己 `station.mount` 一个假执行器**
  （`test/plugin_station_test.dart:578-596`），钉的是站点层的白名单与隔离语义，
  不经过 `ExecuteStationMounts`，测不到"生产里没人挂这条命令"；
- 全仓没有一条用例断言「点位表申报的每个命令，在真实接线下都有一个能跑的挂载位置」。
  这正是 L-25 §5 要补的第一条门禁断言。

### 待定方向（Q-5，两条都能收口，差别在改谁）

- **A（推荐）删点位 + 让名**：领域族从 `StationPoints.executes` 摘掉，内置名拦截随之失去对象，
  族名由真正实现了它们的插件认领（`llm.*` / `tool.*` / `agent.*` / `session.rename` ⇒ tree.agent，
  `fs.*` / `terminal.*` ⇒ local_executor）。compact 的四个名字**零改动**即复活。
  代价：已落盘的内置执行站实例仍带旧白名单，要做一次「点位表是唯一来源」的对账。
- **B 保表 + 改调用方**：20 条继续躺着，compact / sample / tree.agent 全部改用插件自建站的名字，
  文档与提示语写清"这些名字必失败"。改动最小，但功能缺口留着，`/api/meta` 会继续对外申报一批点不动的命令。

### 片 1 收口记录（2026-10-31，桌面仓）

拍板走 A，并且**不再保留 `fs.*` / `terminal.*` 这两个旧名**（用户追加的两条统一决定，
见 [exec_station_contract.md](exec_station_contract.md) §8）：本机侧命令名统一成
`local.file.*` / `local.exec.command`，与 `ssh.*` 对称，限定词直接取 `StationModeKey` 的
两个值。所以 A 的「compact 四个名字零改动即复活」这句**不成立了**——那四个名字同样要让给
真正的实现方，compact 换口在片 4。

桌面侧做了五件事：

1. `StationPoints.executes` 删掉八族（内置点位 36 → 28，执行站命令 29 → 9），
   `StationHubIds` 的八个常量随之删除、id 进 `retiredExecutePoints`（`retired` 并集）；
2. `_checkExecuteCommands` 撤 `tool.` / `agent.` 前缀禁令（`plugin.` / `station.` 保留）
   ——不撤，tree.agent 就认不进它本来就是唯一实现方的那几族；
3. `StationHub.load` 补落盘对账：**内置实例的 id 不在点位表里 ⇒ 读侧丢掉、写回一次**。
   不丢的话它会以 `commands: []` 的空壳继续进 `station.list` 与面板，看上去"这个内置站
   还在、只是没命令"——正是本条 issue 前半段那种"表与实现各说各话"的下一版；
4. 补上那条本该存在的门禁（两处）：`station_points_test` 要求表里每条命令都被
   `ExecuteStationMounts.handles` 认下（`implementedPrefixes` 成为"核心实现到哪一族"的
   唯一出处），`plugin_hot_restart_station_test` 按**全表**核对挂载位置；
5. 口径同步：`plugin-development.md` §3.1（点位表 + 顶注）/ §4（执行类命令的闸门挪到
   执行器那一侧）/ §5.6（`station/call` + `system.execute.tool` 的错误示例）/ §6.1
   （两类命令分开读）/ §11，以及 `agent_pluginization.md` 那句"A5 删除"的过渡期说明。

**没做**（片 1 时点）：`workspace/register` 与核心租约簿记仍在（片 3，协议破坏性
改动，必须整片落）；`builtin_plugins.dart:230` 示例插件描述里的四个演示开关仍写旧名
（随片 2 一起改，改早了会与还没动的插件产物更不符）。
→ **两项都已收口**：前者随片 3（桌面 + 插件仓 `2f30c5e`，2026-10-31）撤除，
后者随片 4 改掉。见下「片 3 收口记录」。

### 片 2 / 片 4 收口记录（2026-10-31，插件仓 `fb496e0` + `7313ae7`）

- **片 2**：`local_executor` 认领 `local.lease.register` + `local.file.*`（8 条）+
  `local.exec.command`，与 `ssh_executor` 的 `ssh.*` 逐字对称；`fs.*` 那 8 个假别名分支删除。
  同时补齐 §8.2 四条能力差、把 §8.3 的两条落到**两侧**（`root` 只来自租约表；登记方比对
  `meta.source_plugin_id` ⇒ `lease_denied`）。
- **片 4**：tree.agent 的映射表换成「前缀 `local.` 换 `ssh.`」一条规则；本机租约改走
  `local.lease.register`（不再向核心 notify `workspace/register`），`local_lease_unknown`
  与 `ssh_lease_unknown` 共用「重登记 + 只重试一次」；SSH 参数不再带 `root`；
  `reconnectSsh` 那条**活着但无挂载**的命令改走「丢缓存 + 重新 `ssh.lease.register`」
  （它经 `delegate.dart` 的 `POST /api/agents/{id}/ssh/reconnect` 被 UI 用着，不是死代码）。
  桌面侧同步：`nonProtocolPluginMethodLiterals` 六个命令名字面量改登记 `local.*`
  （否则门禁的"死条目"断言会红），`builtin_plugins.dart` 的示例文案不再承诺那四条
  演示命令跑得通。

### 片 3 收口记录（2026-10-31，桌面仓 + 插件仓 `2f30c5e`）

- 桌面侧：`plugin_bus.dart` 的 `_workspaces` 表、`_workspaceKey`、`_handleWorkspaceRegister`、
  `_handleStationCommand` 里的 `root` 注入与「租约命令直送」分支、`_releasePluginExecutors`
  里的清租约全部删除；一条命令的执行路径只剩「按 command 找站点 → 交给执行器」。
- 协议面：`PluginRpcMethods.workspaceRegister` 移出 `pluginToCoreNotifications`，改名为
  `retiredWorkspaceRegister` 的**墓碑常量**——只为认出旧产物并在通知入口记一条日志后丢弃
  （不静默、不降级成 `plugin_event`）。门禁两处增量断言同步：热重启基线 +2
  （`suspend` / `api/delegate`）、片 A 基线上**只增** `api/delegate`。
- 插件侧：骨架 `_kit/plugin_kit.dart` 的 `M` 表删掉同名常量（否则「骨架方法名逐个已登记」
  那条门禁会反向报）。
- 保留的那一半：`sanitizeStationArguments` 仍丢弃调用方自带的 `root` / `workspace_root`
  ——核心不再注入 `root` 之后，这是不变量「root 只来自租约表」在核心侧的唯一落点。
- 发版约束：两仓必须同发版。旧产物（`tree.agent` < 片 4）会发一条被丢弃的
  `workspace/register`；旧 `file.*` 从片 1 起就已不可用。

### Q-7 (a) 收口记录（2026-10-31，插件仓 `b21e946`）

compact 四条（`llm.call` / `fs.read` / `tool.call` / `agent.compact`）与 sample 四个演示开关
（另加 `session.rename`）**都有承接方了**：tree.agent 在 `agent_tools` 站申报
`kAgentHostCommands` 五条并逐条实现（落点与口径见 [exec_station_contract.md](exec_station_contract.md) §8.4
「Q-7 (a) 已合」）。**调用方零改动**——命令按 `command` 名字全局路由，让名后的名字
一旦被插件申报就通；`fs.read` 因此也不需要 compact 去抄第三份"agent → 工作空间目录"解析。
核心侧配套一处：`StationReply.failedWith` + `_forwardStationCommand` 的 `failedWith`
让插件回 `{error, payload}` 时载荷不被丢弃（`llm.call` 解析失败时的模型正文，本条 issue
最初的触发点 known-issues #31 就靠它）。

**片 5 也已落地**（2026-10-31，桌面仓 `8876254` + 插件仓 `f578894`）：`code` 八环链路、
`tree_protocol` 码表、§5 门禁五条断言全绿，租约旧名归并为 `lease_unknown`，
见 [exec_station_contract.md](exec_station_contract.md) §8.4「片 5 已合」。

## #44 工作空间有两条写入口（REST `/api/files` 与执行站租约），"同一文件只有一个写者"不成立

**状态**：**已登记（2026-11-01），未处理**。D-5 只裁定了应用元数据（`agents.yaml` +
会话历史）的接管范围，工作空间不在接管范围；本条记录它残留的**双写面**。
**影响**：同一路径可被 agent 工具轮与前端文件面板同时写，没有共享锁或租约，
存在"后写覆盖"与编辑器缓冲区不一致的风险（本机与 SSH 两侧同构）。
**发现时间**：2026-11-01，解释 D-5「工作空间不接管」时核对读写归属撞出来的。

### 现象

- agent 侧：`_workspaceDirOf` 解析 agent → 工作空间目录，`workspaceIoFor` 登记租约
  （`local.lease.register` / `ssh.lease.register`），随后所有 `local.file.*` /
  `ssh.file.*` 都在租约内由执行器插件读写（`plugins/tree.agent/lib/src/runtime/agent_runtime.dart:197-201`、`:921`）。
- 前端侧：文件面板的浏览 / 编辑 / 保存 / git 操作直接走核心 REST `/api/files`
  （路由常量在 `packages/tree_protocol/lib/src/api_paths.dart`，调用在 `lib/io/api_service.dart`）。
- 两条路**不共享租约表**：核心侧不知道工作空间正被哪条租约持有，执行站也不看 REST 的写。

### 根因

插件化把 agent 侧 I/O 搬到执行站（片 1~5 已完成，租约归执行器插件），但 REST 文件面
留在核心侧直连读写。`ExecuteStationMounts` 只证明"发起者是谁的快照"
（`packages/tree_core/lib/src/plugin/execute_mounts.dart:113-122`），不校验工作空间的归属或占用，
所以两侧都能落盘。这不是"接管"能解决的——工作空间本来不归应用管（见 #39 / D-5），
缺的是**单一写者**的约束。

### 修复方向（两条，建议 A）

- **A（推荐）REST 文件面改为委派执行站**：`/api/files` 的读写按目标 agent 的 mode 转成
  `local.file.*` / `ssh.file.*`（与 [exec_station_contract.md](exec_station_contract.md) §4 的
  委派同一条路）⇒ 全仓对工作空间只剩执行站一个写者，租约天然互斥；SSH 侧同构问题一并解决。
  代价：REST 面从"直连读写"变成"中转 + 需要 agent 上下文"，无 agent 的纯本地路径要定义归属。
- **B 保留直连、加同路径写锁**：核心与执行站共享一张「路径 → 租约/锁」表。代价是跨进程锁
  要落盘，还要处理插件重启后的陈旧锁——比 A 复杂，且与 Q-2「租约归插件」的方向相反。

### 收口时的验证

1. 新增用例：同一路径并发写（执行站命令 + REST 写），后者必须被拒或显式提示，不得静默覆盖；
2. 真机：编辑器打开某文件 → agent 改同一文件 → UI 能感知并提示，不出现"保存即覆盖"；
3. 门禁：核心侧除读取 agent 元数据外，不再有直接写工作空间的 `File(...)` 路径。

---

## #45 docnorm 复用识别暂不做向量化：跨包语义重复会漏报

**状态**：未处理（2026-11-08 拍板：P4 先不上，记录于此）
**影响**：`reuse` 类建议召回率有上限；只漏报，不产生错误建议，不阻塞门禁。

### 现象

docnorm 的 `reuse` 建议目前只做**符号级候选 + LLM 核实**（同名/同签名/高相似声明）。
跨包"不同名但同语义"的重复实现——复制粘贴后改名、同一算法多份实现、同一协议多种封装——
不会被召回，也不会进 `suggestions`。

### 根因

向量化召回需要 embedding 模型与向量索引；本期 P4 明确不上（[doc-normalization-recon.md](doc-normalization-recon.md) D8/P4）。
模型池本期方案已定新增 `kind: embedding`（D33；实现属车道 J / MP-5），但复用向量层排在 DN-10 检索之后，尚无 golden 样例与阈值。

### 后续方向（不在本期）

1. embedding 与 `graph_vectors` 就绪后，在 `reuse` 前加一层**向量召回**（函数/类级签名 + 注释做 embedding）；
2. 与检索共用同一个 embeddings 开关（P3/P4 同一开关），不另造模型配置；
3. 用一组已知重复样例测召回（至少覆盖：改名复制、同算法不同语言、同协议多实现），再决定是否开默认。

### 关联

- [doc-normalization-recon.md](doc-normalization-recon.md) D8 / P4 / P8 / D33
- 建议 schema 与执行链：同文档 §4.4

---

## #46 插件开发文档写“执行站不可自建”，与核心实现和内置插件实践相反

**状态**：**已修复（2026-11-08，文档修正：`docs/plugin-development.md` §2.2 / §3.3）**
**影响**：按文档写插件的人会误以为不能自建执行站；`tree.storage` 这类“命令族型”插件会被判成不可实现。

### 现象

- §3.3 的 `station/register` 示例注释写 `broadcast | relay | collect（execute 不可自建）`；
- §2.2 的 `station/register` 参数表没有 `commands` 字段；
- 但 `local_executor` 实际以 `kind: "execute"` + `commands: kExecutorCommands` 注册成功
  （`plugins/local_executor/local_executor_plugin.dart:47-66`）。

### 根因

- 早期 M9 设计确实规定“执行站不可自建”（`docs/archive/m9-plan.md:178`、`:437`）；
- A5 / known-issues #43 把 20 条领域命令让给插件自建执行站，核心实现已支持 execute 注册
  （`packages/tree_core/lib/src/plugin/plugin_bus.dart:4163-4190`），但插件开发文档的示例与参数表没同步。

### 修复

1. §2.2 参数表补 `commands?`，注明 `execute` 必须带非空列表；
2. §3.3 示例注释改为允许 `execute`；
3. “三条硬规矩”改为“四条”，补执行站 `commands` 校验（非空、≤32、命名合法、不得占用核心内置命令与
   `plugin.` / `station.` 前缀、不得被别的执行站占用）；
4. 补一段“执行站与可订阅站点不同”：`shared` / `allowed_plugins` 只作用于广播 / 中转 / 收集，
   命令调用方由执行站在 `station/command` 入口按 `meta.source_plugin_id` 自查。

### 验证

- 对照实现：`plugin_bus.dart:4163-4190`、`local_executor_plugin.dart:47-66`；
- 文档契约门禁 `docs_contract_test` 7/7 通过。

### 遗留

- `docs/archive/m9-plan.md` 是历史文档，**不改写**；与现行文档冲突时以现行文档为准。

## #47 长会话首屏把整份显示行装进槽位表 ⇒ 贴底顺序布局几千条真消息，打开即 AppHang

**状态**：**已修复（2026-11-10：首屏只热末尾一段 + 淘汰恢复 + 队友窗口定位改 `at=`）**
**影响**：会话越长越必然触发（现场 7,578 条）。打开该会话的主线程被占住几十秒，Windows 判
`AppHangB1` 直接把 `tree_ui.exe` 关掉；核心侧表现为心跳连续丢失 → 插件 `ready → stopped → failed`。

### 现象（现场）

- 2026-11-10 21:20:53 三条 UI 连接绑定 `tree.ui.default`（1.0.6，窗口 w2）；21:21:21
  核心记「心跳丢失（连续 5 次）」+ 插件生命周期 `ready → stopped → failed`。
- Windows 事件日志同一时刻 `Application Hang`（ID 1002）：`tree_ui.exe 1.0.6.1 停止与 Windows 交互并已关闭`，
  WER `AppHangB1`（`P1: tree_ui.exe`）。⇒ **是挂死被关，不是 Dart 异常**（插件 stderr 里没有任何栈）。
- 数据：`data/agt_1790845986535_e7df51_3/ses_1790927742041_b5d93d_72`（契门）迁移前
  `messages.jsonl` 41 MB / **7,578 行**，`conversation.semdb` 50 MB；显示行合计仅 **6.38 MB**
  （平均 0.9 KB/条，最大 23.3 KB）——列表数据本身不大，问题在**布局**。

### 根因

1. **F3（2026-11-02）把首屏改成"整段显示行一次拉满（limit=9999）"**（
   `conversation-sembast-and-collapse-recon.md` §3.1.4 / Q3）。槽位表于是**全是真消息**。
2. **`RenderSliverList` 首次布局只能从下标 0 逐条往后布局**（第一次没有已布局子项，落点再深也得
   顺着累加实测高度）。首帧贴底（`_BottomAnchorScrollPosition.firstFrameBottom`）的目标是
   `maxScrollExtent ≈ 7500 × 平均高`，于是 7,578 条消息在**同一帧**里全部建出来（每条还要
   Markdown / 工具卡 / 折叠组现算）⇒ 主线程几十秒无响应。
3. 淘汰被 F3 同时关掉（`_evictFarSlots` 在 `total ≤ kDisplayCacheLimit` 时直接返回），所以
   "滑到哪补哪"的真消息也永远不会退回 88px 占位槽，同一条路径继续变慢。

### 证据（flutter test 内的实测基准，同一份 7,578 槽位表）

| 槽位表形态 | `pumpWidget` 首帧 |
| --- | --- |
| 7,578 条**真消息** | **98,794 ms** |
| 末尾 200 条真 + 其余 88px 占位 | 3,891 ms |
| 全部 88px 占位 | 3,519 ms |

⇒ 真消息数量是唯一的量级来源；占位槽那条路径就是修复前的既有形态（快两个数量级）。

### 修复

1. `kInitialDisplayRows = 200`（`ui/services/message_window.dart`）：首屏只拉末尾常量级一段；
   `ApiService.getConversationDisplayRows` 的补拉循环同样以它为预算（核心回不满一页时仍用
   `before=<最旧 id>` 补到 200）。
2. `_evictFarSlots` 恢复**始终淘汰**（删掉"`total ≤ 9999` 就不淘汰"的早退与 `cachedTail` 保留段，
   `kDisplayCacheLimit` 一并删除）：长会话里滑旧内容补进来的真消息，离视口远了就换回 88px 占位，
   任何一次"跳到远处"都只过轻量格子。
3. 队友进度窗口（`teammates_window_page.dart`）同一口径：默认只拉末尾一段；带
   `scrollToMessageId` 时改拉**含该条的那一段**（`at=`），老提问仍能跳过去。

### 验证

- 新增/改写的钉子：`test/conversation_history_api_test.dart`（首屏 `limit=200`、补拉预算、超长会话
  `hasMore`）、`test/message_panel_window_work_test.dart`（首屏 200 / 滑到中段补页 / 淘汰生效；
  A3、漂移、空页三条老钉子照旧）。
- `flutter analyze lib`：No issues found；`flutter test`（UI 插件全量）见 work-log。
- `test/tool_row_detail_test.dart` 的 `TabBar` 源钉被 `_buildViewerTabBar` 方法名误判，
  已改为只钉 Material `TabBar` 组件（插件仓 `31940f8`）。

### 遗留

1. 更彻底的做法是把消息列表改成 `reverse: true`（底部 = offset 0，贴底零遍历），但要重构
   下标/滑块/折叠/定位的整套坐标系，本轮不做；
2. 占位槽 88px 是估算值，滑块拖到未加载段时的落点仍靠 `MessageSeekCorrection` 收口（既有口径）。

## #48 自建执行站重启后命令表为空 ⇒ `agent.worker.run` 等插件命令被判“未知命令”

**状态**：**已修复（2026-11-13：命令表落盘 + 重启恢复 + 重注册刷新）**
**影响**：任何“插件自建执行站”的能力都会在核心重启后失效，最典型的是产线打包 /
执行（`tree.production.line` → `tree.agent` 的 `agent.worker.run`）：任务一打包就
`blocked`，运行台账写「未知命令 agent.worker.run（可用命令：plugin.* / station.*）」。
新建的核心进程第一次启动时命令表是好的，**只要重启过就坏**。

### 现象

- 运行中的 `plugin.tree.agent.execute.agent_tools` 站点存在，但
  `GET /api/plugin/stations/...` 的 `commands` 为空、`mounts` 为空；
- `config/stations.yaml` 里该站点没有 `commands` 字段，`readme` 还是旧版本文案；
- tree.agent 的启动日志显示“领域工具执行站：plugin.tree.agent.execute.agent_tools”
  （注册成功），但命令一条都路由不到。

### 根因

1. **自建执行站的命令表不落盘**：`ExecuteStation` 没有覆盖 `extraJson`，而内置点位的
   命令可以靠 `StationPoints` 现算，自建站没有点位表可回落。核心重启从
   `stations.yaml` 恢复时 `commands` 只能拿到空表（`StationInstance.tryParse` 当时
   一律 `StationPoints.byId(id)?.commands`）。
2. **同名重注册不刷新**：`station/register` 命中已存在站点时直接返回旧实例，不再读
   本次的 `readme` / `commands`，也不重新挂执行器。插件重启后虽然“注册成功”，拿回
   的仍是那份空表旧站；挂载又是运行期态，重启必然丢。

### 修复

1. `ExecuteStation.extraJson()`：**自建站**把 `commands` 写进 `stations.yaml`（内置点位
   继续不写，由点位表现算）；
2. `StationInstance.tryParse`：自建执行站从盘上恢复 `commands`；
3. `station/register` 幂等分支：自建执行站以本次声明**刷新命令表 + 重挂执行器 +
   落盘**（老插件不带 `commands` 则保持原状）；
4. 新增 `ExecuteStation.replaceCommands`（摘掉新表里没有的挂载）与
   `PluginBus._executeCommandTaken`（新建 / 重注册共用“命令已被占用”校验）；
5. 重注册刷新还暴露了一个被掩盖的老问题：产线自建执行站声明了 **35 条**命令，
   而当年的上限是 32 条（新建路径本来就会拒，只是幂等分支一直没走到校验）。
   上限提到 **64 条**（`_maxSelfBuiltExecuteCommands`），仍是有界值。

### 验证

- `plugin_station_test.dart`：自建站命令表跨重启恢复；旧文件空表可被刷新并再次落盘；
  内置站命令表不落盘；
- `plugin_request_test.dart`：同名重注册后 `commands` 刷新、执行器重新挂到建站插件；
  35 条命令可注册、65 条被拒；
- `plugin_station_builtin_test.dart` / `station_points_test.dart` 回归全绿（共 52 条）；
- `dart analyze` 0；新 `tree_core.exe` 已编译到 `dist/`。

### 遗留

- 旧 `stations.yaml` 不需要手工删：新核心启动后插件会用同名注册自动补齐并写回；
- 若插件长期不重启（不重注册），旧文件恢复出的命令表仍为空——这是运行期挂载缺失的
  既有边界，命令会以“暂无挂载位置 / 未知命令”显式失败，不会静默成功。

## #49 UI 站点订阅先于 `ui.hello` 发出 ⇒ agent 对话收不到任何实时帧

**状态**：**已修复（2026-11-13：UI 侧顺序修正 `42416e9`；同日协议 1.1 根治）**
**影响**：界面发消息后“完全没反应”——后端 LLM 与工具照常执行，但 `msg_chunk` /
`msg_start` / `msg_end` / `tool_start` / `tool_end` / `agent_status` 一条都到不了；
输入按钮不切成“停止”、agent 状态恒为 idle；切到对应 agent 只能看到 REST 快照
（历史消息），之后仍然没有实时增量。

### 现象

- `GET /api/plugin/stations/plugin.tree.agent.broadcast.events` 与
  `.../system.broadcast.plugin.state` 均为 `subscriber_count = 0`、`subscriptions = []`；
- 站点公告板（`board_latest`）里 `msg_chunk` / `agent_status` 一直在产出，说明插件侧
  与核心桥接正常，缺的是 UI 这一侧的订阅；
- 造一条独立 WS 连接复现：先发 `station/subscribe` 再发 `ui.hello`，核心回
  `{"type":"error","data":{"error":"连接尚未完成 ui.hello，不能订阅站点…"}}`；
  先 `ui.hello` 再订阅则立即收到 `station_delivery`（`state=reset`）。

### 根因

1. `WebSocketService.connect()` 的顺序是「乐观置已连接 → `onConnectionChange(true)`
   → 起心跳 → `_sendHello()`」；
2. `StationClient` 把订阅挂在 `onConnectionChange`：回调当拍就发 `station/subscribe`，
   于是订阅帧永远排在 `ui.hello` 前面；
3. 核心 `StationWsBridge._handleSubscribe` 用 `ui.hello` 建立的 bond 判定归属，
   未绑定即拒收（回 `error` 帧），且不登记任何订阅；
4. `StationClient.handleFrame` 只认 `station_delivery`，其余帧（含这条 error）
   一律静默丢弃；`_stations` 已记下站点 id，除断线重连外不会再次订阅 ⇒
   **整条 UI 生命周期的站点订阅都是 0**。

### 修复

- `websocket_service.dart`：把 `_sendHello()` 提到 `onConnectionChange?.call(true)` 之前
  （身份先于一切业务帧；两者都写同一个 sink，线上顺序确定）；
- `station_client.dart`：`error` 帧留一条 `debugPrint`，同类拒收不再无声。

### 验证

- UI 插件 `flutter analyze lib` 0；全量 `flutter test` **982/982**；
- 真核心 WS 实测：hello 在前时订阅立刻收到 `station_delivery(reset)`；
- 提交：插件仓 `42416e9`。

### 根治（协议 1.1）

只在客户端修顺序仍然把契约正确性押在“每个客户端都记得先发 hello”上，因此同日把顺序依赖
从协议里删掉（方案与兼容矩阵见
[ui-station-identity-root-fix.md](pluginization/ui-station-identity-root-fix.md)）：

- 核心 `StationWsBridge`：身份前到达的 `station/*` 请求进入连接级挂起队列
  （默认 64 条 / 10s），`ui.hello` 成功后按到达顺序补放；超时 / 溢出逐条回
  `station_ack(ok:false, code: identity_required | identity_queue_overflow)`；
- 新增下行 `station_ack`（每条站点请求恰好一条回执，成功也回）与 9 个稳定错误码；
- UI `StationClient`：按 `error code` 决策 `1/2/4/8/16s` 退避重订（≤5 次），
  `station_not_found` / 插件热重启（`closed`）后可自动恢复并清横幅；
- `ui_contract` 1.0 → **1.1**（协议包 / UI 自持契约 / 黑盒套件 / `plugin-development` §7.2 同步）。

**效果**：即使客户端仍把订阅发在 hello 之前，新核心也会补放（旧 UI 单独升级核心即恢复）；
站点请求失败不再静默——有回执、有稳定码、有重试。

### 遗留

- 生效需要重建 UI 插件并热装（协议侧改动随新核心即可救回旧 UI）；

## #50 插件进程只继承 core 启动时的环境，系统环境变量改了也不会刷新（agent 的 shell 丢 PATH）

**状态**：已修复（2026-11-13，核心侧）。

### 现象

用户（2026-11-13）：「能不能主动刷新环境变量（启动时一次，然后增加一个核心的执行站，
插件需要时可调用）」。背景是同类现场反复出现：在系统里装完新工具 / 改完 PATH 后，
Tree 的 agent shell 里 `gh` 之类仍然找不到；只有整套重启才可能恢复，而重启后也未必
拿得到（取决于启动方当时的环境）。

### 根因

按登录口径重建环境（#18 的修复，`tree_local_exec/windows_environment.dart`）只接线在
**核心自己的 `LocalWorkspaceIO`** 上；A5 把本地执行下沉成 `local_executor` 插件之后，
核心不再实例化它，而插件侧的 `executor.dart` 直接用 `Process.start` **继承插件进程环境**：

1. `PluginHost.start` 只传 `config.env`（`includeParentEnvironment` 默认 true）⇒ 插件
   拿到的是 **core 进程的环境**，也就是"启动 core 的那个人当时的环境"；
2. `UiHost.start` 同理（只额外注入 `TREE_CORE_URL/TOKEN/DATA_ROOT`）；
3. `cachedLoginEnvironment` 一旦算过就永远是同一份，**没有任何刷新入口**——就算核心
   想重读，也没有一条插件够得着的通路。

于是「用户后来改的系统环境变量」与「Tree 里 agent 看到的环境」之间没有任何刷新时机。

### 修复

- `tree_local_exec`：缓存从「结果表」改成「Future」——启动预热与首批插件进程并发取
  也只读一次注册表；新增 `refreshLoginEnvironment`（强制重读并替换缓存）、
  `loginEnvironmentSnapshot` / `loginEnvironmentRefreshedAt`（同步快照与时间戳，
  供「刷新前后差异」比较）。
- 核心启动：握手后的外设预热里新增「环境变量」任务，**主动重读一次**并记日志
  （`${env.length} 项 / PATH 段数`，不打印值）。
- 进程口径：`PluginHost.start` / `UiHost.start` 在 `Process.start` 时把
  `cachedLoginEnvironment()` 与 `config.env`（以及 UI 的 `TREE_*`）合并后显式传入
  ⇒ 插件与界面进程从第一刻起就拿登录口径的环境。
- 执行站新增环境族 `system.execute.env`（别名 `env`）：
  - `env.get`：读当前环境（可带 `names` 过滤，缺失的名字进 `missing`）；
  - `env.refresh`：重读注册表并回 `{changed, added, removed, baseline, refreshed_at}`，
    `include_env: true` 才带整份环境；
  - **不要求 team**：环境是整机一份，没有 team 归属可证明（与 `plugin.*` /
    `station.*` 的归属闸门刻意不同）；`env.` 同时列为自建执行站的保留前缀。
- 文档：`plugin-development.md` §3.1 / §6.1 / §6.2、`exec_station_contract.md`、
  `architecture.md` 的点位计数同步（29 = 广播 10 + 执行 3 + 中转 12 + 收集 4）。

### 验证

- `tree_local_exec`：`windows_environment_test` 17/17（新增缓存 Future 只读一次、
  refresh 重算并推进时间戳）；
- `tree_core`：`exec_station_env_test`（新增）、`station_points_test`、
  `plugin_station_builtin_test`、`plugin_hot_apply_test`、`plugin_station_query_test`
  全绿；`dart analyze` 0；
- `tree_core_cli`：`dart analyze` 0。

### 遗留

- 插件进程**已在运行**时无法改写自身环境（OS 层面不可变）：`env.refresh` 刷新的是
  核心的缓存，运行中的插件要享受新值，必须自己在起子进程时把 `env.get` 的结果传下去
  （`local_executor` 目前是继承启动时那份，**尚未**接入这一步）；
- 登录口径重建只在 Windows 生效；POSIX 仍按继承值（与 `#17` 的登录外壳是两套语义）。


## #51 产线附件首版只存不读：PDF/Office/非视觉图片不进入模型上下文

**状态**：**设计性限制（非缺陷）**（2026-11-14，用户拍板「首版允许只存」）。

### 现象

产线任务可以上传设计稿、文档、图片，附件落在工作空间
`.input/production_lines/<line>/tasks/<task>/attachments/`。首版只保证：

- 文本 / 代码 / Markdown 附件可被打包模型用 `read` 读取；
- 图片附件在角色模型支持视觉时进入多模态，否则只作人工参考；
- PDF / Office / 其它二进制只落盘与预览，不抽取正文，也不伪造描述。

### 影响

模型看不到 PDF/Office 正文，也看不到非视觉模型下的图片像素；任务仍可执行，但附件只是
「人可读、模型未必可读」的输入。UI 必须在附件卡与提示词里明确标注，不能让人误以为模型已经读过。

### 为什么

首版优先把「任务输入 → 派发 → 打包/执行」闭环跑通；PDF/Office 正文抽取与 OCR 会引入
新的解析依赖与失败面，不在附件切片里混做。

### 后续

单独立项（建议 PC-10）：PDF 文本抽取、docx/xlsx 文本抽取、非视觉模型 OCR/摘要；
届时只改附件读取层与提示词组装，任务协议与 `attachments` 元数据不变。

### 临时替代

把关键内容转成 Markdown/txt 附件，或用 `references` 指向工作空间里的文本文件。

## #52 生产线 Task 1~11 收口前的三条旧口径问题：selftest 红 / `graph_version` 不看内容 hash / 附件只登记元数据

**状态**：**全部已修复 / 已实现（2026-11-14）**。

### 现象

1. 插件 `--selftest` 有失败用例、退出码非 0（Task 11 收口前）。
2. `line.ready` 的 `graph_version` 只随就绪指纹 / HEAD 变化；文档经归一化重新写入但未提交 git 时，
   旧就绪快照不会 `stale`，可能带着旧文档图开任务。
3. Task 6 的附件只把名称 / 大小等元数据登记进 `task.yaml`，文件没有落到产线自己的 `.input`；
   打包与执行无法稳定读取，重启或上游清理后引用失真。

### 根因

1. 自检场景仍按旧口径断言（就绪指纹、附件仅有元数据），新链路（结构 / 就绪门、附件落盘）加入后
   预期未同步，导致 selftest 红。
2. `graph_version` 只取就绪指纹，不含归一化文档内容；git 工作区改动不产生 HEAD 变化。
3. 附件切片首版只有元数据登记，没有复制与哈希步骤。

### 修复 / 实现

1. 自检用例与当前实现对齐（结构 / 就绪门 + 附件场景），恢复全绿。
2. `normalizationVersionOf`（`plugins/tree.production.line/lib/src/normalization.dart`）把归一化的
   `runId:state:<docHash>` 并入 `graph_version`；`docHash` 是文档 `path + sha256` 的稳定聚合
   （`_docContentHash`），文档被改而 git 未提交时同样 `stale`（`readiness_service.dart` LG-07）。
3. 新增 `ProductionAttachmentService`（`plugins/tree.production.line/lib/src/attachment_service.dart`）：
   工作空间相对路径校验 → 复制到 `.input/production_lines/<line>/tasks/<task>/attachments/` →
   登记 `path / sha256 / size / type / kind / name / added_at / readable`；同 `sha256` 去重并标
   `deduplicated`；`task.yaml` 仍只登记元数据、不写附件内容。

### 验证

- `tree.production.line`：`dart analyze` 0、`dart test` **307+** 全绿、`--selftest` **123/0**；
- `tree.ui.default`：`flutter analyze` 0、`flutter test` **~1011**；
- `docs_contract` **7/7**。

### 遗留

- 真模型 E2E 仍需有模型池 / 密钥的环境（见 #53）。

## #53 生产线真模型 E2E 需要模型池配置：确定性 E2E 只用假模型

**状态**：**已知限制（非缺陷，2026-11-14）**。

### 现象

`AG-11` / `TC-PL-C15` 要求「真模型一次性跑通准备 → 打包 → 执行 → 决策 → ask/answer → done」。
本机没有可用模型池 / 密钥时，该门无法执行，只能跑确定性 E2E。

### 影响

真模型 E2E 是产品验收的最后一项证据；未执行前，模型侧的提示词、上下文预算与视觉通道只由
假模型 + 单测覆盖，不能宣称端到端已真机验证。

### 为什么

真模型调用需要外部端点与密钥，不能进 CI，也不应把凭据写进仓库；确定性 E2E 用假模型可以
稳定覆盖全链路与异常五路径（依赖未完成、写域越界、门控失败、预算到顶、崩溃恢复）。

### 替代 / 证据

- 确定性 E2E 已覆盖全链路与异常五路径（`tree.production.line` 单测 + 自检 123/0）；
- 真模型前置条件与证据留存（截图 / 台账 / `gate.json`）见
  `plugins/tree.production.line/tool/e2e_real_model.md`。

### 后续

在有模型池 / 密钥的环境执行一次 AG-11 / TC-PL-C15，留存截图与台账，然后把本条目降级为历史记录。

---

## #54 插件化后系统提示词的三个 provider 无生产接线（Spec 索引 / 已选全文 / 工作空间提示词文件）

**状态**：**已修复**（2026-11-29）：三个 provider 全部接线，且 Spec 两段带**工具策略闸门**——agent 的工具表里没有 `spec` 就不注入（用户 2026-11-29：「90% 情况我都不给 agent spec」；给它索引等于诱导它去调一个调不了的工具）。

**已修部分（2026-11-29）**：`AgentRuntime` 构造器里 `systemPromptFileProvider = (agent) => promptStore.cached(agent.id)`，`promptStatePrewarm` 追加 `await promptStore.refresh(agentId)`（读盘 + 缺失播种 + 出厂旧模板迁移）。语义：该文件进**全局基础段**，且**不承载 Spec 口径**（种子已去掉 `## Spec 维护` 与强制 `spec select`）。回归：`test/prompt_store_test.dart`（cached 契约 / 旧模板迁移 / 用户文件不动 / 种子不含 spec）。

### 现象

`tree.agent` 迁移到插件后，`workspace_prompt.dart` 里的三个全局 provider 在生产代码中**没有任何赋值点**：

- `specIndexProvider`（Spec 索引）
- `selectedSpecsProvider`（本会话已选 Spec 全文）
- `systemPromptFileProvider`（工作空间 `.self/system_prompt.md` 基础段）

因此实际发给模型的系统提示词里大概率缺这三段；压缩估算走同一个
`systemPromptWithWorkspace`，也按同样的缺段口径计算。

### 根因

接线原先在核心 `server/core_server.dart`（见 `docs/known-issues.md` #28/#1 与
`agent-memory-recon.md` 的 MEM-R4 备注），迁移到插件仓时只搬了领域库与
`ConversationService.promptStatePrewarm` 钩子，**没有在 `AgentRuntime` 构造器里
重新赋值这三个 provider**，也没有把 Spec 预热 / 提示词文件预热接进
`promptStatePrewarm`。

### 证据

- `plugins/tree.agent/lib/src/agent/workspace_prompt.dart`：三个 provider 的声明与注释仍在，
  注释明确要求"接线只要一行"。
- 全仓检索 `specIndexProvider =` / `selectedSpecsProvider =` / `systemPromptFileProvider =`：
  命中仅出现在 `test/workspace_prompt_test.dart` 与 `test/spec_service_test.dart`，
  生产文件（`runtime/agent_runtime.dart`、`tree.agent_plugin.dart`）为零。
- `AgentRuntime` 构造器里目前只接了 `memorySectionProvider`（M4，`55d2c19`）；
  `promptStatePrewarm` 也只 `await refreshMemorySection(...)`。
- `SpecService` 本身已提供同步快照（`indexSnapshot` / `selectedSpecsSnapshot`）与
  `ensureSnapshots`；`SystemPromptStore.refresh` 与 `_cache` 也在，缺的只是接线。

### 影响

- Spec 体系在插件化版本中退化：模型看不到索引，"已选 Spec 全文"也不会持续注入，
  与 #1 当初修复的目标相悖（`spec select` 只剩当轮工具结果）。
- 用户在工作空间 `.self/system_prompt.md` 里写的基础段不生效。
- M4 的记忆段不受影响：它走独立的 `memorySectionProvider`，已在构造器接线并有
  `memory_prompt_pin_test` 钉子；但同一函数里的其他三段仍缺。

### 修复方向

1. 在 `AgentRuntime` 构造器补三处 provider：
   `specIndexProvider = (agent) => specService.indexSnapshot(agent.id)`；
   `selectedSpecsProvider = (agent, sessionId) => specService.selectedSpecsSnapshot(agent.id, sessionId)`；
   `systemPromptFileProvider` 需要一个按 agent 缓存的 `SystemPromptStore` 实例。
2. `conversation.promptStatePrewarm` 里先 `await specService.ensureSnapshots(agentId, sessionId)`
   与 `SystemPromptStore.refresh(agentId)`，再刷新记忆段——否则首次拼装会拿到冷串并永久钉住
   （#28 的真机事故形态）。
3. 接线后首次重建会改变 `[0] system` 字节（预期一次性代价）；已钉住会话继续逐字复用，
   需要新内容时开新会话或压缩一次。
4. 补回归：两处拼装同字节 + 冷启动预热后索引 / 全文 / 基础段都非空。

### 后续

与 M5（agent 配置页「系统提示词」tab）同批处理，或在 M5 前单独提交一个接线修复；
修复前不要宣称插件化版本的 Spec 索引已生效。

**2026-11-21 更新**：M5 已按"只编辑 `agent.system_prompt` + 只读快照查看器"落地，**未**顺手接
三处 provider——提示词 tab 的写入口不依赖它们，而快照查看器恰好会把"Spec 索引 / 已选全文 /
基础段为空"如实显示出来（段来源里缺这几段）。因此本条仍按独立修复排期，M5 不宣称已修。

---

## #55 记忆治理剩余项（M6 只修四项，以下暂缓）

**状态**：已登记、未修复（2026-11-23，M6 范围外）。

M6 已修：时间衰减改全局乘数、embedding 按模型分槽并接入检索、合并/提升刷新 `lastDecayAt`、
归档保留 `original_level`。以下仍待处理：

1. **`relevance` 固定 0.5**：管道提取、`memory in`、REST 新建都写死 0.5，四维里这一维没有区分度；
   是否按 L3 topics / 会话输入动态计算需要单独拍板。
2. **子 agent 记忆可写不注入**：`memory` 工具按 `invocation.agentId` 正常写 `memory/<sub_id>`，
   但 `AgentRuntime.refreshMemorySection` 用 `store.agent` 解析不到 `sub_…`，记忆段恒为空。
3. **管道水位在内存**：`_watermarks` 进程内保存，重启后从 0 重扫；靠 L2 合并幂等兜底，
   但会重复调用摘要 / 提取 LLM。
4. **L3 overview 向量仍是单值**：`overview.json.embedding` 不按模型分槽，切换 embedding 模型
   且摘要未变化时不会重算；L3 向量也未参与检索排序。
5. **旧记录向量没有模型 id**：历史单值 `embedding` 读入 legacy 槽（空 key），无法识别所属模型；
   首次切到当前模型时会重新生成，旧槽只保留不参与检索。
6. **向量回填无独立限流 / 进度**：每个 tick 最多补 64 条、每批 16 条，库大或切换模型后需要多个
   tick 才能补齐；`pipeline/status` 只显示上次 tick 的 `embedded` 计数，没有总量与进度。
7. **#54 三个提示词 provider 仍未接线**（Spec 索引 / 已选 Spec 全文 / 工作空间提示词文件），
   与本条独立，见上一条。


---

## #56 MCP 工具在 UI / agent 工具表里长期缺项（数据根没注入 + 20s 握手超时 + 订阅只试一次）

**状态**：**已修复**（2026-11-25；核心 `plugin_host` 注入 `TREE_DATA_ROOT`、mcp 插件 0.4.2）。

### 现象

- 右栏「MCP 配置」里 `web-search`（`npx -y mcp-remote https://search.parallel.ai/mcp`）条目一直在，
  但 UI 的 **agent 配置 → 工具** 里始终看不到 `mcp__web-search__web_search` 这类工具。
- `GET /api/mcp/services` 时快时慢，慢的时候整条请求要 20s，回包 `tools: []` 且
  `errors: {"web-search": "TimeoutException after 0:00:20.000000: Future not completed"}`。
- `mcp` 插件日志（`logs/plugins/mcp.log`）只有一句「未拿到 TREE_DATA_ROOT：config/mcp.yaml 将在
  首次 /api/mcp/services 请求时按委派信封的 data_dir 延迟加载」。

### 根因 1（核心）：`TREE_DATA_ROOT` 只注入 UI 插件，无头插件拿不到

`ui_host.dart` 注入、`plugin_host.dart` 不注入。而 `mcp` / `production.line` / `settings` /
`storage` 都读这个变量当配置根的回退。于是 mcp 插件启动时 `servers()` 为空 ⇒ 收集站只贡献
4 个元工具（`mcp` / `mcp_resources` / `mcp_prompts` / `mcp_context`），文件里的服务要等
**某条 REST 委派**把 `data_dir` 送进来才绑得上——而工具表那时早已采集过。

### 根因 2（插件）：20s 上界卡在握手分布的尾部，且失败后没人再试

实测同一台机器上 `npx -y mcp-remote <url>`：第一次 8.1s、第二次 10.3s、以核心目录为 cwd 时
13.7s（冷缓存更久），而 20s 预算还要盖住 **initialize + 三轮 */*list 分页**。超时后
`Future.timeout` 只是让调用方不再等：`_initialize()` 仍在后台跑，`client.close()` 之后抛出的是
无人接的异步异常；而错误信息里丢了子进程 stderr（真实原因全在那儿）。失败还会进 30s 退避
窗口，但**没有后台重试**——连接只由启动 / GET / `tools/call` 三处触发，用户不打开 MCP 配置页
就再没人试。

### 根因 3（插件）：收集站订阅只试一次，核心启动顺序一颠倒就整世不贡献工具

收集站 `plugin.tree.agent.collect.tools` 由 tree.agent 注册，核心启动时两个插件的就绪顺序
不固定。实测（2026-11-25 22:58 重启）mcp 比 tree.agent 早约 1 秒，订阅回「站点不存在」，
而代码只调一次 `station/subscribe`、失败仅记一行日志 ⇒ 这一世进程再也不会贡献工具：
`models-info.tool_catalog` 只剩 4 个 MCP 元工具，三个 `mcp__web-search__*` 一条都没有，
只能热重启 mcp 插件或打开 MCP 配置页才恢复。旧版侥幸能用的那一轮，是碰巧 mcp 晚于
tree.agent 就绪。

### 修复

1. `PluginHost.start(dataRoot:)` 注入 `TREE_DATA_ROOT`（空 = 不写这个键），`PluginBus._spawn`
   传 `dataDir`；新增 `plugin_test.dart` 用例（真子进程 + `--env-dump`）。
2. mcp 插件：握手窗口默认 60s、`TREE_MCP_HANDSHAKE_TIMEOUT_MS` 可覆盖；超时改成**真取消**
   （先关进程，再翻译成可读错误），错误里附子进程 stderr 末段。
3. mcp 插件：失败按 30s→60s→120s→240s→300s 退避**后台重试**，`close()` / 停用 / 删服务即取消。
4. mcp 插件：收集站订阅移到连接之前（订阅毫秒级、连接几十秒级），连接改后台补齐。
5. mcp 插件 0.4.2：收集站订阅失败按 0.5s→1s→2s→4s→(封顶 5s) 退避重试 8 次（约 28s，盖住
   核心启动窗口），成功即停；订阅与连接都放后台，上线本身不等待它们。

### 验证

- `cd plugins/mcp && dart analyze && dart test`（22 passed，新增 3 例：握手超时带 stderr、
  握手窗口解析、后台重试）。
- `cd packages/tree_core && dart test test/plugin_test.dart`（7 passed，新增数据根注入用例）。
- 0.4.2 装机验证：热重启后日志「订阅 tree.agent 收集站：成功（第 1 次）」；整机重启 Tree
  后无需任何手动操作，`models-info` 目录 **26 条**、三个 `mcp__web-search__*` 均
  `enabled: true`。

---

## #57 流式揭时时钟在**帧外**读 `currentFrameTimeStamp`：debug 断言炸、release 用陈旧基准

**状态**：**已修复**（2026-11-28；真机日志抓到 release 必抛的堆栈，见下）。
**影响**（修复前，比原先估计的严重得多）：**release 构建里每一条流式增量都抛一次
`Null check operator used on a null value`**，把 `msg_chunk` 的整条处理链打断
（去重水位记不上、揭示时钟起不来 ⇒ 正文停在中途、消息迟迟封不了口）。

### 真机证据（2026-11-28 22:38:52，`%APPDATA%\Tree\logs\plugins\tree.ui.default.log`）

```
Null check operator used on a null value
#0 SchedulerBinding.currentFrameTimeStamp (scheduler/binding.dart:1134)
#1 _MessageBubbleState._syncReveal (ui/widgets/message_cards.dart:250)
#2 _MessageBubbleState._onContentChanged (message_cards.dart:186)
#3 ChangeNotifier.notifyListeners
#4 ValueNotifier.value=
#5 ChatMessage.appendContent (ui/models/message.dart:52)
#6 MessageFeed.appendChunk (ui/services/message_feed.dart:500)
#7 _MessagePanelState._handleIncomingMessage (ui/widgets/message_panel.dart:1620)
```

R7（流式局部重建）之后增量帧是**从 WS 回调里**写进正文的（不在帧内），
而 `SchedulerBinding.currentFrameTimeStamp` 的实现是 `_currentFrameTimeStamp!`
⇒ 那一刻为 null 就直接抛；日志里同一秒内连着好几条
`Another exception was thrown: Instance of 'DiagnosticsProperty<void>'`。

### 修复

`_syncReveal` 不再读那个 getter：基准交给 ticker 自己的 `elapsed`（`_onTick` 里
`last == Duration.zero` 时把 `elapsed` 本身当 dt，等价于旧口径但不依赖"此刻在出帧"）。
门禁两条：`streaming_reveal_test` 新增「帧外增量不抛且揭示照常追上」+ 一条**源码门禁**
（`message_cards.dart` 里不许再出现 `currentFrameTimeStamp`——该崩溃只在 release 出现，
单测复现不了，所以用源码挡住回退）。

### 现象 / 证据

插件仓全量测试（并行多 isolate + 机器满负载）时，`test/message_panel_inflight_resume_test.dart`
的「在途段在切走期间收尾：重切回来以历史页为准，缓冲不复活旧副本」偶发失败：

```
══╡ EXCEPTION CAUGHT BY FOUNDATION LIBRARY ╞══
The following assertion was thrown while dispatching notifications for ValueNotifier<int>:
'package:flutter/src/scheduler/binding.dart': Failed assertion: line 1133 pos 12:
'_currentFrameTimeStamp != null': is not true.
#2  SchedulerBinding.currentFrameTimeStamp (scheduler/binding.dart:1133)
#3  _MessageBubbleState._syncReveal (ui/widgets/message_cards.dart:281)
```

同一文件单独跑稳定全绿（2026-11-26 实测 2/2 通过）⇒ **与并发负载相关**，不是那条用例的逻辑错。

### 根因

`_MessageBubbleState._syncReveal`（`message_cards.dart:281`）在**帧外**读
`SchedulerBinding.instance.currentFrameTimeStamp` 当揭示时钟（reveal ticker）的基准：

- 该 getter 在 debug 下断言"当前正在出帧"；release 下返回**上一次**帧时间戳（可能很旧）；
- `_syncReveal` 由 `ChatMessage.contentVersion` 的 `ValueNotifier` 监听 / `didUpdateWidget`
  触发，这些路径可以发生在微任务里（此刻没有正在出帧）⇒ 负载高时踩中的概率上升。

### 修复方向

基准交给 ticker 自己的首拍（`_lastElapsed == Duration.zero` 已经是"只记基准不出字"的语义）：

1. 删掉 `_lastElapsed = SchedulerBinding.instance.currentFrameTimeStamp`，让 `_onTick` 的
   首拍自己取 `elapsed`（改动 1 行，最省）；
2. 或按 `SchedulerBinding.instance.schedulerPhase` 判断：不在帧内就留 `Duration.zero`。

验证方式：`flutter test test/message_panel_inflight_resume_test.dart` 反复跑 +
全量并行跑不再复现该断言。

---

## #58 跳到"估算的最旧端"时，同一帧的旧侧裁剪把窗口裁到几十行，`pixels` 落到 `maxScrollExtent` 之外

**状态**：未处理（2026-11-28 在 SCROLL-FIX S6 的面板夹具里观察到；与 S6 改动无关，先记账）。
**影响**：滑块拖到**窗口外**时列表会 `_jumpTo(maxScrollExtent)`（`_seekToGlobal` 的
"窗口外"分支），那一瞬间窗口可能被裁掉一大半、视口停在内容之外（空白）。随后
`onSeekOutsideWindow` 的重锚一页会把窗口整份换掉，所以用户看到的多半只是一次闪白；
但如果重锚请求失败，就会停在"空白 + 窗口只剩几十行"的状态。

### 现象 / 证据

`test/message_panel_window_work_test.dart` 的补页失败用例里（`core.total = 12000`、
首屏 200 行、`pos.jumpTo(pos.maxScrollExtent)` 之后一次补页失败）实测打印：

```
gap=true loading=false pixels=6468.0 max=1786.0 rows=63 texts=[]
```

`pixels` 6468 远超 `maxScrollExtent` 1786（视口在内容之外 ⇒ 树里一个文本都没有），
窗口从 200 行掉到 63 行。

### 根因（推测，未逐帧取证）

`jumpTo(估算的最大滚动量)` 之后，`_onWindowChanged` 报上来的可见区间可能仍是**跳转前**
那一份（旧帧的子项还没换掉），`_trimFeed` 按 `keepGlobal = _visibleOldest - 半径` 裁旧侧
⇒ 保留行数 = `newest - keepGlobal + 1` 被裁到几十行；内容一变矮，`pixels` 就落到新的
`maxScrollExtent` 之外，而这一帧没有谁把它夹回去。

### 修复方向

1. `_trimFeed` 只认**本帧**的可见区间（给区间带上"哪一帧量的"戳，跨帧的丢弃），
   或者裁剪前先确认 `pos.pixels <= pos.maxScrollExtent`；
2. `_seekToGlobal` 的"窗口外"分支不要再 `jumpTo(maxScrollExtent)`（估算值），
   改为直接等重锚页落地再按 id 定位；
3. 补一条 TC：跳到最旧端后窗口行数不缩水、`pixels` 恒在 `[0, maxScrollExtent]` 内。


---

## #59 强制停止在 SSH 模式下只收敛本次调用，不杀远端进程（如实限制）

**状态**：设计性限制（2026-11-28 记，用户拍板「接受：SSH 只收敛 + 如实说明」）。

### 现象

右栏「正在执行的 tool」关闭、或两级停止的**强制步**，在本机模式下会让命令真的停下
（执行站 `local.exec.cancel` 按 `run_id` 杀进程树）；**SSH 模式**下远端命令可能继续跑完，
只是这一次工具调用立刻收敛、本轮照常收尾。

### 为什么

进程句柄不在本机：远端命令由 `tree_agent`（或目标机内核）持有，本机拿不到可取消的句柄
（也没有"按调用取消"的远端通道）。所以这里**如实**把"未终止远端进程"写进工具结果，
而不是假装杀成功了。

### 后续

真正要杀远端进程需要动 `tree_agent` 协议（新增 `exec.cancel {run_id}` 一类）：远端按
run_id 登记进程组 → 本机转发取消 → 目标机 `kill -- -<pgid>`。那是独立切片（协议 + 三端），
不与本期混做。

### 临时替代

远端长任务用 `terminal {hook: true}` 起（有 `task_id`，可 `hook_action=cancel`），或换本机
模式复现；工具结果里已写明"远端命令可能仍在跑，用 terminal 复查进程"。

---

## #60 UI 调用的 `/api/settings/auto-title` 未进 `ApiPaths`，协议完备性门禁红（车道 Q 遗留）

**状态**：未修（2026-11-28 记账；属会话自动命名车道，非本期范围）。

### 现象

`cd packages/tree_protocol && dart test` 里
`protocol_completeness_test.dart: 前端使用的 /api 路径全部在 ApiPaths 中声明` **红**：

```
以下前端路径未在 ApiPaths 中声明：[/api/settings/auto-title → [/api/settings/auto-title]]
```

### 根因

会话自动命名（车道 Q）在 UI 侧新增了 `GET/POST /api/settings/auto-title`
（`plugins/tree.ui.default/lib/io/api_service.dart:1106/1116`），但没有在
`packages/tree_protocol/lib/src/api_paths.dart` 里加常量（不变量 7：新增 REST 必须进完备性清单）。

### 修复方向

加一个 `agentAutoTitleSettings` 常量并进 `all`（及其所属集合）；同时确认该路由由哪个插件承接
（tree.agent 的 settings 委派）。一行代码 + 一次门禁复跑。

---

## #62 `plugin.suspend` 对**正在跑的 UI 插件**回「没有在跑」，而 `plugin.state` 同时说 running

**状态**：未处理（2026-11-29 10:23 换 UI 成品时现场发现）。**影响**：只是没法"先挂起、
趁进程退出时换文件"这一步；`restart` 走的是另一条命令，**带 keep_state 的热重启正常**
（实测挂起 → 换成品 → 第 3 代拉起，窗口切片 `w1` 恢复，`resumed: true`）。

### 现象 / 证据（同一时刻、同一个 plugin_id）

```
plugin.state(tree.ui.default)  → running: true, lifecycle: ready, generation: 2,
                                 suspendable: true, command: ...\tree.ui.default\tree_ui.exe
plugin.suspend(tree.ui.default) → 失败：插件 tree.ui.default 没有在跑 ⇒ 无得可挂起
plugin.restart(tree.ui.default, keep_state) → ok, generation 3, windows[0].resumed = true
```

### 根因（待查）

`suspend` 的"在跑"判据与 `state` 的不一致：可能读的是**本 team 作用域内的入口表**
（UI 插件带 `runtime: ui` + 窗口，可能不在同一张表里），而 `state` 读的是全局注册表；
也可能 `suspend` 要求调用方先给 `window_id`/`team_id`。`restart` 内部走的是
"下 dump → 等退出 → 重新拉起"的窗口路径，所以它不受影响。

### 修复方向

1. `plugin.suspend` 的"在跑"判据与 `plugin.state` 同源（找不到时回"为什么找不到"，
   而不是"没有在跑"这句会误导人的话）；或
2. 文档/工具描述里写清：UI 插件用 `restart`（内部已含挂起），不要单独 `suspend`。

---

## #61 `production_normalize_page_test`「rewrite 未确认时 apply 禁用」在 `e5968a9` 之后**必红**（tearDown 时假核心被关，请求还在路上）

**状态**：未处理（2026-11-28 21:0x 由滚动线全量跑发现并 bisect；**不是**滚动切片引入的）。
**影响**：插件仓全量门禁常红一条（`-j 1` 也红）；产品功能本身看起来不受影响（是测试
夹具的时序问题被暴露出来）。

### 现象 / 证据

```
HttpException: Connection closed while receiving data,
    uri = /api/production/lines/pl_1/normalize/plan?team_id=team_a
  dart:_http                                       _HttpServer.close
  test\production_normalize_page_test.dart 33:33   _FakeCore.close
  test\production_normalize_page_test.dart 142:16  main.<fn>（tearDown）
```

- 在 `66a075c`（滚动线 S2/S4 收尾，**并行线 `e5968a9` 之前**）单独跑：**2/2 全绿**；
- 在 `HEAD`（含 `e5968a9`「六项交互修复」）单独跑：**3/3 必红**。
- 该用例不引用 `MessageList` / `MessagePanel`（`grep` 为空），滚动线的改动碰不到它。

### 根因（推测）

`tearDown` 里 `_FakeCore.close(force: true)` 时，页面还挂在一条
`normalize/plan` 请求上（`e5968a9` 改了 `api_service` 的请求时序 / 重试），
于是"关服务器"撞上"还在收响应"。测试侧要么多飞几轮 I/O 再关，要么
`close()` 改成先 `await` 在途请求。

### 修复方向

1. `_FakeCore.close()` 改成 `await _http.close()`（不加 `force`）并吞掉
   `HttpException`；或
2. 该用例在 `tearDown` 前多 `_flyIO` 几轮/等待在途请求归零。

---

## #63 `wait_for` 只回状态 + 投递后追加"必须要求回执"的提示 ⇒ 被读成"成员结果会自动进 leader 会话"（2026-11-29 现场）

**状态**：已修（2026-11-29，同一提交）。
**影响**：leader 以为成员干完会自动把结论送过来，于是开完会议窗口就干等；三名成员的收尾报告
全部落在**它们自己的会话**里，leader 一条也没收到，最后靠 `read status/lanes/*.md` 拼出成果。

### 现象 / 证据

- 现场原话（leader）："会议窗口已开……等三位回话（他们的消息会直接进这条会话，我收到就汇总）"；
  实测 `data/<leader>/session_default/inbox.jsonl` 里 `member_*` 来源 **0 条**。
- 三个可能被误读的来源，按当时的推理链排：
  1. **主因**：`subagent` 的工具描述是**明确的自动注入承诺**（"background=true…完成后报告
     注入本会话唤醒你"），被平移到了团队成员身上；
  2. **次因**：`send_message` 成功后的 hint 写的是"…若对方回发，只在有实质新信息或需要其
     决策时再回复"——往返句式把"回发"写成了常规动作，读者会补一个"自动"；
  3. **诱因**：`wait_for` 只回 `outcome=completed`（无正文），"跑完了"被读成"它会回报"。
- 机制真相：**无静默回传**（`TeamMessageDispatcher`），成员最终回复只落它自己的会话 +
  `.self/activity.log`；只有"未就绪/模型缺失"这类错误才 `auto_reply` 回发送方。

### 修复

1. **投递成功后不再追加回执说教**（用户指示：工具已经调用完再说"你得让对方回发"是马后炮）；
   回执口径移进 `message` 工具描述（`send_message` 写"回执要求"、写清"不会自动出现在你面前"、
   并显式与 `subagent` 的自动注入对照）。
2. **`wait_for` 带回正文**：取该成员**本次等待开始之后**的最后一条 agent 文本（基线之前的
   旧轮正文不掺），>4000 字符首尾折叠并标 `report_truncated`；跑完却没有正文时 hint 如实说明
   并给出"让它 `send_message` 回发 / `read` 它的 `log_path`"两条下一步。

### 回归

- `test/message_dispatcher_test.dart`：正文回传（旧轮不掺、思考/工具不算正文）、空正文提示、
  超限折叠三条新用例。

---

## #64 "自述能力"与"跨对象平移"类结论未取证（提示词 seed 已泛化，未重装）

**状态**：已改 seed（2026-11-29，`f59485a`）；**未构建、未热重启**（用户特批：不紧急，等下次重构自然带上）。
**影响**：一次把工作退回给用户（"我没有 `message` 工具，代发不了"——实际 `agents/<id>.yaml` 的
`tool_policy` 里有，且 TOP↔TOP 走 `resolveMessageTarget` 的 `type: 'top'` 分支可达）。

### 两次同型现场

| 谁 | 断言 | 真实机制 | 机制 |
|---|---|---|---|
| 本 agent | "我没有 message 工具" | 有；`team_id` 为空只否掉"团队内目标"，不否掉跨 TOP | 用"我是谁 / 这属于谁的领域"替代读工具表 |
| RadiPPT | "成员结果会自动进这条会话" | 成员无静默回传；只有 `subagent` 后台完成会注入 | 把对另一角色成立的结论平移到成员 |

共同点：**都不是编造，而是把一个成立过的模型用在了不适用的对象上，且没有取证**。另有一个放大因素：
`defaultSystemPromptSeed` 里的"先证后断"只枚举外部事实（文件/命令/代码），自述能力落在枚举之外。

### 修复（seed，见 `prompt_store.dart` 的 `defaultSystemPromptSeed`）

- 先证后断扩到"关于自己/系统/队友的能力与权限"；
- 新增「叙事不是证据」（角色、身份、更顺滑的解释都不算证据）；
- 新增「否定要分层」（不存在 / 不可达 / 被禁止，只否掉真不成立的那层并给依据）；
- 新增「结论要带适用范围」（跨角色/场景/版本平移前核对适用条件）。

### 生效面（注意）

seed 只在 `.self/system_prompt.md` **缺失或重置**时落盘。已落盘的（含本 agent 工作空间那份 7446 字节旧副本）
不会回填；且会话的提示词快照钉在 `prompts.jsonl`（实测本会话快照里"先证后断"命中 0），要立刻看到新措辞
需重置提示词并开新会话。**没有重装**：跑着的插件仍是旧成品，`seed` 改动要等下次构建才进二进制。

---

## #65 续跑把「早已进入历史、且已被后续输出覆盖」的台账消息当新输入重放 ⇒ 连续多轮**无输入生成**（2026-11-29 RadiPPT 现场，8 连发）

**状态**：已修（2026-11-29）。修法与验收见文末；同期 `direct` 投递口径改为"立即投递 + 空窗期投递成功回执"（见 [architecture.md](architecture.md) §5）。
**影响**：用户视角是「agent 被无故唤醒、自己跟自己说话」；8 轮各花一次完整上下文（~25 万 token）却只产出
「待命中。」这类填充，且台账被标 `done`——失败被伪装成成功。

### 现象 / 证据（RadiPPT `agt_1795772792671_eb8372_8dd` / `session_default`）

- 2026-11-29 `12:45:36–12:46:37` 连续 8 轮，每轮 thinking 都写着
  `the last message is my own / The loop continues with no user input`，正文只有「待命中。」「（待命）」，然后自己停。
- **没有新输入**：`usage.jsonl` 里 `12:46:23 → 12:46:27` 的 `prompt_tokens` 是 `251939 → 251942`（**+3**，
  只多了上一轮 4 个字的正文）；真有新消息应该涨几百。
- **这一轮没落任何入站消息**：`conversation.semdb` 该区间 `messages_display` / `messages_detail` 里**没有新增 user 行**。
- **8 轮与 8 条台账消息一一对应**：`inbox.jsonl` 里 8 条成员消息（`enqueued 12:15:11–12:32:14`）的
  `done` 时刻正是 `12:45:36 / 12:46:03 / 12:46:08 / 12:46:20 / 12:46:23 / 12:46:27 / 12:46:33 / 12:46:37`。

### 先纠正一个容易搞错的前提（第一版结论在这里说错过）

这些消息**没有丢、也没有"没插入上下文"**：

- 它们在 `messages_detail` 里是 `role=user` / `llm_hidden=false` / `subagent_id=""`，审查口径全部放行；
- 会话压缩水位 `session.json.compacted_message_count = 2150`，而这些消息在 `seq 3214–3287` ⇒ **远在水位之后，没被摘要掉**；
- 且**其中至少 4 条在被重放之前就已经办完**（同一份历史里可查）：
  G③ 就绪（seq 3228，12:17:29 到）→ 12:26:03 那轮独立复验并合入（`085fa79` 出现在 12:29 的会议关闭广播）；
  D 回执 → 12:27 "D's work verified（exe 3,864,576 B、13 Go 包、gate 绿）"；
  E 行动项 → 12:29–12:32 的 verify / 重建侧车；
  G 阻断上报（seq 3282，12:31:05）→ 12:31–12:33 它自己就在处置 `local_executor` 掉线（见 #66）。

所以故障的准确表述不是「消息没被回应」，而是：**已经落进历史、也已经被后续轮次覆盖的消息，被台账重新投递成一轮新生成**。
模型于是看到"历史末尾是我自己刚说的话、没有任何新输入"，只能回一句「待命」。

### 机制（三处代码，缺一不可）

1. `resumeFromSnapshot` 的 **`pending` 分支**（`conversation_service.dart` 738）直接 `_enqueueResumed`，
   **不看历史末尾**；而"历史末尾还能不能续"的判据 `_resumeVerdict`（757）**只给 `inflight` 用**（626）。
2. `_enqueueResumed`（797）的注释把前提写死了：「历史里已有这条消息（入站时落库），**所以只重跑生成、不再落库**」。
   "历史里已有"被当成了"还可以再当一次新输入"——积压后就不成立。
3. `_runTurn`（1610）/ `_contextOf`（3152）不校验 `userContent` 是否落在历史末尾，直接发请求。
   同一类坑在 hook 通知那条路上已经被踩过并写进注释（1375–1376，`The user turn is empty again`、排队 37 分钟），
   但续跑重放这条路没有对应判据。

### 判据（这次要写清楚，"是否已回应"到底怎么判）

- **结构判据（可自动、零成本，推荐）**：看这条消息在历史里的位置**之后是否已有 assistant 输出**。
  有 ⇒ 它已被后续输出覆盖，再重放必然空转——这正是 `_ResumeVerdict.alreadySettled` 的语义，只是 `pending` 分支没用。
- **台账判据（不可靠，别用）**：`done` 只表示"有一轮跑完了"，**不表示"被回应"**。本次 8 条全是 `done` 而实际空转。
- **语义判据（贵且不稳）**：只能让模型自己判"这条是否已被回应"，既不必要也不该进主循环。

### 修法（第二版：不做任何"补偿性重放"）

第一版草案曾想在 `alreadySettled` 时"补投一条 `[补投] …` 让它再答一次"。**放弃**：消息本来就在上下文里、
而且这次现场里它们**已经被处理过**，再补投只会再造一轮冗余生成（换皮的同一个病）。结构判据能断言的只有
"它之后已有输出"，**不能**断言"语义上没答"——所以默认取 fail-safe：**不生成**。

- **A（核心）：判据放到"派发时"，逐条判，不是续跑时判一次。**
  位置在 `_drainMessages` 跑 `job.run()` 之前（`conversation_service.dart` 2747）。规则只有一条：
  **只有当这条消息就是历史末尾那条待回应的输入时，才允许生成**；否则标 `done` + 计数 `stale_replay`，
  不生成、不落新消息、不补投。
  - 为什么必须逐条判：续跑时历史末尾是"一条 user 消息"，于是 8 条会被**一次性**全判 `continueRun`
    ⇒ 8 轮；而排空过程里历史在变（第 1 轮答完，末尾就成了 agent 正文）⇒ 后面 7 轮必然空转。
    把判据挪到派发时，同批重放天然收敛成"只跑末尾那一条"，而那一轮的上下文里 8 条全在，不会漏。
  - `alreadySettled` / `unknown` 一律**不生成**（`unknown` = 历史读不出，标 `failed` + 可读提示）。
- **B（兜底 + 观测）**：`_runTurn` 里 `userContent` 非空但与历史末尾不一致（且无 `historyOverride`）⇒
  记一行 `empty-input-turn` 日志 + 计数。**只记录，不改行为**——闸门在 A 已经拦住了。
- **C（人可见的痕迹）**：不再补投，但要在会话里留**一条**（不是 N 条）`llmHidden` notice：
  「跳过 N 条重放（已在历史里、已被后续输出覆盖）」。看得见、不喂模型、不唤醒。
- **D（观测积压）**：`agent.state` 暴露 `pending_age_ms`（最早一条 `pending` 的年龄）。
  本次积压 30 分钟、界面上零痕迹。

### 顺带一条数据（为什么积压会发生）

`12:17:33 → 12:23:26` 有 **5 分 53 秒零 LLM 事件**（长工具调用），期间到达的消息按"工具批原子、不插队"只能排队；
随后 `12:34:36` / `12:41:04` 两次热重启把内存队列（`_directJobs`）带走，台账仍是 `pending`，
新一世按台账重排 ⇒ 加上前面的 A 缺陷，就成了 8 连发空转。

---

## #66 `local_executor` 换代后工作空间**租约不自动重登记** ⇒ 所有 fs / 命令工具全挂，只能靠重启上层插件自救

**状态**：未修（RadiPPT 侧已把 workaround 写进它的 `CONTRIBUTING.md §8 遇阻清单` 与 L0 记忆）。
**影响**：只要 `local_executor` 重启过（自己崩溃冷启动、或被人 `plugin_hot_restart`），该 workspace 下**所有**
`read` / `write` / `edit` / `grep` / `terminal` 立即失效；in-flight 轮次直接"看不见文件系统"。

### 现象（两次现场，同一文案链）

| 时刻 | 现场 | 报错 |
|---|---|---|
| 2026-11-29 12:31 | RadiPPT 的 lane-g 成员「阻断上报」：读/写/命令全失败，只剩 `send_message` / `memory` 可用 | `插件 local_executor 未运行` → 重启后 `租约 local_ws_RTpccHJvZ3JhbXNcUmFkaVBQVA 未登记` |
| 2026-11-29 13:43 | 本 agent 自己（`E:\programs\Tree\desktop`） | 同上两步：`未运行` → `租约 local_ws_RTpccHJvZ3JhbXNcVHJlZVxkZXNrdG9w 未登记` |

两次都是**重启 `tree.agent` 后自愈**（RadiPPT 那次的现场结论：重启 tree.agent 就恢复了，
并已固化成用户授权："下次遇类似情况自行热重启"）；本 agent 13:44 由热重启恢复，`local_executor` 当时 `generation=5, health=ok`。

### 机制

- 租约表在**执行器进程内存**里，`local_executor` 换代即整表清空；
- 租约键是**每个 workspace 一条**（`local_ws_<base64(workspace)>`），由上层（agent 侧 workspace_io）
  **首次使用时登记并缓存句柄**，`plugin.state` 的 `generation` 变化**没有失效信号**传给这个缓存；
- 报错文案把救援动作指向 `local.lease.register`——一个 agent 工具表里**够不着**的站点命令，
  于是现场只能反向上溯"重启上层插件"。

### 修法建议

1. 租约登记按 `(plugin_id, generation)` 缓存：世代变了自动重登记（幂等），不靠人重启；
2. 或 station 层对"租约未登记"做一次**透明重试**（先 `local.lease.register` 再重放原请求）；
3. 错误文案改成可执行动作（"执行器已换代，正在自动重登记" / 给 agent 一个可达的
   `local.lease.register` 工具），别再让人猜。

### 真根因与修复（2026-12-06 定位）

上面三条是"谁该负责"的推演；真正的断点在**执行器插件的失败回包把码抹掉了**（契约 §4.3 环 2 实现错）：

- `plugins/local_executor/local_executor_plugin.dart` 的 `handleRequest` catch 里写死 `'code': 'unknown'`，
  而执行器抛的 `ExecutorError` 是带码的（`executor.dart:248` `code: kLeaseUnknownCode`）；
- `tree.agent` 的重试判据是**结构化码**（`agent_runtime.dart:2181` `code == 'lease_unknown'`），
  于是**重登记从来不发生**；码又非空，核心也不会记"失败回包没有可用的 code"，全程静默；
- 测试盲区：执行器自检只验对象层 `ExecutorError.code`，**没有一条走 station 回包**这条线，
  所以对象层全绿而线上判定全废。

修复：catch 改 `error is ExecutorError ? error.code : 'unknown'`；自检补两条**线上**用例（回包 `code`
必须是 `lease_unknown`，且同时带可读原因）。

验收：热重启 `local_executor` 到第 4 代（租约表随之清空）后，**第一条** `terminal` 命令直接成功——
修复前这个场景必挂，且只能靠重启 `tree.agent` 自救。

连带收益：本机侧所有按码分支恢复（`lease_denied` / `file_not_found` / `invalid_arguments` 不再被压成
`unknown`，`plugins/files/lib/src/remote_files.dart:147` 那条判据重新有效）。

---

## #67 `.self` 路径别名删掉之后的三处遗留：老目录没搬、hook 日志仍在工作空间级、内置规范零播种

**状态**：条目记录时（2026-11-29）三项**都未处理**；路径别名（`mapPrivatePath` + 测试装饰器
`TestPrivateWorkspaceIO`）已删除，私有目录口径统一为 `.tree/<agent_id>/.self`（`a582897`）。
**影响**：老工作空间里 `<工作空间>/.self/` 下的用户改过的系统提示词 / 自定义规范 / 计划笔记**读不到**
（新口径只看 `.tree/<id>/.self/`）；hook 日志与提示词口径分处两套目录，排查时容易看错文件；
规范文本声称"已播种"，生产却从未调用过播种函数。

### 遗留 1：`migrateLegacySelfDir` 生产零调用点

`lib/src/agent/private_paths.dart` 的 `migrateLegacySelfDir()` 只在该文件的文档注释里被引用，
`lib/` 与 `test/` 均无调用点（`grep -r migrateLegacySelfDir lib test` 只命中定义与注释）。
⇒ **生产从未搬迁过任何老 `.self/`**；本机工作空间的 `<工作空间>/.self/` 今天仍在原处（本会话的
hooks 日志就写在那里）。修复方向：`AgentRuntime` 起来时按"工作空间主人 = agent 自己"调一次
（幂等，目标已存在即跳过），失败只记日志。

### 遗留 2：hook 日志仍落在工作空间级 `.self/hooks`（ssh 侧 `.self/ssh_hooks`）

- `plugins/local_executor/lib/src/executor.dart:900`：`final String relative = '.self/hooks/$id.log';`
- ssh_executor 同型（`.self/ssh_hooks`）。

后果有两个：① 与"私有状态按 agent 分栏"矛盾——同一工作空间的成员与 leader 共用一个
`.self/hooks`，日志互相覆盖；② 提示词告诉模型私有状态在 `.tree/<agent_id>/.self`，而工具回执
里的 `日志：.self/hooks/...` 是另一个位置（模型照回执去 read 是能读到的，因为路径就是真实路径）；
③ 迁移函数只搬 `<工作空间>/.self` 整棵，hook 日志会被一起搬进 `leader` 的私有目录，
**成员下次跑 hook 又会在根下重建 `.self/hooks`** —— 两套目录长期并存。
修复方向：执行器按调用方 scope 里的 agentId 落 `<工作空间>/.tree/<agent_id>/.self/hooks/`。

### 遗留 3：`seedBuiltinSpecAssets` 生产零调用点，规范文本却声称"已播种"

`lib/src/spec/builtin_spec_assets.dart:21` 的 `seedBuiltinSpecAssets()` 只在
`test/spec_service_test.dart:281` 被调用；`lib/` 里没有任何生产调用点。
⇒ 打包进二进制的内置规范**从未落盘**到工作空间，而规范索引/工具说明里的文案是按"已播种"写的。
修复方向：二选一——启动时真的播种（幂等、只补缺），或把文案改成"内置规范随包提供，按需
`spec` 读取"。

### 验证方式（记这一条时的事实）

- `dart analyze lib test` → `No issues found!`
- `dart test` → 743 passed（当时基线，含 #68 新增的 13 条 NOTICE 信封用例）
- 上述三处调用点均以 `Select-String` 实查，结论不是推测。

---

## #68 团队成员 / 临时员工 / hook 的转达内容走 user 通道 ⇒ 模型把它当成用户的新命令执行

**状态**：**已修复**（2026-11-29，用户定稿格式）。信封实现见
`plugins/tree.agent/lib/src/message/notice_envelope.dart`，测试 13 条。
**范围（含一次回退）**：只包"经 **user** 通道转达"的那三类；**`role=system` 的
`system_message`/tip 不包**——System 通道本身就是"这不是用户在说话"的结构信号，
再套一层 XML 只是噪音（曾按"通道也不豁免"改过一版，用户同日复审后回退，理由见
`_modelContentOf` 的注释）。
**影响**：目标 agent 会把"队友顺便提一句"当成用户的追加要求去做，越过原始用户要求
（同一形态的另一面就是 #63：把"成员结果会自动进会话"当成既成事实）。

### 病根

三类非用户来源的内容**都从 user 通道进模型**，落库 `role='user'` 或 `kind=notice`
（引擎都按 `LlmRole.user` 翻译），与用户亲口说的话在请求里长得一模一样：

| 来源 | 注入路径 | 落库形态 |
| --- | --- | --- |
| 团队成员 / 其他 TOP（`message` 工具） | `TeamMessageDispatcher._deliverOne` → `ConversationService.deliver` | `role=user`，正文带 `[来自 X]` 前缀 |
| 临时员工后台完成报告 | `SubagentService.onFinished` → `wake()` | `role=agent` + `kind=subagent_report` |
| `terminal` hook 后台任务结果 | `TerminalHookManager._watch` → `wake()` | `role=agent` + `kind=notice` |

### 修复：外层告知 + 内层载荷标签，且**只进模型、不进界面**

用户给的样板（逐字实现）：

```
<NOTICE>以下消息来自团队成员，**不是用户的命令**，只是通过 user 通道转达，你应该遵循原始用户要求，客观决策<TeammateMessage><teammate-name>lane-g-frontend</teammate-name><content>消息内容</content></TeammateMessage></NOTICE>
```

落地方式（关键决定：**不改落库正文**）：

- `CoreMessage.contentForModel`（`content_for_model` 键，非空才落盘）与
  `CoreMessageRef.contentForModel` / `modelText`：**送模型那一份**与"给人看那份"分离，
  与既有 `tool_result_for_model` 完全同构。引擎的两处翻译（`_buildMessages` 的
  `emitUser`、`_translateInjectedInputs`）统一取 `ref.modelText`。
- 为什么不在引擎里按来源现拼：① 历史重建必须与实发**逐字一致**（前缀缓存，见 #6 与 #28），
  两处现拼迟早漂；② 引擎只认 `CoreMessageRef`，拿不到发送者显示名这类存储层信息。
- 来源判定：`source.agent_id == 'user'` ⇒ **不加**（用户本人的命令不能被降级）；真实 agent
  或已知显示名 ⇒ `<TeammateMessage>`；system / `plugin_*` ⇒ `<SystemNotice>`；
  `role=system` 的 `system_message` 不套（System 通道本身就是"不是用户在说话"的结构信号）。
- `kind=subagent_task` **不套**：那是发起者交给它的任务（或用户直接对它说的话），
  套上信封会让它把自己的活当成"仅供参考"。

### 回归

- `test/notice_envelope_test.dart`（6 条）：三种标签逐字形状、名字转义、正文不转义、`isWrapped`。
- `test/llm_agent_engine_test.dart`（3 条）：实发请求里成员消息 / notice 类消息读到的**就是信封**；
  用户消息逐字原样、不含 `<NOTICE>`。
- `test/message_machine_test.dart`（4 条）：`deliver` 落库正文仍是 `[来自 X]` 而
  `contentForModel` 是 `TeammateMessage` 信封；`wake` 的 hook 通知落库干净、插入点交给模型的
  是 `SystemNotice` 信封；临时员工报告是 `SubagentReport` 信封（带名字）；用户消息不带信封。
- **名字只出现一次**（2026-11-29 现场追加）：`deliver` 拼的 `[来自 X] ` 只给界面，
  送模型那份由 `_stripSenderPrefix` 剥掉（`<teammate-name>` 已经是名字）。实测落库证据：
  lane-g-frontend 16:47:36 那条 task 的 `content_for_model` 形如
  `<NOTICE>…<TeammateMessage><teammate-name>RadiPPT</teammate-name><content>[来自 RadiPPT] # G⑤ 派单…`
  —— 信封**已生效**，用户看到的 `[name]content` 是 `<content>` 里的旧前缀重复。

---

---

## #69 集成终端（Ctrl+J）打开后永远空白：终端帧缺 team_id 被核心广播站整帧拒投

**状态**：已修复（2026-12-03；真机对照 + 三层测试）
**影响**：Ctrl+J 的集成终端对**所有本机 / SSH agent 完全不可用**——面板能打开、标题栏显示 `cmd.exe · <工作目录>`，但屏幕区永远空白、没有提示符、敲键无反应（命令其实执行了，只是回显看不到）。

### 现象（用户原话）

「UI 持续为空（只弹起含标题的 cmd 窗口，没有输入行）」。

已排除"真的弹出 cmd 窗口"：起会话前后本机可见窗口列表一致，新建 `cmd` / `conhost` 的 `MainWindowHandle=0`（ConPTY 客户端不该有窗口）。那条"标题"是面板工具条渲染的 `shell · cwd`，来自 `POST /api/terminal/{local|ssh}/sessions` 的 **REST 回包**，不是终端帧。

### 根因

执行器插件把终端输出发到自建广播站时，消息信封只带 `mode_key`、**没带 `team_id`**：

- `plugins/local_executor/local_executor_plugin.dart` 的 `publish` 闭包（原来：`'scope': {'mode_key': 'local'}`）；
- `plugins/ssh_executor/lib/src/plugin_loop.dart` 的 `_publishTerminal`（原来：`'scope': {'mode_key': 'ssh'}`）。

核心的投递闸门是 fail-closed：`_handleStationTrigger` → `_resolveSubscriptionScope`（`plugin_bus.dart:5619`）解析出 `team_id=''` → `BroadcastStation.publish` 先过 `checkScope`（`station_instance.dart:743`）→ `StationIsolation.checkMessageScope`（`station_scope.dart:264-268`）因 team 为空**整条拒绝**，只把原因写进 `result.skipped`；插件 `unawaited` 不看回包 ⇒ **完全静默**（站点只涨 `skipped_scope`，`board_seq` 不动）。

更上一层：核心 A5 后不持有 agent/team 领域数据，`callSiteContext` **生产不接线**（`plugin_bus.dart:5890`），所以"插件带 agent_id 让核心补 team"在生产不成立；而核心委派信封**本来就原样透传** query 的 `team_id`（`core_server.dart` 的 `passthrough('team_id')`），只是 UI 建会话时没传。

### 证据（真机，2026-12-03）

1. `/api/meta` 的 10 条终端委派路由 + 2 个终端广播站都在，owner 正确；`POST /api/terminal/local/sessions` → 200，`/input` → 200；`local_executor.log` 有 `[pty] ConPTY 已起进程`、关闭时 `子进程已结束：退出码 3221225786`（`0xC000013A`，关会话的正常表现）；
2. **`stations.yaml` 里 `plugin.local_executor.broadcast.terminal` 的 `board_seq` 恒为 0**（同文件其他站 19 / 1607）；触发输出后文件刚落盘仍是 0；
3. 修复后同一台机器上对照（`dart .self/tools/terminal_probe.dart`，真核心 + 真插件 + 真 WS 订阅）：
   - `--team none`：`board_seq` **6 → 6**（不变），订阅者 0 帧；
   - `--team probe-team`：**6 → 9**（增长），订阅者收到 3 帧 / 214 字节 = cmd 横幅 + 提示符；完整一轮（建会话 + 输入）收到 5 帧 / 318 字节，含命令回显 `tree-probe-ok`；
4. 插件日志出现新加的可观测行：`终端输出被核心拒投（第 N 帧起）：广播被拒：消息缺少 team_id…` 与 `终端输出已恢复投递（此前 3 帧被拒：…）`。

### 修复（A 方案：核心零改动）

1. **UI**（`plugins/tree.ui.default`）：`TerminalTransport.open` 增 `required String teamId`；`CoreTerminalTransport` 把它放进建会话 query 的 `team_id`；`TerminalPanel` 增 `required this.teamId` 并由 `_open()` 传下去；`message_panel` 传 `agent.teamScopeId`（成员回指团队 TOP，与 `tree.agent` 的 `_effectiveTeamOf` 同口径）。
2. **两个执行器插件**：会话记住 `teamId`（`_TerminalSession.teamId` / `_SshTerminal.teamId`），**每一帧**（output 与 exit）的 `scope` 都带 `team_id`；来源优先级 = 委派信封顶层 `team_id` → `scope.team_id` → 请求体，都没有就留空（不猜一个蒙混）。
3. **不再静默**：建会话时没有 team 打一条告警；投递回包检查 `ok` / `result.skipped`，被拒时**同因去重**记一条（恢复时也记），避免每帧刷屏。

### 验证

- `plugins/local_executor --selftest`：**50 通过 / 0 失败**（新增"每一帧都带 team_id"断言）；
- `plugins/ssh_executor`：`dart test` **188 通过**（新增 output / exit 两帧都带 `team-ssh`）；
- UI：`flutter test test/terminal_panel_test.dart` **27 通过**（新增「建会话必须把团队归属交下去」）；
- 核心端到端：`packages/tree_core/test/ui_station_ws_test.dart` 新增「终端输出站：信封缺 team_id 整帧被拒（UI 收不到），带上 team_id 才送达」——真广播站 + 真 WS 桥 + 真 UI 订阅路径。此前 local_executor 自检直接调 `TerminalSessions`、ssh 侧用假 `publish`、UI 用内存桩，**没有一条测试穿过这一段**，所以故障能活到真机。

### 顺带发现（未修，各自独立）

1. **热重启 `local_executor` 后 tree.agent 不重登记租约**：租约表在插件进程内存里，`terminal` 等本机工具会持续报 `lease_unknown`（「租约 … 未登记（插件进程可能重启过）」），直到重启 `tree.agent`。本次现场踩到，靠热重启 tree.agent 恢复。
2. **执行器插件的 `api/delegate` 只读 `body`、不读 `body_path`**：核心在请求体"长度未知"（分块传输，无 Content-Length）或超 1 MiB 时会把 body 落盘并给 `body_path`，插件这时看到的是**空 body**（症状：`session_id` 被重新生成、`columns` 回落默认值）。UI 的 http 客户端带 Content-Length，生产未受影响；诊断脚本必须显式设 `contentLength`。

---

## #70 集成终端关会话把插件卡死（UI 报「请求失败（HTTP 504）」、local_executor 心跳丢失）

**状态**：已修复（2026-12-04；真机连续 5 轮开关 + `Attempt` 计数对照）
**影响**：关一次终端标签就可能让 `local_executor` 永久卡死——之后**任何**终端请求都等不到回包（UI 显示 `请求失败（HTTP 504）`），并且插件心跳丢失被判 degraded；同一个插件的本机工具（`terminal` / `fs.*`）一起失效。

### 现象

- UI 终端面板直接显示「请求失败（HTTP 504）」，下面只有一个光标块；
- 核心日志：`插件 local_executor 心跳丢失 ⇒ degraded（不自动终止，可显式重启）… 连续 3 次心跳未达`；
- 插件日志疯狂重复 `Attempt:N waiting for isolate _ptyReadLoop to check in`，**刷了 69270 行**，从 2026-12-03 晚持续到 12-04 中午（用户原话："这个命令卡着一天"）；
- 现场还留了一个"杀不掉也收不了尾"的旧实例（父进程是核心、但已不在插件表里）。

### 根因

`plugins/local_executor/lib/src/pty/conpty_windows.dart` 的 `close()` **顺序反了**：

```
① 关输入写端 → ② ClosePseudoConsole → ③ 等/终止进程
→ ④ 等读 isolate 退（2s 超时）→ ⑤ readerIsolate.kill(priority: Isolate.immediate)
→ ⑥ 才关 outputRead 句柄        ← 太晚
```

读 isolate 跑的是 `_ptyReadLoop`：它阻塞在原生 `ReadFile` 上。**只有 `outputRead` 句柄被关闭**，
这个阻塞调用才会返回；而 `Isolate.kill(priority: Isolate.immediate)` 对一个跑在阻塞 FFI 上的 isolate
**永远无法生效**——Dart VM 会不断重试并打印上面那行 `Attempt:N …`（每次重试一行）。于是：

- 主 isolate 被这串收尾逻辑与日志拖死 ⇒ 心跳发不出 ⇒ 核心判 degraded；
- 之后每一条 REST 委派都等不到插件回包 ⇒ 核心侧超时 ⇒ UI 看到 **504**。

### 修复

`close()` 重排为：关输入写端 → 等/终止进程 → **先关 `outputRead` 句柄** → `ClosePseudoConsole` →
等读 isolate 收工（500ms 有界）→ `kill(priority: Isolate.beforeNextEvent)`（不等待、不刷屏）→ 句柄与流收尾。
另把「关伪终端」从"先关"改成"终止进程之后关"，避免 `ClosePseudoConsole` 被还活着的客户端拖住。

### 验证

- `dart analyze` 零 issue；`local_executor --selftest` **50 通过 / 0 失败**（含终端会话建立/输入/关闭/exit 帧）；
- 真机连续 **5 轮**「建会话 → 输入 `echo tree-probe-ok` → 关会话」：
  - 每轮 `input 200`、输出 5~8 帧、**含命令回显**；
  - 插件进程全程未重启、未 degraded；
  - 日志里 `Attempt:` 行计数 **增量 0**（修复前每关一次就开刷）；
- UI 侧同一时段出现 `107x23` 的会话（面板尺寸），同样"起进程 → 正常结束"。

### 教训

「按超时 kill 一个卡在 FFI 里的 isolate」不是兜底，是**制造死锁**：先让阻塞调用返回（关句柄），再谈收尾；
`Isolate.immediate` 只适用于跑 Dart 代码的 isolate。

---

## #71 执行器把未捕获异步异常当致命伤：一次 `StreamSink is bound to a stream` 打死 `local_executor`，并行的 agent 一起失去文件/终端工具

**状态**：已修（2026-12-06，护栏 + 收尾加固 + 码透传，见下方「修复」）。
**影响**：`local_executor` 进程直接退出 ⇒ 核心判 stopped 再拉起 ⇒ **租约表清空** ⇒ 叠加 #66 之后，
所有 agent 的文件与终端工具同时失效，且只能重启上层插件自救。

### 现象（4 次现场，同一栈）

`%APPDATA%\Tree\logs\plugins\local_executor.log`：12-05 13:27:51 / 23:08:18 / 23:18:15、12-06 15:20:06

```
Unhandled exception:
Bad state: StreamSink is bound to a stream
#0 _StreamSinkImpl._controller (dart:io/io_sink.dart:235)
#1 _StreamSinkImpl.add (dart:io/io_sink.dart:155)
#2 _RootZone.runUnaryGuarded → #7 _StreamController.add → #8 _Socket._onData
```

用户侧观察：**多 agent 并行、改完代码在跑测试/构建**时最常出现；长命令输出重定向到文件的几轮没崩，
直接打屏的几轮都崩。

### 机制

1. SDK 语义：`IOSink.flush()` 会把 sink 标成 `_isBound = true`，直到挂起数据全部 dispatch 完才复位
   （`dart-sdk/lib/io/io_sink.dart:185-196`）；这期间任何 `add` 都抛这个 bad state。执行器里能置 bound 的
   只有两处 `flush`——`_HookTask.closeSink()` 与 `main()` 的 `stdout.flush()`，**没有任何 `addStream`**。
2. `local.exec.command` 只要带 `timeout_seconds`（agent 的 terminal 工具几乎总带）就**全部走 `_startHook`**
   （`executor.dart:768-771`）：日志 sink + `process.stdout.listen(sink.add)` + 退出后 flush —— 正是崩溃点。
3. 异常发生在**订阅回调里**，`closeSink` 的 try/catch 抓不到 ⇒ 未捕获异步异常 ⇒ 进程退出。
4. 并行把触发面放大：同时有多路 hook 在收尾 / 被 kill，flush 窗口叠加。

**触发时序（2026-12-06 二次侦察已钉死）**：崩溃的 sink 是 **hook 的日志文件 sink**（`logFile.openWrite()`，
`executor.dart:903`），触发者是该子进程的 `process.stdout/stderr.listen(sink.add)`——崩溃版本里是 tear-off，
**没有任何 try/catch**。四步缺一不可：① 直接子进程退出 ⇒ `process.exitCode` 完成 ⇒ 旧 `closeSink` 里
**立刻** `flush()`；② `exitCode` 完成 **≠** 两路输出已 `onDone`——当**孙进程仍持着管道写端**（`pwsh → dart/flutter`
这类"改完在跑测试/构建"的形状）、或 OS 管道里还有未读完的数据时，`exitCode` 会先到（实测 5/5）；
③ `flush()` 同步置 `_isBound`，窗口宽度 = 剩余 backlog 落盘时间：**1MB ≈ 9–45ms、8MB ≈ 49–76ms、
32MB ≈ 152–238ms**；backlog 再小也有 ≥1 个事件循环 tick（1 字节 + microtask/0ms 定时器内 add **必中**）；
④ 窗口内 pipe 数据事件派发 ⇒ 订阅回调 `sink.add` ⇒ 抛 bound（抛在订阅回调里，`closeSink` 的 try/catch 抓不到）。

**对照实验（旧代码 vs 修复后）**：同一形状（孙进程持管道 + 8MB backlog）下，旧代码 88–101ms 窗口内
3208/3466 次 add 落进去，**12940 次未捕获、全是 bound**，栈与现场 4 次逐帧同形；换成修复后的形状
（等 `drained` + `appendLog`）**0 次**。已排除：插件 stdout（现场 4 次都没有 `收到 shutdown`/`stdin 已关闭`，
`main` 的 flush 根本没走到；kit 的 stdout 写入自带 try/catch）、同步执行路径（`_collectBytes` 无 IOSink）、
PTY（StreamController 非 IOSink）、`taskkill /T /F`（6/6 `onDone` 先于 `exitCode`）。

### 修复

- **收尾加固**：`_HookTask` 保存两路订阅，`closeSink` 先等两路 `onDone`（10s 上限，等不到就跳过 flush 直接
  close）；日志写入改走 `appendLog`（`sink.add` 包 try/catch，只留一行痕）——把 bound 崩溃在这条路径上
  变成不可能；
- **护栏**：入口 `main` 套 `runZonedGuarded`，未捕获异步异常**只记一行带栈诊断、进程继续服务**：
  一个写日志的边角竞态不该把全机工具链打掉；
- 码透传见 #66（换代后自动重登记）。

### 验证

- `dart analyze` 0 issue；`local_executor --selftest` **52 通过 / 0 失败**（含新增 2 条线上码用例）；
- 装机后热重启到第 4 代（租约表清空），第一条 terminal 命令直接成功（#66 的自愈验收）；
- 护栏不改正常路径：停机/重启仍按 shutdown 正常退出。

### 遗留

- 时序已钉死，但**旧日志无法定位到具体哪一个 hook 的 sink**（hook 不记命令、收尾静默）。护栏生效时
  日志会留 `[local_executor] 未捕获异常（已吞下，插件继续运行）` + 完整栈，下次命中可据此收敛；
- 重启窗口里的「不在执行站命令白名单内（挂载位置复核）」是独立一条链，已另立 **#72**；
- 顺带观察（未查）：本机 `taskkill /T /F` 耗时异常（定 300/700ms，`exitCode` 4.7–5.1s 才到），
  与"长命令收尾慢"可能同源，待另开线。

---

## #72 插件热重启的换代窗口里，命令被**核心自己那层假挂载**拒绝：报「不在执行站命令白名单内（挂载位置复核）」且无码

**状态**：**已修（2026-12-06，C1 + C2'）**；桌面应用需重建/重启后生效。
**影响**：热重启 / 停用 / 卸载任何**自建执行站**的插件（本机执行器、SSH 执行器、files …）后，
窗口期（实测 **0.23–2.3 s**）内打进去的每条命令都失败，文案误导（把人指向"白名单"），且 `code` 是 `unknown`
——调用方无法编程分支、不会重试。它是 #66 被放大的另一半：`local.lease.register` 落在这个窗口里同样会被拒。

### 现象

2026-12-06T15:20:29（`local_executor` 刚冷启动到第 2 代、核心刚发完 `plugin.restart`）：

```
工具执行失败：命令 local.exec.command 不在执行站命令白名单内，拒绝执行（挂载位置复核）
```

紧接着的下一条才变成「租约 … 未登记」。更硬的现场：`tree.agent.log 12-05 18:06:43.010`
`local.lease.register` 吃到同一句，而 `core.log 18:06:42.953` 正是「下线：注销站点订阅」——**相隔 57 ms**。

### 机制

1. 文案与判据在 `packages/tree_core/lib/src/plugin/execute_mounts.dart:130-134`：`StationPoints.ownerOfCommand(command) == null`
   ⇒ 拒绝。依据的是**核心点位表**（`plugin.*` 7 条 + `station.list/state` + `env.get/refresh`），
   **不是**插件命令表；
2. 同一文件的 `mountInto` 是个 `for (command in station.commands)` 循环——核心挂载把自己挂到了
   **插件自建站的每一条命令**上（`StationHub._attach` 对**每个** `ExecuteStation` 都回调 `onExecuteStation`，
   `stations.dart:924-932`），可它的 `_handle` 只认点位表 ⇒ 对 `local.exec.command` 这类**恒为拒绝**；
3. 平时被插件自己的 `plugin.<id>` 挂载压住（`plugin_bus.dart:4985` `priority: 100`）；
4. 热重启走 `hotRestart → _disconnect`，`_disconnect` 里 `_releasePluginExecutors(pluginId)`
   （`plugin_bus.dart:6534-6541`，`unmount('plugin.$pluginId')`）把插件挂载摘掉 ⇒ **核心那层假挂载浮上来**；
   新一世 `station/register` 重挂之前，所有命令都撞到它。核心启动期（`core_server.dart` 铺落盘执行站）也有同源窗口。
5. `restartBuffer` **只覆盖站点投递**（`plugin_bus.dart:5276` 的 `_isKeepaliveWindow` → `restartBuffer.push`），
   `station/command` 这条链没有同类缓冲 ⇒ 窗口里的命令连排队机会都没有。

本地最小复现（纯进程内，`.tree/<agent>/.self/sub/s2/probe_whitelist.dart`）：插件挂载在 ⇒ 命中插件；
`unmount` 后 ⇒ `mount=core.execute.local.exec.command`、文案逐字一致、`code=unknown`。

### 修复（2026-12-06）

- **C1（纠错）**：`execute_mounts.dart` 的 `mountInto` 对 `StationPoints.ownerOfCommand(command) == null`
  的命令**直接跳过**（判据与 `_handle` 的白名单复核同一个函数）——核心挂载不再冒充插件命令。
- **C2'（治本，等价于候选里的 C2 但更省）**：不新造命令队列，复用既有原语——
  ① `_forwardStationCommand` 在宿主不在/已关且 `_isKeepaliveWindow` 成立时，
  `await _awaitLifecycleSettled(pluginId)` 后重投一次（与插件工具那条判据逐字同源，等**事件**不等时长）；
  ② 热重启路径 `_disconnect(keepExecutorMounts: true)` **先不摘挂载**，新一世用同一个 `mountId` 原地替换；
  ③ 真落到 stopped/failed 时在 `_setLifecycle` 里补摘（幂等），避免"永久压住核心实现"。
- 失败文案同时带上不可用原因（`插件 X 未运行，命令未执行（正在 booting（第 N 代还没就绪）…）`）。

### 验证

- `dart analyze` 零 issue；`test/plugin_mount_station_test.dart` 新增一条「核心挂载只挂点位表命令」用例：
  **撤掉 C1 守卫即红、装回即绿**（红检已实测）；
- `test/plugin_hot_restart_exec_command_test.dart` 新增**窗口期**用例（真插件进程 + 真站点中枢 +
  `--hello-delay 800` 把窗口拉宽，在窗口中间真发一条命令）：**撤掉 C1+C2' 即复现原始症状**
  「命令 local.file.read 不在执行站命令白名单内，拒绝执行（挂载位置复核）」，装回即绿；
  同时断言换代后命令继续可用（挂载被新一世原地替换，没留下第二条）；
- `packages/tree_core` 全量两轮各 **727 通过 / 2 跳过 / 1 失败**，两轮失败**不是同一条**
  （`plugin_config_api_test` 400 vs 200、`file_store_test` 临时目录删除 errno=145），单跑均绿
  ⇒ 属既有并发/Windows 抖动，与本改动无关。

### 遗留

- 核心改动要**重建桌面应用并重启**才生效（插件成品与此无关）。

### 未确认

- 15:20:29.166 那条是"工具结果写入时刻"还是"发出时刻"（该会话没有 `messages.jsonl`，结果未落盘）；
- `core.log 15:20:07` 收到**空 code** 与当前源码 `local_executor_plugin.dart` "必带 code" 不符
  ⇒ 那一秒在跑的产物可能不是本树源码，不作结论。

---

## #73 本机 `taskkill /T /F` 收尾慢：kill 发起到进程真退 0.3~0.7s，`process.exitCode` 更晚（4.7~5.1s）

**状态**：**未查**（2026-12-06 侦察时顺带观测到，只登记现象与复现线索）。
**影响**：`local_executor` 的「取消 / 工具关停 / 软超时收尾」都靠 `taskkill /PID <pid> /T /F`；
若这条命令本身就要几百毫秒、而 `exitCode` 要四五秒才到，会表现为**取消看起来"卡住"**、
软超时转后台的判定变慢，也可能放大 #71 的收尾窗口（hook 的 `closeSink` 要等 `exitCode`）。

### 现象（实验证据）

S1 的对照实验（`.self/sub/s1/logs/killbulk`，脚本 `s1_parent.dart` mode `hold_bulk`，kill 点 700ms）：
三轮都是 `taskkill` 返回后进程迟迟不退——

```
[iter 0] exit@5139 ms (code=1) | atExit: outDone=1 errDone=1 | closeMode=old flush=5ms
[iter 1] exit@4930 ms (code=1) …   [iter 2] exit@4696 ms (code=1) …
```

即：kill 命令在 700ms 发出，`exitCode` 却在 **4.7~5.1s** 才完成；期间两路输出已经 `onDone`
（所以 #71 的 bound 竞态没被这条路径触发，这正是当时把 `taskkill` 排除掉的原因）。

### 待查方向

1. 是不是 `taskkill /T` 在**进程树里还有孙进程**（`pwsh → dart/flutter`）时必须逐个等；
2. 是不是 Windows 上 `Process.kill` 与 `taskkill` 混用导致句柄释放滞后；
3. 与「长命令收尾慢 / 取消后仍跑几秒」的现场是否同源（若同源，应改走 Job Object 或
   `TerminateProcess` + 单独的等待判活，而不是依赖 `taskkill` 的返回）。

### 复现

`dart test/fixtures` 无关；用 S1 留下的脚本即可（脚本已随报告保留在 agent 私有目录
`.tree/<agent>/.self/sub/s1/`，306MB 的探测输出已删）：

```
dart .tree/<agent>/.self/sub/s1/s1_parent.dart hold_bulk old 3 700 <输出目录>
```

---

## #74 UI 渲染语法清单跨插件传递：`自建广播站 + station.state` 这条路今天走不通（留给将来动站点协议时参考）

**状态**：**已侦查，本期不采用**（2026-12-12）。UI 渲染语法清单改走"数据根文件"
（UI 写 `<数据根>/config/ui_render_syntax.json`、`tree.agent` 读），见
[architecture.md §8.1](architecture.md) 的提示词资产表。本条只登记**站点通道**的
现状与阻塞点——将来若要给 UI → agent 开一条**动态**数据面，从这里起步。

**为什么会有这条**：UI 渲染支持的 Markdown / LaTeX 语法，唯一真源在 UI 插件
（`tree.ui.default` 的 `block_parser.dart` / `inline_parser.dart` / `latex_parser.dart`）。
把它抄进 `tree.agent` 的提示词代码就是硬编码（渲染器一改就漂）。要"UI 留接口、
agent 取用"，先得看清两边**各自被允许做什么**。

### 三边通道的实测对照（2026-12-12 逐条核过源码）

| 能力 | UI 插件（`runtime: ui`，WS） | stdio 插件（如 `tree.agent`） |
| --- | --- | --- |
| 下 `station/command` | ❌ 协议禁止（`docs/plugin-development.md` §6.5.2） | ✅ |
| 订阅站点 | ⚠️ **只允许广播站**；中转/执行/收集一律拒（`station_ws_bridge.dart:722` 起） | ✅ |
| 注册自建站 | ⚠️ **只允许 `kind=broadcast`**（`station_ws_bridge.dart:891` 起） | ✅ 任意 kind |
| 触发自建站 | ✅ 只能触发**自己注册**的广播站（`station_ws_bridge.dart:1113` 起） | ✅ |
| 申报 `plugin.capability.define` | ❌ 收集站对 WS 不可订阅 | ✅ |
| 申报 REST 委派路由（`system.collect.api.routes`） | ❌ 同上 | ✅ |
| 读写数据根文件 | ✅ `TREE_DATA_ROOT`（`ui_host.dart:103` 注入；`core_attachment.dart:31/88` 读取） | ✅ `AgentDataPaths.root` |
| 调核心 REST | ✅ 有 `TREE_CORE_URL` + `TREE_CORE_TOKEN` | ❌ **hello 不给端口/token**（`plugin_host.dart:164-172` 只有 `protocol`/`core_version`/`plugin_id`/`resume_dump_id`） |

### 想走的那条路（未采用）：UI 注册广播站，`config` 里带清单，agent 用 `station.state` 读

```
UI:  station/register {kind: 'broadcast', name: 'render_syntax', shared: true,
                       allowed_plugins: ['tree.agent'],
                       readme: '…', config: {blocks: [...], inlines: [...], latex: {...}}}
agent: station/command('station.state', {station_id: 'plugin.tree.ui.default.broadcast.render_syntax'})
       → 回包 station.config 里就是那份清单
```

**阻塞点（三处，都要动才成立）**：

1. **UI 注册自建站时不带 scope**：`station_ws_bridge.dart:992-1001` 构造
   `BroadcastStation(...)` 没有 `scope` 参数，于是站点的 `scope.team_id` 恒为空串
   （`station_instance.dart:30` 的默认 `const StationScope()`）。
2. **`station.state` 的可见性因此判负**：`plugin_bus.dart` 的 `_stationVisibleToTeam`
   只在三种情况下放行——`builtin == true` / `subscribers_by_team` 含该 team /
   `scope.team_id == team`。UI 自建站三条全不满足 ⇒ agent 查它会被回
   「站点 X 不属于 team Y：插件自建站只对它的订阅者所在 team 可见」。
3. **绕过办法只有"先订阅"**：agent 先 `station/subscribe` 到那个广播站（要
   `shared: true` + `allowed_plugins` 放行），站点的 `subscribers_by_team` 才有该 team，
   `station.state` 才读得到。但 `tree.agent` 今天**一个站都没订过**——要新接订阅通道
   并处理 `station/request` 下行（`_kit` 只给了 `station/subscribe` 常量，没有订阅管理），
   为一份静态清单引入"注册时序 + 订阅建立 + team 归属 + 下行处理"四个活动部件。

### 将来真要打通，动的应该是协议层（按代价从低到高）

1. **让 UI 的 `station/register` 接受 `scope`**（WS 桥补一个字段 + `BroadcastStation`
   透传）：自建站从此能自证 team，`station.state` 立刻可用。改动面小、语义正。
2. **或让 `_stationVisibleToTeam` 认 `allowed_plugins`**：被显式列入白名单的插件
   视为可见（现在白名单只管"能不能订阅/触发"，不管"能不能看"）。
3. **给 stdio 插件下发核心端点**（`plugin_host.dart` 的 hello 参数加
   `core_url`/`core_token`）：插件就能直接 `GET /api/meta` 读聚合面。**代价最大**
   （等于把核心 REST 面开给所有插件），除非有别的强需求，不建议。

### 什么时候会真的需要它

数据**动态**变化时——例如"用户刚在设置里关了公式渲染 / 切了 Markdown 方言"，
需要 UI 主动推给 agent 并让提示词随之更新。静态清单（本期）用文件足够；
动态面才值得上站点。

### 参考

- 侦查与三条路线对照：`docs/pluginization/` 待落档（方案稿在
  `.tree/<agent>/.self/plan/recon-first-input-and-responses-prompts.md` §7）。
- 站点可见性判据：`packages/tree_core/lib/src/plugin/plugin_bus.dart`
  的 `_stationVisibleToTeam`（`station.state` 与 `station.list` 共用）。
- 站点快照字段：`packages/tree_core/lib/src/plugin/station_instance.dart` 的 `describe()`。

---

## #75 「输入」在相邻两跳间严格交替（一份上下文两个数），且唯一能定性的日志从未落盘

**状态**：已修（2026-12-12）：`LlmAgentEngine` 的 `log:` 接上 + 日志补三项定性量 + 两条门禁。

### 现象（现场）

用户看「本轮调用列表」问："为什么 responses 调用输入长度差距这么大"（4 条：442,724 / 797,803 /
444,190 / 799,812）。起初容易当成"某几跳异常"或"用户在比对不同任务"——都不是。

`usage.jsonl`（会话 `ses_1797068966743_7ac043_c`，`source=turn` 全量 500 条）逐条排开：
**相邻两跳的比值只取两个值**——上跳中位 `1.808×`、下跳中位 `0.556×`，两档**各自单调增长**
（差额从早期 ~2 万拉到 23:51 的 35.7 万）；同时**两档 `cached ≈ input − 1~3k`**
（即两份前缀各自都几乎满命中）。⇒ 不是"某跳出错重发"，而是**一份上下文被两个数表示**。

同一 agent 的另一个会话（`ses_1797068548896_ec82f9_1`，差额约 10 万）逐条同构 ⇒ 机制性，与内容无关。

### 根因（2026-12-13 更正：此前两条都不完整，第 1 条是错的）

> ⚠️ **本节已作废，看下方「2026-12-13 真根因」**。原判断"大档=全量重发、小档=增量窗口"
> 只解释了"两个数不同"，没解释"为什么会交替"；而且把成因归给"压缩 / handover 清链"
> 是错的——现场没有任何压缩/裁剪日志，真正原因是**端点根本不支持增量**。

1. ~~两档的成因＝增量链的状态差异~~（错，见下）
2. **"为什么查不出到底是哪一种"**＝**这条日志从来没落过盘**。`llm_session.dart` 里那行
   `请求已发出：… 增量=…（previous_response_id=…）` 是为"会话失声"专门加的，但
   `agent_runtime.dart` 构造 `LlmAgentEngine` 时**没传 `log:`**，于是引擎与会话里
   所有 `log?.call(...)` 全静默（同批失踪的还有"previous_response_id 已失效，退回全量重试"、
   "上下文超出预算，已裁掉最早的 N 条"、"token_scale 已刷新"）。排查时只能靠 `usage.jsonl` 反推。

### 2026-12-13 真根因：端点结构性不支持 `previous_response_id`，而代码认不出、永不认输

**用户追问点破的方向是对的**（"增量链不会把全量上下文给打进去了吧"）——问题不在计费口径，
而在**那条"增量"请求压根没成功**，它被回退层改成了 **chat** 重放，而两种协议发的字节不同。

#### 证据 1：端点明确拒绝，且是全部回退的唯一原因

```
responses 端点失败，回退 chat/completions：HTTP 400
{"type":"error","error":{"type":"invalid_request_error",
 "message":"previous_response_id: requires a native Responses target;
            portable routing requires the full conversation in input"}}
```

统计（同一进程日志）：**增量请求 14 次 / 全量请求 15 次 / 回退 chat 14 次**，该文案出现 14 次
（`Group-Object` 后只有一个变体）⇒ **每一次增量都被拒，一次都没成功过**。

#### 证据 2：逐跳交替时序（07:24–07:29，连续 6 个周期）

```
07:24:41  turn=0  链=full    → responses 成功，返回 resp_xxx
07:25:43  turn=1  链=增量     → 400 拒绝
07:25:43          ── 回退 chat（发全量）→ 成功，但 chat 不带 responseId
07:26:39  turn=2  链=full    → 链已空，发全量 → responses 成功，返回新 resp_xxx
07:27:01  turn=3  链=增量     → 400 拒绝
07:27:01          ── 回退 chat（发全量）
07:27:22  turn=4  链=full   ...
```

#### 证据 3：为什么链从不停用

| 判定 | 作用 | 命中本文案 |
| --- | --- | --- |
| `looksLikePreviousResponseNotFound` | 清链、退回全量重试一次 | ✅ 命中 |
| `looksLikeUnsupportedResponseChain` | `chain.disable()` 永久停用 | ❌ **不命中**（只认 `unsupported`/`unknown`/`not support` 等词） |

更关键的是：走 `FallbackLlmTransport` 时这条 400 **根本到不了 `LlmSession`**
——回退包装先捕获、改用 chat 重放，于是 `disable()` 永远没机会被调用。
⇒ 每次失败都被"清链 + 回退"消化掉，`available` 恒为 true，**每两跳重犯一次**。

#### 证据 4：模型目录（为什么这是结构性不可能）

`https://opencode.ai/zen/go/v1/models` 里 `deepseek-v4.1-flash` 的原文：

```json
"api": {"chat-completions": {"compatibility": {"reasoning_field": "reasoning_content"}, ...}},
"recommended_api": "chat-completions"
```

对比原生 Responses 模型（`gpt-6-luna` / `grok-4.x` / `muse-spark-*`）：

```json
"api": {"responses": {...}}, "recommended_api": "responses"
```

⇒ deepseek 在 Go 网关里**没有原生 `/responses` 车道**，它的 `/responses` 请求只能被
**翻译**成 chat/completions 转发；翻译路由承载不了服务端响应链，故 `previous_response_id`
在这个模型上**永远不可能成功**。这也正是报错文案 "requires a native Responses target" 的含义。

#### 证据 5：两个数差近一倍的真因（更正）

**不是**"增量请求把服务端已存上下文计入了 input"（那个请求根本没成功，`cached` 为空即证）。
真相是两跳走了**两种协议**，而它们对思考正文的处理相反：

| | responses（`链=full` 那跳） | chat 回退（`链=增量` 那跳实际走的） |
| --- | --- | --- |
| 思考正文 | `_inputItems` **不输出** `reasoning_content`（注释写明：Responses 用加密 reasoning item，明文回传会 400） | `toWire()` **输出** `reasoning_content`（`thinkingTurn` 为真，键恒在） |
| 历史思考量 | 不计入 | **每跳全量重发** |

该会话上下文按 kind 拆：`thinking` 占 **137 万字符（≈47 万 token）**，几乎与 tool 结果同量级
⇒ chat 那跳（~40 万）≈ responses 那跳（~19 万）× 2。这正对应 known-issues #1 早就记过的代价
「回传会把思考每轮重发（现场会话 ≈ +173k 输入 token）」。

也顺带解释了 12 日那个"差额从 2 万一路涨到 35.7 万"：思考正文只增不减地累积，
chat 前缀因此比 responses 前缀涨得更快。

### 修复

- `agent_runtime.dart`：`LlmAgentEngine(..., log: mediaLog)`（`mediaLog` 就是同作用域的
  `stderr.writeln('[tree.agent] …')`，与 `visionResolver` / `mediaResolver` 共用同一个）。
- `llm_session.dart` 那行日志补三样**足以定性**的量（原来只有条数，对不上 token）：
  - `agent=` / `session=`：多会话并发时日志必须能归到会话（否则锯齿对不上号）；
  - `字符=`：`request.contextChars()`（= token_scale 学习的分子口径），除以 `token_scale`
    ≈ 本跳 prompt 的预期值，与端点真值一比就知道差在哪；
  - `链=full` / `链=增量 N/M 条（previous_response_id=…）`：**直接判据**。
    另外外层套了 `if (log != null)`，不接日志时不白算字符数。
- 门禁 `llm_session_test.dart` 两条：首跳必须 `链=full` 且带 `agent=`/`session=`/`字符=`；
  第二跳必须 `链=增量 1/4 条（previous_response_id=resp_1）`；以及"不接 log 也要照常跑完并推进链"。

### 修复后实测（同机、同模型，2026-12-13 07:14~07:16）

日志与 `usage.jsonl` 用 `duration_ms` 反推起点严格配对（时间戳有秒级截断，不能靠肉眼对）：

| 日志 | 字符 | 链 | 端点 prompt | cached |
| --- | --- | --- | --- | --- |
| turn=0 | 998,357 | **full** | 166,812 | — |
| turn=1 | 1,003,062 | 增量 | 356,922 | — |
| turn=2 | 1,004,438 | **full** | 169,252 | 166,784 |
| turn=3 | 1,006,492 | 增量 | 358,697 | 356,864 |
| turn=4 | 1,010,741 | **full** | 170,311 | 169,216 |
| turn=5 | 1,011,326 | 增量 | 361,247 | 358,656 |

**结论（上一版判断错误，此处更正）**：上一版把这张表解释成"计费口径不同"——
说该端点对增量请求会把服务端已存上下文一并计入 `usage.input_tokens`。**这是错的**：
那张表里 `链=增量` 的跳根本没有成功（日志显示它每次都 400 并被回退 chat），
`cached` 为空/偏低正说明它换了一条路。正确解释见上方「证据 5」：**两跳走的协议不同**，
chat 会带明文 `reasoning_content`、responses 不带 ⇒ 同样的本地上下文，chat 多出近一倍输入。

### 2026-12-13 修复（针对真根因）

1. **判定补齐**（`looksLikeUnsupportedResponseChain`，已抽到新文件 `llm_chain_support.dart`）：
   除参数级 `unsupported`/`unknown`/`not support`，再认**路由级**措辞
   `native responses target` / `portable routing` / `native responses`。
2. **让失败真的能到达判定**（这条是关键，光改判定没用）：`FallbackLlmTransport`
   遇到**链类错误**（`looksLikeUnsupportedResponseChain` 或 `looksLikePreviousResponseNotFound`）
   时**不再回退 chat**，而是原样交给 `LlmSession` —— 否则回退会把错误吃掉，
   `chain.disable()` 永远没机会执行。判定函数因此独立成文件，避免两个消费方循环依赖。
3. **日志可见**：请求行补 `响应链=已停用`（停用后一眼能看见）；回退行补
   `session=` / `model=`（否则分不清哪个会话哪一跳走了 chat）。
4. **门禁**：
   - `llm_chain_support_test.dart`（11 条）：现场原文必须命中；没点名
     `previous_response_id` 的普通 400/503 一律不算；"不支持"必须同时算"失效"
     （否则会话根本进不到 `disable()` 分支）。
   - `llm_fallback_transport_test.dart`（+3 条）：路由级拒绝 ⇒ 不回退、原样透传；
     `not found` ⇒ 同样透传；**普通 503 仍照旧回退**（新规则不能把普通故障也扣下来）。
   - `llm_session_test.dart`（+1 条端到端）：喂端点原文 ⇒ `chain.available == false`、
     同轮退回全量重试一次、日志含"已停用增量上下文"、用户看不到 `AgentError`。

### 遗留

- **试错粒度是「每会话一次 + 重启后不再试」**（2026-12-13 用户拍板，此处更正）：
  `UnsupportedResponseChain` 命中后调用 `ResponseChain.disable()`，而 `available` 是
  **实例**字段、实例由 `LlmAgentEngine._responseChains` 按 `agentId|sessionId` 存
  ⇒ 一次失败只停用**本会话**；别的会话（含之后新建的）拿到的是一条全新链，
  `available` 重新从 true 开始，于是**每个会话都会在开始时试一次**增量。
  代价＝每会话一次 400 往返（被拒请求**不产生 usage**），换来"端点将来支持了 /
  换成原生 Responses 模型"能立刻被新会话用上，无需重启。
  支撑细节：`checkpoint()` 里 `if (!available) { clear(); return; }` ⇒ 停用后即使
  全量跳成功返回新 `responseId` 也**不会重建链**，"之后全走全量"才成立。
  ⚠️ 前提是链类错误能到达 `LlmSession`（见上文第 2 条：`FallbackLlmTransport` 必须
  透传而不回退 chat），否则会退化成"每两跳试一次"。
- **重启后不再试（必须落盘）**：用户随后补的边界。理由是成本结构完全不同——
  会话内首次试错时上下文刚起步（几千字符），而**重启后续跑**可能已经很长：
  实测 `ses_1797090595078_2332b9_7e2` 第 5 世首跳就是 **1,422,035 字符**
  （≈49 万 token），这一次被拒与新建会话差两个数量级。
  实现：`ChainUnsupportedMark`（`<data>/<agent>/<session>/chain_unsupported.json`，
  记 `model_key` + `at`）。`disable()` 时写盘；引擎建链时先查盘，命中 ⇒ 直接
  `disable()` 并发全量。按 `modelKey`（`modelId|baseUrl`）比对，换原生 Responses 模型
  就重新获得试错机会；坏文件/空文件一律当未标记（宁可多试一次，不因读盘问题永久关掉能力）。
  门禁：`test/chain_unsupported_mark_test.dart`（6 条）+ `llm_agent_engine_test.dart`
  两条端到端（标记命中⇒首跳全量；modelKey 不同⇒仍试增量）+ `llm_chain_trial_scope_test.dart`（4 条）。
- 该端点是否**部分模型**支持原生 Responses，只核对了模型目录的 `api`/`recommended_api` 字段，
  未逐个实测。
- **真机未验证「每会话试一次」**：当前配置 `if_response_chain` 已被用户关闭，链压根不建
  （实测 08:05 之后 26 个请求、增量 0、回退 0）。要验证需临时打开该开关跑一轮，
  期望看到：会话首个增量跳出现 `拒绝响应链` + `已停用增量上下文`，其后该会话全是 `链=full`。
- 「chat 回退导致上下文翻倍」这条仍值得单独优化：模型 `thinking` 开着时，
  chat 路径会把整份历史思考重发（known-issues #1 的老代价），与本次的链问题相互独立。

---

## #76 全局系统提示词搬家：从「每 agent 的工作空间文件」到「数据根一份用户数据」

**状态**：已修复（2026-12-13；tree.agent 925 通过、tree.ui.default 相关 15 条通过、两者 analyze 0 issue）

### 现象（这是一个"设计债"，不是崩溃）

1. **改了出厂提示词，老工作空间不生效**：`defaultSystemPromptSeed` 只播种，已有
   `.self/system_prompt.md` 是用户文件、不覆盖 ⇒ 修提示词的收益到不了存量 agent
   （此前一直被记成"#5 式的已知限制"）。
2. **它是 agent 私有状态，卸载就没了**：文件在 `.tree/<agent>/.self/` 里，而它本质是
   所有 agent 共用的行为约定，被放进了"私人抽屉"。
3. **每 agent 一份，改 N 次**：5 个 agent 就要改 5 遍才能改一致。

### 根因

存储位置选错了层级：把「所有 agent 共用的约定」存进了「某个 agent 的私有目录」。
后续所有别扭（不覆盖用户文件、只能靠"重置"、迁移逻辑）都是这一条的派生。

### 修复（用户 2026-12-12 拍板 P5/P6/Q1/Q2）

- **位置**：`<数据根>/config/system_prompt.md`，**所有 agent 共用一份**
  （`settings/global_prompt_file.dart`；原子写 + `.bak.<n>` 备份）。
- **两层**：全局一份 + 每 agent 的 `agents/<id>.yaml` 的 `system_prompt`（追加，入口不动）。
- **前后槽**：文件里的 `<!-- tree:env -->` 把内容切成两半，**环境信息**（平台 / 模式 /
  工作空间根 / 数据根，代码现算）插在中间。为什么必须这样：环境是动态的，
  不能塞进用户编辑的静态文本，但又必须排在"安全规则"与"指南"之间。
  用户删掉标记 ⇒ 整份当"前槽"、环境段退到最前（可读降级，不报错）。
- **七段拼装**：见 `docs/architecture.md` §8.1。
- **迁移**：首次预热扫描旧位置，**只迁非出厂内容**（判据见 `#78`：认**历史各版**
  出厂种子，不只认当前那版），出厂模板不迁——迁了就等于把旧出厂文本冒充成用户内容，
  从此跟不上代码。旧文件留 `.bak.<n>`，**不删**。全局文件已存在时绝不覆盖。
- **编辑入口**：设置页「Agent」分类（`GlobalPromptCard`），REST
  `GET/POST/DELETE /api/settings/system-prompt`。

### 一条踩过的坑（记下来免得后人重犯）

新增设置分类要**加在分类表末尾**。我一开始把「Agent」插在「模型」前面，
`settings_nav_test` 里三条断言（`contentIndex == 3` / `== 6`、chip 行的下标）
当场红——分类位置是既有导航测试和用户肌肉记忆的一部分。

### 不动的东西

`agents/<id>.yaml` 的 `system_prompt`（每 agent 追加）保持原样；`.tree/<agent>/.self/`
仍是个 agent 的私有状态目录（规范、计划笔记、超长工具结果落点），只是**不再放全局提示词**。


---

## #77 系统提示词种子章节重复 N 遍：旧版出厂种子被当成「用户内容」逐份追加进全局提示词

**状态**：已修复（2026-12-13；tree.agent 948 通过、analyze 0 issue；数据面已清理并实测拼装）

### 现象

模型看到的 system prompt 里「角色权威与行为准则 / 执行范式 / 安全与边界护栏 /
需求 → 工具路由 / 临时员工使用策略 / 进度管理纪律 / 工具反馈 Warning」这七段
**重复了 5 遍**，提示词总长 30 979 字符（正常应约 7 000），其中约 21 000 字符是
同一段文本摞了 5 次。

### 根因（两处叠加）

1. **判据太窄**（主因）。`SystemPromptStore.migrateLegacyIfNeeded` 判「这份旧文件是不是
   出厂模板」时，除 `## Spec 维护` + `spec select` 那条老特征外，只做一件事：
   **与当前 `defaultSystemPromptSeed` 逐字比对**。而种子在 2026-10-25 ~ 12-13 之间改过
   **6 版**，旧位置文件里躺的是**当年**写下的出厂内容 ⇒ 任何一版旧种子都认不出，
   全被判成「用户自己写的」。
2. **追加无去重**。判成用户内容后就 `current + '\n\n' + text` 逐份追加。5 个 agent
   （1 个本项目 + `E:\programs\RadiPPT` 工作空间里的 4 个）各存着一份**逐字相同**的
   11-29 版出厂种子（9881 字节 / 4214 字符），于是全局文件里出现了 5 份同样的文本。

**证据链**：`logs/plugins/tree.agent.log:14958`（2026-12-13T20:57:14）一条迁移日志里
5 个「已迁移」+ 6 个「未迁移（仍是出厂模板）」；5 个被迁文件逐个核对与
`git show 4b974ca:...prompt_store.dart` 的种子正文**逐字相同（4214 字符，sha256
`52e2714…`）**；它们在写入路径上只有 `migrateLegacyIfNeeded` 的追加分支能产生。

### 修复

- **判据改成分层**（`prompt_store.dart`）：
  - `isFactorySeedVersion()`（**严格**）：文本 sha256 落在 `kFactorySeedSha256`
    白名单（历史 6 版 + 当前），或命中 Spec 旧模板特征。用于「要不要**覆盖**」——
    覆盖会丢内容，所以不做任何结构推测。
  - `isFactorySeed()`（**宽松**）：严格判据 + 结构骨架兜底（`kFactorySeedShapes`
    五个章节全在，且长度 ≤ `kFactorySeedMaxLength`）。用于「要不要**迁进**全局提示词」
    ——迁移的代价是不可逆污染全局文件，漏迁一份真用户内容只是少迁一次，代价不对等。
- **迁移加同内容去重**：`current.contains(trimmed)` 就跳过不写盘，并在
  `PromptMigration.reason` 里写明「内容与已有的全局提示词逐字相同，不重复追加」。
- **指纹表必须含当前种子**由测试钉住：改了种子忘登记会红，避免下次重演。

### 验证

- `test/prompt_store_test.dart` 新增：旧版种子（真实 11-29 版夹具，4214 字符）不迁、
  5 份同内容只落一次、旧种子 + 真用户内容只迁后者、指纹表自洽、种子自带标记。
- 真实数据根实测：七段各 1 次，总长 30 979 → 7 018 字符。

### 清理（数据面）

- `config/system_prompt.md` 备份为 `system_prompt.md.before-dedupe.<时间戳>`
  （49 408 字节），随后写成单份当前出厂内容（9 980 字节 / 99 行）。
- 5 个旧位置文件改名归档为 `system_prompt.md.legacy-factory-<日期>`（不删）。

---

## #78 `<!-- tree:env -->` 标记被 `stripHtmlComments` 一并剥掉：前后槽切分从未生效

**状态**：已修复（2026-12-13；回归测试钉住）

### 现象

文档（`architecture.md` §8.1）说系统提示词分「前槽 / 环境段 / 后槽」三段，前槽后槽
由 `<数据根>/config/system_prompt.md` 里的 `<!-- tree:env -->` 切分。实际**永远切不开**：
环境段被排到用户填写内容**之后**（现实中表现为那一大坨 5 份重复内容整体当"前槽"，
环境段被挤到最末）。

### 根因

`PromptStore.cached()` 交给拼装层的是 `stripHtmlComments(text).trim()`，而
`stripHtmlComments` 的正则 `<!--[\s\S]*?-->` **把 env 标记也当普通 HTML 注释剥掉了**。
于是 `systemPromptWithWorkspace` 拿到的文本里根本没有标记，`splitGlobalPrompt`
一律走 `split: false` 的降级分支。另外出厂种子本身也**不带**这个标记，所以即便注释
没被剥，首次播种出来的文件也无从切分。

### 修复

- `stripHtmlComments` 先把 `kEnvMarker` 换成哨兵再剥注释、剥完换回；
  标记由 `splitGlobalPrompt` 在切分时去掉，**模型仍然看不到它**
  （`workspace_prompt_test` 里「标记本身不许漏给模型看」那条继续成立）。
- `defaultSystemPromptSeed` 在「安全与边界护栏」之后、「需求 → 工具路由」之前
  插入 `<!-- tree:env -->`，与 §8.1 的段序（③安全规则属前槽、⑤⑥⑦指南等属后槽）对齐。

### 验证

- `prompt_store_test.dart`：`stripHtmlComments` 保标记、种子自带标记、种子切分后
  前槽含「安全与边界护栏」且不含「需求 → 工具路由」。
- 真实数据根实测：段序 `安全护栏(3507) < 环境信息(3885) < 工具路由(4040)`。
