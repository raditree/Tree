# LLM 调用迁移到 Responses 协议（本期增量）

> 目标：在**不改动现有 chat/completions 路径字节**的前提下，新增 `protocol: responses`
> 端点支持；按 Responses 协议重排请求/流式事件/工具结果；Responses 失败时**自动回退
> chat/completions**，并留下可排查日志。
>
> 范围：`tree.agent` 插件的 LLM 层（传输 / 编解码 / 会话 / 引擎）与模型池协议允许值；
> UI 的协议选择随模型编辑器一并补齐。核心进程、协议包、产线插件不受影响。

## 1. 切片

| 切片 | 内容 | 门禁 |
| --- | --- | --- |
| R1 协议接线 | `protocol=responses` 常量与校验；传输按模型协议选择；目录探测放行 | `dart analyze` + `domain_settings_test` |
| R2 编解码 | `ResponsesCodec`：`/responses` 端点、`input`/`tools`/`reasoning` 请求体、流式事件解码 | `responses_codec_test` |
| R3 回退 | `FallbackLlmTransport`：Responses 未产出任何事件即失败 ⇒ 回退 chat，记日志；已产出则不回退 | `llm_fallback_transport_test` |
| R4 工具媒体 | Responses 下工具结果图片写进 `function_call_output.output`（文本 + `input_image`/`input_file`），不再追加额外 user 消息 | `llm_session_test` / 引擎历史回放测试 |
| R5 设置面 | 模型编辑器 chat 类型可选 `openai` / `responses`，编辑时只读 | UI 测试 / analyze |

## 2. 协议映射（字段对照）

### 2.1 端点

- chat：`{base_url}/chat/completions`
- responses：`{base_url}/responses`
- 两者都遵守“`base_url` 已含该路径时不再重复拼”。

### 2.2 请求体

| 通用字段 | Responses 线形态 |
| --- | --- |
| `model` | `model`（同值） |
| `messages` | `input: [...]`（见下） |
| `tools` | `[{type:"function", name, description, parameters}]`（**扁平**，不套 `function`） |
| `max_tokens` | `max_output_tokens` |
| `reasoning_effort` | `reasoning: {effort: ...}` |
| `temperature` | `temperature`（有值时） |
| `stream` | `stream`（恒 `true`） |
| `stream_options.include_usage` | 不需要；用量在 `response.completed/incomplete` 的 `response.usage` |

`input` 逐条映射：

- `system`：`{role:"system", content:"..."}`（保留原有顺序，不合并进 `instructions`）；
- `user`：
  - 无内容块：`{role:"user", content:"..."}`；
  - 有内容块：`{role:"user", content:[{type:"input_text",text}, {type:"input_image",image_url,detail:"auto"}, {type:"input_file",file_id}]}`；
- `assistant`：
  - 正文非空 → `{role:"assistant", content:"..."}`；
  - 每个 `tool_calls` → `{type:"function_call", call_id, name, arguments}`；
  - `reasoning_content` **不回传**（Responses 用加密 reasoning item，普通回传会 400）；
- `tool`：`{type:"function_call_output", call_id, output}`：
  - 无媒体：`output` 为字符串；
  - 有媒体：`output` 为数组 `[input_text?, input_image?, input_file?]`
    （官方 schema 允许 `InputTextContent | InputImageContent | InputFileContent`）。

### 2.3 流式事件

| 事件 | 映射 |
| --- | --- |
| `response.output_text.delta` | `LlmTextDelta(delta)` |
| `response.reasoning_summary_text.delta` / `response.reasoning_text.delta` | `LlmThinkingDelta(delta)`（只取先出现的一个通道，避免摘要与原文重复） |
| `response.output_item.added`（`item.type=function_call`） | `LlmToolCallDelta(index=output_index, id=call_id, name)` |
| `response.function_call_arguments.delta` | `LlmToolCallDelta(index=output_index, argumentsDelta=delta)` |
| `response.function_call_arguments.done` / `output_item.done`（function_call） | 仅在**没有收到过 delta** 时补发完整 arguments；补 id/name |
| `response.completed` / `response.incomplete` | `response.usage` → `LlmUsageEvent`；`incomplete_details.reason=max_output_tokens` ⇒ `LlmFinishEvent('length')`；有 function_call ⇒ `'tool_calls'`；否则 `'stop'` |
| `response.failed` | `LlmFailureEvent`（`error.message`；5xx/无状态码可重试） |
| `error` / 顶层 `error` 对象 | `LlmFailureEvent(retryable:false)` |

工具调用 id 用 `call_id`（不是 item `id`），回填 `function_call_output.call_id` 必须原样带回。

## 3. 工具结果的图像 / 音频 / 视频

- 现有 chat 路径：工具结果只能是文本，图片由会话/引擎在**整批工具结果之后**追加一条
  `user` 消息（`image_url` 内容块）。chat 没有稳定的音频 / 视频内容块，因此**不发送**，
  只给模型一句可核对的说明（不盲目发 `file` 块）。
- Responses 路径：`function_call_output.output` 直接支持内容数组，因此把工具读到的媒体
  挂到**该次调用自己的**结果项上：
  - 会话在途：`ToolOutcome.images` 解析为内容块后写进 `LlmMessage.toolResult.contentParts`，
    不再追加 user 消息；
  - 历史回放：`ref.toolResultImages` 同样挂到对应 tool 结果项；
  - 音频 / 视频：`ToolOutcome.media`（只记 `path/mime/kind/size`，**不揣字节**）在出站时
    由 `WorkspaceMediaFileResolver` 从工作空间现读、上传拿 `file_id`，再以
    `input_file` 挂进结果项；落库只留元数据（`CoreMessage.toolResultMedia`），
    几十 MB 的字节不进会话库。
- 闸门：
  - 图像仍以 `if_vision`（`vision != null`）为准；
  - 音频 / 视频分别以 `if_audio` / `if_video` 为准，且解析器已接线；任一不满足就
    **连字节都不读**，批后补一句「没能作为媒体送进本模型」的可核对说明。
- 媒体**没有内联回退**：拿不到 `file_id`（端点无 Files API / 超限 / 网络错）就如实说明，
  绝不用 base64 撑爆请求体（与图像的内联回退不同）。

## 4. 失败回退

`FallbackLlmTransport(primary=responses, fallback=chat)`：

1. Responses 传输**关闭内部重试**（`retryBackoff = []`），任何失败快速交回；
2. 只有**尚未向上层产出任何事件**且**不是用户取消**的失败才回退；
3. 回退前记一行日志：`responses 端点失败，回退 chat/completions：<原因>`；
4. 已产出增量后失败**不回退**（重放会与已渲染正文并列），如实报错；
5. 回退后的 chat 请求沿用同一份 `LlmRequest`（同一模型、同一上下文、同一工具表），
   传输层内部重试 / 心跳 / 取消语义与现有实现完全一致；
6. 若 chat 也失败，把 chat 的失败原样交给上层。

## 5. 兼容与不变量

- 旧模型（`protocol=openai`）走原 `HttpSseTransport` + `OpenAiCodec`，请求字节不变；
- Responses 只在模型显式配置 `protocol: responses` 时启用；
- 中转站三处改写（`llm.request` / `llm.pre` / `llm.repair`）仍基于 `LlmRequest`，
  协议差异只在最外层 codec 发生；
- `previous_response_id` 增量（§9）**默认关闭**，只有模型显式 `if_response_chain: true`
  才启用；`LlmRequest.messages` 永远保留全量，chat 回退 / 插件改写 / 压缩估算不受影响；
- token 估算 / 上下文裁剪 / 用量口径不变（Responses usage 归一到同一 `LlmUsage`）。

## 6. 推理段（reasoning item）

- 请求：模型 `thinking` 开启时（`LlmRequest.includeReasoning`）带
  `include: ["reasoning.encrypted_content"]` 与 `reasoning.summary = "auto"`；
- 解码：`response.output_item.done` 里 `item.type == "reasoning"`（或 completed 的
  output 兜底）产出 `LlmReasoningItem`，只收带 `encrypted_content` / `content` 的完整项；
- 落库：`AgentReasoningItem` → `ConversationService` 攒到本轮第一条落库消息
  （`CoreMessage.reasoning_items`）；没有可见摘要时也落库，但不发 `msg_start/end`；
- 回放：引擎把本轮所有消息上的推理项收齐，挂到 `LlmMessage.reasoningItems`；
  Responses codec 按 `reasoning` item 原样插到 assistant / `function_call` 之前；
  chat 的 `toWire` 忽略它们（chat 仍回传 `reasoning_content` 正文）。

## 7. MCP 工具返回图像 / 音频

MCP `tools/call` 的 `content` 是类型数组。完整链路：

1. `McpProtocolClient.callTool`：`text` 进正文；`image` / `audio` 保留为
   `{type, mime, base64}`；`resource_link` / `resource` 转可读描述，嵌入图像资源
   也进媒体；base64 不再拼成正文；
2. `mcp` 插件：用 `toolResult(text, media: …)` 返回（`content` 文本 + `media` 数组）；
3. 核心 `PluginHost.callTool`：同时识别 `content` 里的 image/audio 与顶层 `media`，
   归一成 `PluginCallResult.media`，经 `plugin.toolCall` 的 payload 透传；
4. `StationToolRunner._contributedTool`：图像映射成 `ToolOutcome.images`，超过内联
   上限或非图像媒体退化为一句说明；之后由会话按协议出站（Responses 走
   `function_call_output.output`，chat 走批后 user 图像消息）。

已知限制：`resources/read` 的 `blob` 目前仍按文本处理（工具返回的图像已完整支持）。

## 8. 不做

- 不做 WebSocket 模式的 Responses 传输（仍是 HTTP POST + SSE；WS 只用于插件↔核心控制面）；
- 不新增 UI 之外的协议选择入口，不改核心路由。

## 9. 增量上下文（`previous_response_id`，默认关闭）

模型配置 `if_response_chain: true` 且 `protocol: responses` 时启用。

**核心不变量**：链的 `responseId` 对应的服务端上下文，必须等于本地前
`coveredCount` 条消息。因此：

- `LlmRequest.messages` **永远存全量**，另带 `previousResponseId` + `inputStart`；
  Responses codec 只发 `messages.sublist(inputStart)`，chat codec 仍发全量
  （回退 chat 不会丢历史）；
- 每次请求前对本地前 `coveredCount` 条做内容指纹（`chainFingerprint`）；
  压缩 / handover / 历史修复 / 换模型 / 换端点都会让指纹失配 ⇒ 自动发全量并清链；
- 插件整体接管、请求改写、中转站 `pre/repair` 改写后，本跳也退回全量（不再推进链）。

**推进时机**：每条成功响应带 `response.id`（`LlmFinishEvent.responseId`）。
工具调用轮在 assistant 消息加入 `inFlight` 后推进；最终正文轮把最终 assistant
消息也算进覆盖范围——下一轮用户提问因此只发新增的那条。

**错误码与处理**（来源：OpenAI / Azure / Kindo 的 Responses 错误文档）：

| 错误 | 典型形状 | 处理 |
| --- | --- | --- |
| `previous_response_not_found` | 400/404，`param: previous_response_id`，`Previous response with id 'resp_…' not found.` | 清链 → **同轮退回全量重发一次**（不能原样重试）；成功后续新链 |
| `unsupported_parameter` / `unknown parameter` 指向 `previous_response_id` | 400 | `ResponseChain.disable()`：本进程内不再尝试增量，后续全量 |
| `response_not_found` / 响应被 prune / TTL 过期 | 404 | 同 `previous_response_not_found` |
| `context_length_exceeded` | 400 | 走既有压缩重试；链已清空，压缩后全量 |
| 4xx / 5xx 导致本轮失败 | 任意 | 清链（Azure 明确会在失败后驱逐缓存的 previous response） |
| 取消 / 流中断 | — | 清链（没有可信的收尾 id） |
| 回退 chat 成功 | 无 `response.id` | 清链（chat 没有可引用的 Responses id） |

限制：端点必须持久化 Responses（OpenAI 默认 `store=true`）；不持久化的端点会
每轮返回 `previous_response_not_found`，第一次失败后即按上表退回全量/停用。

## 10. 内置工具（`web_search` 等）与「API 调用次数」三口径（2026-12-13 落地）

用户 2026-12-12 拍板：**B2 可声明**（模型配置能勾内置工具，chat 回退显式降级）；
API 调用次数**三口径分开展示**。B3（`mcp_approval_request` 审批流 / `computer` 动作回放）明确不做。

### 10.1 三个口径（**别混用，它们不成比例**）

| 口径 | 定义 | 账本落点 | 与账单的关系 |
| --- | --- | --- | --- |
| ① HTTP 请求次数 | 每发一次 `/responses` 或 `/chat/completions` 算 1 次 | `usage.jsonl` **一行**（`source=turn`）；右栏「调用 N 次」= 行数 | 这是"请求数"，**不是**计费单位 |
| ② 内置工具调用次数 | 服务端在一次请求内跑的内置工具次数 | 同行加法键 `builtin_tool_calls`（0 次**不写键**） | 账单上的工具费按次叠加 |
| ③ 计费 token | 输入（含缓存折扣）/ 输出 | `prompt_tokens` / `cached_tokens` / `completion_tokens` | 未变 |

三者的关系（代码里各自独立，没有任何一处把 ② 折算进 ①）：

- **内置工具不额外算 HTTP 请求**：一次 `/responses` 里模型可以连用多个内置工具，
  请求数仍是 1。内置工具 item **不产生** `LlmToolCallDelta` ⇒ 不进工具批 ⇒ 不 `continue` 回循环。
- **我们的函数工具反之**：每一批都要再发一次请求 ⇒ ① 增、② 不增。
- 所以右栏出现「调用 3 次 / 内置工具 5 次」（②>①）是**合法**的，那正是账单的形状。

`previous_response_id` **不免**历史 input token 计费（官方原文：*"Even when using
previous_response_id, all previous input tokens for responses in the chain are billed as
input tokens"*）——它省的是上行字节与缓存命中率，不是 ③。

### 10.2 可声明（B2）

- 模型池加法键 `builtin_tools: [...]` / `builtin_tool_choice`；老配置没有这两个键 ⇒ 一个都不声明（零变化）。
- 白名单 `kBuiltinToolTypes`（`llm_types.dart`）：`web_search` / `file_search` /
  `code_interpreter` / `image_generation` / `mcp`。`computer` 列进 `kBuiltinToolTypesNotSupported`
  并给可读错误；未知值同样给可读错误（**不静默透传**，否则端点 400 没人解释）。
- `responses_codec.requestBody` 拼 `tools` + `tool_choice`；`tool_choice` 只在有声明时发
  （一个都没声明时发它是无效参数）。
- **接线点**：`llm_agent_engine.dart` 构造 `LlmSession` 时传三件——
  `builtinTools`（仅 responses 协议下给真值）/ `builtinToolChoice` /
  `builtinToolsUnsupportedNote`（协议不是 responses 而用户勾了时给说明）。
  少了这一段，`config` 上的勾选到不了请求里 ⇒ "勾了没生效还没人解释"。

### 10.3 chat 回退的显式降级（不是 400）

模型勾了内置工具但协议是 chat 时：请求体**一个内置工具都不带**，同时给用户一条
`llm_hidden` 提示（看得到、不回灌历史），整轮**只发一次**（工具循环里不刷屏）：

> 本模型走 chat/completions 协议，内置工具（web_search）不可用：它们由 Responses 端点在服务端执行，
> chat 协议没有对应形态，已按「不声明」继续本次请求（不影响对话）。要用它们请把该模型的协议改成 responses。

### 10.4 解码：内置工具 item 与引用

- 识别 `web_search_call` / `file_search_call` / `code_interpreter_call` /
  `image_generation_call` / `mcp_call` → `LlmBuiltinToolEvent`；
  `mcp_approval_request` → `LlmBuiltinToolApprovalRequired`（**只识别并如实降级成一条可读事件**，不做审批 UI）。
- `message.content[].annotations` 的 `url_citation` → `LlmUrlCitation`（数据不丢；当前渲染成
  一条可读提示「标题 + URL」，**不是**正文角标——要变成可点引用得改消息渲染层）。
- `usage.tool_usage` 解析，兼容三族字段名：OpenAI `tool_usage.web_search.num_requests`、
  xAI `server_side_tool_usage_details`、DeepSeek `server_tool_use`。

**零变化路径（端点没回这些 item / 字段时逐字不变）**由四条独立护栏保证：
请求体（空表不进 `tools`）、解码（无 item 不发事件）、usage（同形状）、账本（0 次不写键）。

### 10.5 已知未做（如实记录，别当成"应该已经好了"）

1. **工具卡片**：内置工具目前是一条 `AgentNotice`（`llm_hidden`）而不是可折叠工具行；
   要变成真正工具卡片需在 `conversation_service.dart` 加 `AgentBuiltinTool` 分支。
2. **引用角标**：`url_citation` 落在会话库里，但渲染只是提示文本，不是正文可点角标。
3. **两份白名单**：`kBuiltinToolTypes`（agent）与 `kBuiltinToolChoices`（UI）是两份表，
   跨仓无编译期约束，靠两侧各自测试钉住；加工具时**两处一起改**。
