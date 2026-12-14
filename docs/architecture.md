# 架构

> 面向**改代码的人**。协议细节：[packages/tree_protocol/README.md](../packages/tree_protocol/README.md)；
> 插件协议：[plugin-development.md](plugin-development.md)；团队语义：[team.md](team.md)。

## 1. 进程模型

```
Flutter UI 进程（lib/）                     核心进程（packages/tree_core_cli）
  main.dart → CoreProcessLauncher.start()
    ① 附着模式：TREE_CORE_URL + TREE_CORE_TOKEN
    ② 否则拉起 tree_core（应用同目录 → .output/）
    ③ 读 stdout 首行握手 → 注入 baseUrl + token
  ApiService / WebSocketService ──HTTP+WS──▶ 127.0.0.1:<随机端口>
```

- 核心只监听 `127.0.0.1`，**每次启动都重新生成一次性 token**，只经 stdout 的单行 JSON
  （`CoreHandshake`：`{port, token, pid, version}`）交给父进程；stdout 不放任何其它内容（日志走 stderr）。
- **关窗 ≠ 退出**（默认）：关闭按钮被 `window_manager` 拦下，改为隐藏窗口到系统托盘，核心与在跑的
  agent 任务继续；真正退出走托盘菜单「退出 Tree」或设置页的退出按钮——界面先请核心关闭所有 UI
  窗口，最后一个 UI 进程退出后核心收尾剩余插件并退出（走与 stdin `shutdown` 同一条优雅退出链路，
  超时才强杀，不留孤儿进程），loader 也随之退出。**全部 UI 停用/卸载或从未连上时核心不自动退出**，
  保留 loader 的引导页入口；调试可用 `--keep-core-alive`。托盘装不上时关闭按钮退回"直接退出"。
- **同一数据根只允许一个实例**：UI 在拉起核心**之前**先抢一把回环端口锁（锁键 = 数据根：
  `TREE_HOME`，未设即 `default`），第二个实例握手确认后立刻退出，并请已有实例把窗口叫到前面；
  端口被别的程序占着时照常启动（不因为撞端口把用户挡在门外）。见 `lib/io/single_instance.dart`。
- 核心可执行文件查找顺序：`TREE_CORE_EXE` → 应用同目录 → 向上 8 层找 `.output/tree_core.exe`（开发期）。
  都找不到时 UI 显示**带修复指引**的错误页。

## 2. 核心模块

| 模块 | 职责 |
| --- | --- |
| `CoreServer` | HTTP 路由 + WS 帧分发 + 鉴权（token）+ 路由覆盖度不变量（未实现的路由显式登记为 501） |
| `ConversationService` | `user_message`/`stop` → 落库 + 流式下行；**按 agent×会话**串行链、消息机（`direct` 插入点 / `queue` 排队）、`stop` 级联、`agent_status` 广播。**2026-11 起实际实现在 `plugins/tree.agent`**（核心已无 `agent/` `llm/` `tool/` 目录，下表同） |
| `LlmAgentEngine` + `LlmSession` | OpenAI 兼容 SSE 客户端 + **无轮次上限** 的工具循环；用量累计、上下文压缩、取消粒度。输出契约就是 `Stream<AgentEvent>`，**落库与上行帧全在消费侧**（`ConversationService`）⇒ 整轮可被插件经 `system.relay.loop.run` 接管：循环形状交出去，写侧（落库 / 卡片 / 取消 / 用量账本）仍在核心 |
| `WorkspaceToolRunner` | 工具表组装（内置 + MCP + 插件）+ 工具执行 + 工作空间 IO 缓存与**私有目录分栏** |
| `WorkspaceIO`（`tree_local_exec`） | 本机（`dart:io`）与 SSH 同一接口：读 / 写 / 编辑 / grep / 列目录 / exec / git。**SSH 后端有两条并列实现**：内置 `DartSshTransport`（dartssh2）与 `TunnelSshTransport`（经 `ssh_executor` 插件连目标机 `tree_agent`），由 `sshIoFactory` 选路 |
| `tree_agent`（目标机执行体） | **跑在目标机 Linux 上**的单文件二进制：stdio 行分隔 JSON-RPC 2.0 承接文件读写 / 前台命令 / **托管的**后台命令 / PTY。协议见 [ssh-tunnel-protocol.md](ssh-tunnel-protocol.md) |
| `ssh_executor`（插件，内置） | SSH 执行器的**中转站 =「处理拓展点位」**（2026-10-15 定位重写）：插件订阅内置点位 `ssh.execute`，核心把每次 SSH 操作投成一次 `station/request`（首选路径 `StationTunnelLink`；旧 `tunnel.*` 作兼容层保留，只服务不订点位的旧插件，两条复用同一个 `TunnelSshTransport`）。一次 SSH bootstrap（推 agent + 拉起 + 握手）之后，只用那一条常驻通道转发 JSON-RPC；断线按退避重连，退避耗尽自标 `down`（核心据此回退内置）；`ready` 期间定时 `agent.ping` 保活（20s/10s/3 拍）与"卡死强拆"，重建前按一次性 token 收掉上一世 agent |
| `TreeStore` | 数据根读写：`agents/*.yaml`、`config/*.yaml`、`data/<agent>/<session>/{session.json,messages.jsonl}`，写入走 write-behind 队列 |
| `TeamService` + `MessageDispatcher` | 成员即 agent；创建/审核/移除；派活、广播、`wait_for`；活动日志；失活 fail-closed + 待补发 |
| `SpecService` | 内置规范播种 + 自定义规范扫描 + 索引/已选全文两个快照（进系统提示词） |
| `McpService` | stdio / Streamable HTTP MCP 客户端；懒连接、心跳判活、工具命名空间化 |
| `PluginBus` + 站点体系 | 插件子进程 JSON-RPC；广播 / 执行 / 中转 / 收集四类站点、29 个点位（广播 10 + 执行 3 + 中转 12 + 收集 4；执行站只剩核心自己执行的 `plugin` / `station` / `env` 三族；中转站含 `ssh.execute` 与整轮接管 `loop.run`）|

## 3. 一次会话运行的链路

1. **落库 + 入队**：`user_message` 先写 `messages.jsonl`，再按 `agentId|sessionId` 入链
   （同一会话串行；**不同会话并行**，见 §5）。
2. **构造上下文**（`ConversationService._contextOf` → `systemPromptWithWorkspace`）：
   ```
   [0] system  = 工作空间基础段 + agent.system_prompt
                 + 工作空间软约束 + Spec 索引 + 已选 Spec 全文 + 记忆段（快照重建时刷新）
   [1..n] 历史 = 逐字重建的"实发那一份"（见 §4）
   [last] 本轮输入
   ```
   > 身份段 / 系统架构段 / **UI 渲染能力段**（由 UI 插件申报，见下表）固定排在
   > 工作空间基础段**之前**；UI 渲染能力段未预热 / UI 没申报时用一句"未声明"兜底，
   > 不注入任何具体语法名。
3. **工具循环**：请求 → 流式事件（thinking / text / tool_call / usage）→ 执行工具 → 把结果回灌 →
   下一跳。**没有轮次上限**，只有取消、出错或模型给出最终文本才结束。
4. **下行与落库**：思考段 / 正文段 / 工具卡片各自独立成消息（`msg_start`/`msg_chunk`/`msg_end`），
   增量按刷新帧率攒帧合并；最终文本段挂 usage。
5. **结束**：仍打开的分段收尾 → 该 agent 没有其它在途会话时广播 `agent_status(idle)`。

## 4. 前缀缓存策略（省 token 的关键）

| 对象 | 位置 | 策略 |
| --- | --- | --- |
| 系统提示词 | 消息 `[0]` | **按会话钉住**：只在会话初始化、压缩后、显式失效（改 agent 配置 / 重置工作空间）时重建；中途不重建 |
| 历史消息 | `[1..n]` | 逐字复用"当初发出去的那份字节"（`tool_arguments_raw` / `tool_result_for_model`），不重新推导 |
| 工具表 | 请求体 `tools` 字段 | **每轮现取**（MCP / 插件随时可能上线新工具）；它不进消息前缀，刷新不伤缓存 |
| 超长工具结果 | 工作空间文件 | 门控重定向：完整结果落 `.self/results/`，送模型的只有提示 + 预览 |

配套：压缩发生后系统提示词按新会话状态重建（一次不可避免的换字节），因此压缩**只在阈值触发**时发生，
不做"每轮小修"。详见 [known-issues.md](known-issues.md) 的 #6 / #8。

**token 口径（全局唯一）**：`tokens = ceil(字符数 / token_scale)`，`token_scale` **逐模型**存在
`config/models/<id>.yaml`（初值 2.00，两位小数）。上下文进度、压缩阈值、超长结果门控、token 帧率节流、
工具参数计量**全部走同一个函数**（`util/tokens.dart`）。学习：端点回真实 `prompt_tokens` 且**超过**该模型
`longest_session_tokens` 时，用"当次请求上下文字符数 / 真实 prompt_tokens"刷新 `token_scale` 写回 yaml
（无 usage 的端点只读不写）——长会话才逼近真实比值，因为系统提示词/工具声明这类固定开销不随字符增长。

## 5. 会话与并发

- 运行键是 `agentId|sessionId`（`ConversationService._runKey`）：
  **同一会话内串行**（同一会话的流式片段交错会污染前端 `msg_chunk` 追加），
  **不同会话并行**（前端按 `session_id` 过滤下行帧）。
- **插话（2026-11-28 定稿，2026-11-29 改投递口径）**：同一会话在途时又来新消息 ⇒ **不打断、不结束本轮**。消息按
  `inject_mode` 分两路：
  - `direct`（用户消息缺省）：进**插入点**，在"一次 LLM API 调用及它产生的工具调用全部跑完"
    的空窗期（下一跳请求前）作为 `user` 消息追加——不打断在途调用，也不等整轮结束。
    **界面侧立即投递**（2026-11-29）：生成中按发送就直接发出去（agent 收下即进台账/历史，
    到窗口才注入上下文），等待槽里留一条「已受理 · 等空窗期注入」的痕迹；agent 真正把这批
    放进请求时广播 `agent_status.inserted_message_ids`（**空窗期投递成功回执**），界面据此
    才把槽里那条收掉。旧口径（等 `insert_point` 信号才发）在长工具期间窗口迟迟不开，
    用户看到的是"我发了但没发出去"。
    另：排队积压的多条 `direct` **一次性投入同一轮**（不是一条一轮），且它们的正文会被
    "从历史中段摘出、末尾统一发"——否则第 2 条起的历史末尾就是 agent 自己说的话，
    那一轮没有任何新输入（known-issues #65）；
  - `queue`：等本轮 loop 结束后再按到达顺序逐条起一轮。
  用户按 stop 会看到"已停止本轮生成。"（工具批原子：在途工具跑完才收尾）。
  两级停止：点一次若还有工具在跑 ⇒ `status=stopping`（界面红键 + 转圈）；再点一次
  ⇒ 关掉该 `(agent, 会话)` 的在途工具（收敛 + 本机真杀进程树，不牵涉临时员工）。
- **`stop`** 是 **agent 级**：该 agent 的全部在途会话 + 排队任务一起停（epoch 作废排队任务）。
  用户按 stop 会看到"已停止本轮生成。"；被新消息插话则**不提示**（那条消息本身就是上下文）。
- `agent_status`：`working` 随轮次开始广播；`idle` 只在该 agent **一个在途轮次都不剩**时广播。

## 6. 工作空间与私有目录

- **模式**：agent 的 `ssh:` 段非空 = SSH 模式（工具跑在远端，`ssh.root` 是工作空间根）；
  否则本机模式，根 = `workspace_dir`（空 = `<数据根>/workspaces/<agent_id>`）。
- **团队成员共享工作目录**：成员与 leader 同一个根（同一份项目文件）；
  **私有状态按 agent 分栏**：`.self/…`（模型口径）在磁盘上是 `.tree/<agent_id>/.self/…`。
  翻译由 `PrivateWorkspaceIO` 装饰器一处完成（工具 / Spec / 提示词 / 结果门控 / 文件面板全覆盖）；
  **终端命令不经过翻译**，所以系统提示词里写明真实路径。
- **成员跟随 leader 的 SSH**：成员没有自己的 `ssh:` 就用 TOP 那份（同一台远端主机、同一个根）。
- 旧工作空间的 `.self` 由核心启动时一次性迁移到 `.tree/<TOP id>/.self`（幂等）。
- 文件投递（`message send_message files:`）落到接收方 `.input/<日期>/`：**四种组合都支持**——local↔local（本机 `File.copy`）、
  local↔SSH、SSH↔SSH（含跨主机，**经本机中转**）；判据是**有效 SSH 接线**（`teamSshConfigFor`），不是 `agent.sshConfig`；
  单文件 ≤32 MB、越界路径拒绝、部分失败如实回 `files_failed`（见 team/README.md 不变量 15）。

## 7. 团队与消息

- **成员即 agent**：成员就是 `agents/<member_id>.yaml`，带 `team_id`（TOP）/ `parent_agent_id`（直属上级）/
  `level`；新建成员**恒为无模型 + 待审核**，用户赋模型并审核后才接活（`reviewBlock` 闸门）。
- **没有"任务"对象**：派活就是 `message send_message`；`wait_for` 用"先观测到 working 再转 idle"判完成，
  没有静态时长上限；成员/链路失联 ⇒ 返回**部分结果 + 未响应者清单**，不整体失败。
- **正文靠"拉"不靠"推"**：成员完成**不会**把结果送到任何人面前（只落它自己的会话）；
  `wait_for` 会把成员**本次等待期间**的最后一段正文作为 `report` 带回（超限首尾折叠），
  完整交付仍须在派活消息里写明回执要求。`subagent` 的后台完成报告是**自动注入**——
  两套语义不同，不可混用（见 [known-issues.md](known-issues.md) #63）。
- **会话归集**：派活默认落在**发起这一跳的会话**（`ToolInvocation.sessionId`），成员的执行与回信因此都留在
  用户当前会话里（teammates 窗口按会话过滤，才看得到进度）。
- **活动日志**：`.self/activity.log`（真实路径 `.tree/<agent_id>/.self/activity.log`），
  通过该 agent 的工作空间 IO 读写 ⇒ **SSH 模式的 agent 也写自己远端那份**。

## 8. Spec（规范）与提示词资产

内置模板内嵌在核心包里，首次用到某工作空间时播种到 `.self/spec/`（升级会先备份成 `.bak.<n>`）；
自定义规范同样落在那里。系统提示词注入两段：**索引**（id + 适用条件）与**已选全文**（会话级，挂 hook）；
**两段都有工具策略闸门**：agent 的工具表里没有 `spec` 就都不注入（用户 2026-11-29：「90% 情况我都不给
agent spec」——没这个工具却给它索引，只会诱导它去调一个调不了的工具）。
`spec select` 直接返回全文，因此不依赖提示词也能干这一步。

### 8.1 提示词资产（**改提示词先看这张表**）

模型看到的每一段文字都在下表里，**没有第二处**；括号里是可用于 grep 的符号名：

| 提示词 | 源码（唯一真源） | 运行期落点 |
| --- | --- | --- |
| 默认系统提示词（`defaultSystemPromptSeed`） | settings/prompt_store.dart | **用户数据，落在 `<数据根>/config/system_prompt.md`**（用户 2026-12-12 拍板 P5：不再放 `.tree/<agent>/.self/`，那是 agent 私有状态，卸载 agent 就跟着没了）。所有 agent **共用一份**，经 `systemPromptFileProvider` 注入；每 agent 的追加仍走 `agents/<id>.yaml` 的 `system_prompt`（UI「agent 配置 → 系统提示词」，那个入口不动）。编辑入口：设置页「Agent」分类（`GlobalPromptCard`；REST `GET/POST/DELETE /api/settings/system-prompt`），保存与重置都先备份 `.bak.<n>`。**基础段不承载 Spec 口径**；旧位置的**非出厂**内容在首次预热时迁到新位置（出厂模板不迁——迁了就等于把旧出厂文本冒充成用户内容，从此跟不上代码），旧文件留 `.bak` 不删（`known-issues` #5 的根治） |
| 系统提示词拼装顺序（`systemPromptWithWorkspace`） | agent/workspace_prompt.dart + agent/prompt_sections.dart | **七段**（用户 2026-12-12 拍板 P5/P6）：① 身份（`roleSectionFor`，代码）→ ② 脚手架介绍（`kSystemArchitectureSection` + `kScaffoldSection`，代码）→ **UI 渲染能力段**（UI 插件申报）→ ③ 安全规则（**用户数据 · 前槽**）→ ④ **环境信息**（`environmentSectionFor`，代码现算：平台 / 模式(本机\|SSH) / 工作空间根 / 数据根）→ ⑤ 指南 / ⑥ 回复格式 / ⑦ 术语约定（**用户数据 · 后槽**，agent 自己的 `system_prompt` 也接在这里）→ ⑧ 工作空间软约束 → ⑨ Spec 索引 → ⑩ 已选 Spec 全文 → ⑪ 记忆段。**前槽/后槽由 `<数据根>/config/system_prompt.md` 里的 `<!-- tree:env -->` 标记切分**（`settings/global_prompt_file.dart`），环境段插在两槽之间；用户删掉标记时整份当前槽、环境段退到最前（可读降级，不报错）。**确定性硬要求**：不含时间戳、键序固定，同输入必须逐字同字节（`known-issues` #8：一变就断前缀缓存） |
| **UI 渲染能力清单**（跨插件契约：UI 申报 → agent 读） | UI 侧 `plugins/tree.ui.default/lib/ui/text/render_syntax.dart`；agent 侧 `plugins/tree.agent/lib/src/agent/ui_syntax_prompt.dart` | UI 启动时把"界面认哪些 Markdown / LaTeX 写法"原子写到 `<数据根>/config/ui_render_syntax.json`（**内容没变就不写**）；agent 在 `promptStatePrewarm` 里读它拼成 `## UI 渲染支持的语法` 段。**agent 侧不维护任何语法清单**——渲染器在 UI 里，抄一份必然漂。UI 侧用 `switch` 穷举 `MdBlock`/`MdInline`/`LatexNode` 保证 AST 新增类型必须登记（否则编译不过）；两侧字段名/版本号由 `test/ui_syntax_prompt_test.dart` 直接比对 UI 源码钉住。文件缺失 / 版本不认识 ⇒ 一句"未声明"兜底（不猜语法名） |
| 内置 Spec 模板（`kBuiltinSpecs` / `kBuiltinSpecTexts`：general-task / hard-task / team-meeting / plugin-creator + 四条共享的「第 0 步」） | spec/builtin_specs.dart | `.tree/<agent_id>/.self/spec/<id>.md`——**核心管理的快照**：模板内容变了就刷新（旧副本备份成 `<id>.md.bak.<n>`），副本 `version` 高于模板则保留不动 |
| 插件开发指南（模型读的协议口径） | [plugin-development.md](plugin-development.md) | 选中 `plugin-creator` 规范时播种到 `.self/docs/plugin-development.md`（spec/builtin_spec_assets.dart + [plugin/plugin_guide.dart](../packages/tree_core/lib/src/plugin/plugin_guide.dart)） |
| 附件说明片段（`attachmentPrompt`） | agent/attachment_prompt.dart | 拼进 user 消息的附件路径说明；生成与压缩估算**共用同一份**（逐字一致） |
| 工具描述 / 参数 schema（模型读的"工具用法"） | tool/ 各文件的 `ToolSpec`：`builtin_tools.dart` / `message_tool.dart` / `team_tool.dart` / `spec_tool.dart` / `mcp_tool.dart` / `plugin_tool.dart` | 每轮重新下发的工具表（**不进前缀缓存**）；MCP / 插件工具的描述由服务与插件自带 |
| 每次工具结果前拼的会话状态（`sessionStatusText`） | tool/status_text.dart | todo 三态 + 已选 Spec 三态 |
| 压缩摘要提示词 | llm/llm_summarizer.dart | 压缩时的一次总结调用（不带工具、复用模型输出长度） |
| 产线主控决策提示词（`orchestratorSystemPrompt` / `orchestratorUserPrompt`） | plugins/tree.production.line/lib/src/orchestrator.dart | 执行期每次 tick 由插件经 `llm.call` 直发（不落 `.self`、不进核心前缀缓存）：角色 / 事实 / 边界 / 输出契约 + 有界快照 JSON 与上一条决策 |

两条配套规则：

- **改法**：改 `defaultSystemPromptSeed` 只改**出厂默认**——用户改过的那份在 `<数据根>/config/system_prompt.md`，
  不覆盖（要让线上生效得在设置页「Agent → 重置为出厂」，旧内容会自动备份成 `.bak.<n>`）；
  2026-12-12 之前落在各工作空间 `.self/system_prompt.md` 的**非出厂**内容会在首次预热时迁过来
  （出厂模板不迁，见 [known-issues.md](known-issues.md) #5）；
  **「是不是出厂」的判据认历史各版种子，不认「与当前种子逐字相等」**：与当前种子逐字比对会在
  种子每改一次后把旧版出厂内容全判成用户内容、逐份追加进全局提示词（[known-issues.md](known-issues.md) #77）。
  判据分两层——`isFactorySeedVersion()`（严格：sha256 白名单 `kFactorySeedSha256` + Spec 旧模板）
  用于「要不要覆盖」，`isFactorySeed()`（宽松：另加章节骨架 + 长度兜底）用于「要不要迁进」。
  **改种子必须把新指纹加进 `kFactorySeedSha256`**，由 `prompt_store_test.dart` 钉住，漏加会红。
  **种子必须自带 `<!-- tree:env -->`**，且 `stripHtmlComments` 不许把标记剥掉——否则前后槽
  永远切不开、环境段被排到用户内容之后（[known-issues.md](known-issues.md) #78）；
  改 Spec 模板要**同时 bump `version:`
  并把原因写进 `changelog:`**（刷新按内容比对，同版本内容不同也会刷新并备份；版本号是"副本比模板新就保留"与审计的依据）。
- **工具使用策略写在哪三处**：模型"知道何时 / 如何用某个工具"靠三处文字——工具描述（每轮随工具表下发）、
  系统提示词种子（动手之前的策略章，如「临时员工（subagent）使用策略」）、内置 Spec（按规范分工时的口径）。
  三处必须同口径，由 test/subagent_tool_test.dart 钉住；
  改其中一处就要同步另两处（改法同上：工具描述随代码走、种子只影响新工作空间、内置 Spec 要 bump version）。

### 8.2 工具描述（`ToolSpec.description`）的三段式契约（**写/改工具描述必须照这个**）

用户 2026-12-12 定稿。工具表**每轮随请求现取、不进前缀缓存**（§4），所以描述里每一个字都是每轮重发的成本；
但**体积不设上限**——省 token 靠"不写废话"，不靠砍掉会改变调用决策的信息（设字数硬顶只会逼着删掉真约束）。

每个 `ToolSpec.description` 由 `tool/tool_doc.dart` 的 `toolDoc()` 生成，三段固定顺序：

```
[域] 一句话功能综述（说清"这是什么 / 给谁用"，不写参数、不列字段）

目的 → 字段组合
- <目的短语>：field_a + field_b          ← 要达成这个目的，这几个字段必须一起给
- <目的短语>：field_c                    ← 只给一个字段就够的形态
- …（覆盖 90% 的真实调用形态；行数按工具复杂度定，不设上限）

特殊情况与技巧
- …（只写"不做就会踩坑"的；不写常识、不复述参数说明）
```

三条硬口径：

| 口径 | 要求 | 为什么 |
| --- | --- | --- |
| 映射表形态 | `- <目的短语>：field_a + field_b`，**不是**参数取值枚举（`a=…`） | 模型决策的顺序是「我要干什么」→「哪些字段得一起给」。把"要不要给"与"能填什么"混写成取值枚举，模型得自己反推组合，反而容易漏字段。`toolDoc()` 的 `routes` 参数**只收字段名**，从类型上就写不出取值枚举 |
| 体积 | **不限**，不设字数上限 | 用户定稿：不限体积。第一刀（2026-12-12，`8aeb068`）已把死字段（`terminal.timeout`）与不改变调用决策的叙事删掉（-15.6%）；剩下的信息该留就留 |
| 字段名 | 与 `parameters.properties` 的键**逐字一致** | 描述里写 `file` 而 schema 里叫 `path`，模型会照着填一个不存在的键 |

**门禁只断言结构，不断言体积**：`tool_doc.dart` 的 `check()` 校验三段标题齐全、映射表非空、
每行给出的字段名都在该工具 `parameters.properties` 里。**刻意不设字数上限**——见上表第二行。

**插件侧同格式**，但各自独立实现（插件不依赖 tree.agent）：`extra-tools` 的
`set_todo_list` / `ask_user_question` / `subagent` / `team` / `message`、`self_updater` 的
`plugin_hot_restart` 都按同一格式写，并由各自的自检断言。**MCP 工具描述改不了**（来自服务端），
这一层不保证格式。
- **侦察口径（已写进系统提示词与 general-task / hard-task）**：侦察**从文档开始**——`README.md` 与本索引 →
  相关模块 README 的「不变量（assertions）」→ `development.md` 的命令 / `known-issues.md` 的坑 → 领域指南 →
  **再进代码核对**。文档与代码冲突**以代码为准**，但偏差要写进侦察笔记（那是顺手要修的文档问题）。

## 9. MCP 与插件

- **MCP**：`config/mcp.yaml` 声明服务（stdio / Streamable HTTP），工具命名空间化为
  `mcp__<service>__<tool>`；懒连接 + 心跳判活；坏服务只影响自己。
- **插件**：进程外子进程，行分隔 JSON-RPC 2.0。核心 → 插件：`hello` / `tools/list` / `tools/call` /
  `ping` / `shutdown` / `station/request` / `station/cancel` / `event`；
  插件 → 核心（主动请求）：`station/command` / `station/subscribe` / `station/unsubscribe` /
  `station/register` / `station/unregister`，通知推流 `station/stream`。
- **站点体系**四类：广播（`system.broadcast[.tool.pre|.tool.post]`）、执行
  （`fs` / `terminal` / `agent` / `ui` / `llm` / `tool` / `session`）、中转
  （`tool.pre` / `tool.post` / `llm.handle` / `llm.request` / `context.compact` / `prompt.system`）、
  收集（`plugin.tool.define`）；隔离四元组 `team_id / agent_id / session_id / mode_key` 由核心按**真实归属**解析，
  不信任插件声明。
- **隔离判定一律 fail-closed**：落点是"消息 ↔ 订阅者"两侧精确匹配（站点本身不绑 scope）；
  订阅可以声明更细的粒度，但**不得放大**到别的 team/agent；`mode_key` 必须区分 `local` 与 `ssh`
  （否则 SSH 团队的插件命令会打到本地工作空间）。写插件看 [plugin-development.md](plugin-development.md)。

## 10. 存储

```
<数据根>/                          # %APPDATA%\Tree；TREE_HOME / --data-dir 覆盖
├── config/{settings,models/*,mcp,plugins,stations}.yaml
├── agents/<agent_id>.yaml         # agent / 成员；system_prompt 可多行
├── logs/core.log(+core.1..4.log)  # 核心日志落盘：stderr 之外的第二份，8 MiB × 5 轮转，行首带 <ISO8601 带时区> 与 pid=
├── data/questions.json            # 提问（跨会话队列）
└── data/<agent>/<session>/
    ├── session.json               # 会话元数据（原子快照；含 selected_spec_ids / 压缩摘要）
    └── messages.jsonl             # 消息追加日志（一行一条；工具原始参数与"送模型那份"一并落库）
```

yaml 里**不属于已知键**的内容会被原样保留并写回（用户手写的注释/键不会丢）。
写入统一走 `store/write_queue.dart` 的 write-behind 队列，`flush()` 保证落盘。

**核心日志**（`util/core_log_sink.dart`）：所有 `[core:*]` 日志的唯一出口 = stderr（发布版看不到）**加**一份
落盘 `<数据根>/logs/core.log`；写文件失败只提示一次并降级为纯 stderr，**永不抛、永不阻塞生成**。
核心在握手（`core_handshake.dart`）里带上 `data_root`（**可选字段**，为空时不写键 ⇒ 老前端零感知），
应用据此在「设置 → 核心日志」提供"查看最近 N 行 / 打开日志目录"。核心库内仍有 3 处直写 stderr 未纳入
（见 `docs/known-issues.md`）。

## 11. 活性与超时口径（M9 规约 1.1）

| 通道 | 超时判据 |
| --- | --- |
| 消息发送（WS / 团队派发） | 无静态上限；连接心跳丢失 ⇒ 判失活并**登记补发**，重连后重播（帧无 TTL） |
| 执行器命令（local / ssh） | 无静态上限；心跳连续丢失 N 拍 ⇒ 判失活、在途操作显式失败，**传输层随即按退避自动重建连接**（单飞，5s→10s→30s→60s 之后每 60s 一次；退避是节奏不是时长上限）。**另有「链路级故障」触发面**（2026-10-07）：心跳仍活、但服务端开始**拒绝新通道**（`SSHChannelOpenError`）时，一次失败的操作即可拉起**同一份**重建——判死判据仍只看心跳，只是扩大「主动重建」的触发面。用户不想等时走**显式入口** `POST /api/agents/{agentId}/ssh/reconnect`（右栏文件错误块上的「重连」按钮；执行站另有 `ssh.reconnect` 命令），自动与显式共用同一次实现 |
| **SSH 执行器中转站**（2026-10-10 新增；2026-10-15 迁移到 ssh.execute 点位） | 与上一行**同一套判据**（心跳 = 每 I 拉一次状态快照：站点路径投 `ssh.execute` 的 `state` 动作，兼容路径拉 `tunnel.state`；判死仍只看心跳丢失），只是重连由**插件**按 1s→2s→…→60s 退避做，**累计退避上限 30 分钟**⇒ 插件自标 `tunnel_down`。核心**视其为「无中转站」**：撤换缓存、下一次解析回退内置 dartssh2，并**日志明示**。红线见 [ssh-tunnel-protocol.md](ssh-tunnel-protocol.md) §0。**判死口径 2026-10-11 收敛**：只有"心跳快照 `down`"与"插件进程已不可用"两处能判死，**请求级失败一律不判死**（插件重启 ⇒ 台账空 ⇒ `conn_id` 消失 ⇒ 如实判死）（详见下面两行与 §13 不变量 15） |
| **中转站托管的后台任务**（2026-10-10 新增） | 进程由目标机 `tree_agent` 托管（`setsid` 脱离 + 输出直写文件 + 退出码与台账**落目标机磁盘**）⇒ 通道断 / 核心崩 / 应用退**都不影响它**。判死只看目标机的事实（退出码文件 + `kill -0` 对账），**因此断链期间 `exitCode` 继续等而不失败**——这是相对 dartssh2 `nohup` + 本机轮询方案的一处语义改进（那次方案下本机确实不知道远端状态） |
| **断连期间的 hook 口径**（2026-10-11 用户明确） | **还在退避重连** ⇒ 不发任何结束/失联通知、**也不猛戳**（核心侧按 30s 慢探，重试是插件的职责）；**退避耗尽（判死）** ⇒ 才以 `SshLinkStaleException` 收尾、投递**一次**提醒（"可能目标主机关闭、不要大量重试"）、此后不再探测 |
| **断连期间的前台操作**（2026-10-11 用户明确） | 插件在 `connecting`/`booting`/`reconnecting` 时对请求回 `tunnel_not_ready`（**确定未执行**）⇒ 核心**等隧道回到 `ready` 再发一次**（不是重放；兜底预算 30 min）；只有判死才如实失败。修复前它报 `tunnel_down`，核心据此**立刻判死 + 立刻回退内置**——一次物理断网就让 hook 立即失败，正是用户报的那个症状 |
| **执行器的保活与"自觉结束"**（2026-10-11 用户明确） | 插件在 `ready` 期间每 **20s** `agent.ping`（单次 10s 窗口，连丢 **3** 拍 ⇒ 拆掉重建，"进程在但不回帧"的卡死也换得掉）；spawn 时总是给 agent **`--idle-timeout-ms 90s`** ⇒ 物理断网（对端 sshd 收不到 FIN、给不出 EOF）时**执行器自己优雅退出**，新执行器从落盘台账**接管全部后台任务**。重连前还会按一次性 token 精确收掉上一世 agent（核对不上就不杀）
| 本地 terminal | 无静态上限（进程活着就一直等）；可选**软超时**：到点不杀进程，转 hook 后台任务，完成后再唤醒 agent。**可被显式关闭**（右栏「正在执行的 tool」/ 两级停止的强制步）：本机按 `run_id` 杀进程树（执行站 `local.exec.cancel`），在途调用立刻收敛 |
| SSH terminal | 与本地同口径（软超时交还 `RunningSshExec`）；`hook=true` 在**远端** `nohup` 起、**立即返回**（命令形状 `( setsid nohup … > <日志> 2>&1 < /dev/null & echo $! )`：后台化在子壳里做，子壳立刻退出 ⇒ SSH 通道立刻 EOF）、日志落**远端工作空间**、退出码靠哨兵文件 + **3s** 轮询；远端后台任务**落盘台账**（`<数据根>/hooks`），应用重启后**接续**并把完成提示**投递回原会话**；后台任务**登记进「正在执行的 tool」**（右栏可见、用户可关）；关停**不杀**远端进程 |
| 插件宿主（stdio） | 无静态上限；连续 N 拍无心跳 ⇒ 标 `degraded`（面板橙色角标），**不杀进程** |
| MCP 客户端 | 无静态上限；每 I 发一次 ping，连续 N 拍无心跳 ⇒ 在途请求显式抛错 |
| LLM 传输 | 只有建连保留短超时；流式读取**无总时长上限**。**声明了工具的请求不按字节静默判死**：工具调用参数 / 长 prefill 期间端点可能长时间零字节（llama.cpp 一类把整段工具调用攒完才发），字节静默不是链路死亡的证据——结束只认 I/O 错误（EOF / RST）、显式取消，以及会话层「零事件 300s 登记成可关闭运行」的兜底（心跳计数仍可在 `missedHeartbeats` / `lastHeartbeatAt` 观测）。**工具表为空**的请求（压缩总结 / `llm.call`）仍按「收到任意字节即续心跳、连续 I×N 无字节判失活」 |
| 前端 WS 心跳 | 前端每 **10s** 发一次 `heartbeat`，**必须小于**核心判活窗口 I×N = 30s |

唯一保留的静态窗口是收尾性质的：本地进程**已经死后**，残余管道再等 300ms 输出静默 + 3s 兜底。

## 12. 安全边界

- **路径**：工具参数一律**工作空间相对路径**；`WorkspaceIO.resolve` 拒绝绝对路径 / 盘符 / `..` 逃逸，
  `FileService` 是 REST 侧同一条边界。
- **鉴权**：REST/WS 全部要求 `Authorization: Bearer <一次性 token>`；核心只监听回环地址。
- **密钥**：模型 `api_key` 只出现在请求头，绝不进日志/帧；`GET /api/models` 走字段白名单。
- **权限**：插件/站点的跨 team、跨 mode 命令按四元组 fail-closed 拒绝。
- **工作空间隔离**：团队成员共享项目目录，但私有状态（`.tree/<agent_id>/.self`）各自一栏。

## 13. 跨模块不变量（assertions）

改代码时这些**不许破**，破了必须同步改文档并补防回归用例（见 [CONTRIBUTING.md](../CONTRIBUTING.md)）：

1. 工具参数是工作空间相对路径，越界必须显式报错，不能"尽力而为"。
2. 私有状态只写 `.tree/<agent_id>/.self/`；项目文件才共享。
3. 系统提示词只在会话初始化 / 压缩后 / 显式失效时重建；工具表每轮现取。
4. 不存在静态任务超时；判活只认心跳或进程存活。
5. 插话按**会话**、`stop` 按 **agent**；被插话掐掉的那一轮不再发言。
6. 任何失败都必须**可读上报**（日志 / 帧 / 工具结果三选一以上），禁止静默丢弃。
7. 协议常量只从 `tree_protocol` 取；新增 REST/WS 必须进完备性清单。
8. 落库优先：先写 `messages.jsonl` 再行动（重启后可恢复）。
9. 密钥与 token 不进日志、不进帧、不进仓库。
10. 每个新能力都要有"它坏了会怎样"的显式路径（降级 / 报错 / 部分结果），而不是"希望它不出错"。
11. **Windows runner 在"带着 RedirectionGuard"启动时会自愈重启**    （[../windows/runner/main.cpp](../windows/runner/main.cpp)、[../tool/installer/tree-desktop.iss](../tool/installer/tree-desktop.iss)，
    机制与实测见 [known-issues.md](known-issues.md) #16）：Windows 11 的 RedirectionGuard
    （`EnforceRedirectionTrust`）让进程**拒绝跟随"非管理员创建的"重定向点**，而它**沿调用链传播**；
    安装器是提权进程 ⇒ 被它拉起的 Tree 及其整棵子树（核心 / 集成终端 / 用户在终端里跑的构建命令）
    都拒绝跟随 `windows/flutter/ephemeral/.plugin_symlinks/*` ⇒ `flutter build windows` 在那里必然失败
    （而用户自己开的终端里能成功）。这条策略**清不掉**（`SetProcessMitigationPolicy(id, 0)` →
    `ERROR_ACCESS_DENIED`）、**也没有创建期开关**，所以 runner 的处置是：启动时读一次
    `GetProcessMitigationPolicy(ProcessRedirectionTrustPolicy)`，非零就**经 explorer 重新拉起自己**
    （explorer 那条链实测是 0x0，能跟随）后退出；`--tree-rt-selfcheck` 只报状态与决定（打包自检 /
    回归用例用它，不起 Flutter）；重启失败、或重启后仍非零 ⇒ 往 **stderr** 留一句可读的话再照常启动
    （**不静默、也不把用户挡在门外**）。安装器里"启动 Tree"**必须经 `explorer.exe`**（不能直接 Filename
    指 app），否则新装的实例一出生就带着这条缓解。
12. **SSH 执行器的降级只发生在「有没有中转站」这一维，且永远明示**
    （2026-10-10 新增，红线见 [ssh-tunnel-protocol.md](ssh-tunnel-protocol.md) §0）：
    "插件在、但这条隧道建不起来 / 退避耗尽 / 插件进程崩"⇒ **回退内置 dartssh2** 并写日志；
    "隧道在、某次操作失败"⇒ **如实暴露**（不重放、不回退）；**任何情况都不许落到 local**。
    选路点唯一：`WorkspaceToolRunner.sshIoFactory`（`tree_core_cli/bin/tree_core.dart`）。
13. **中转站协议常量只从 `tree_tunnel_protocol` 取**
    （方法名 / 错误码 / 帧编解码 / 版本）：三端（核心传输层、插件、目标机 agent）
    各自手写字符串**必然漂移**，而这类漂移只在真机上才暴露。
14. **后台任务的两条实现语义一致、能力差异如实**
    （2026-10-10）：中转站路径由目标机 agent 托管（进程与退出码都不依赖本机 SSH 轮询）；
    内置 dartssh2 路径仍是 `nohup` + 本机哨兵轮询。`SshWorkspaceIO` 按
    `TunnelBackgroundExec` 能力接口选路，**两条路都不许"假装知道远端状态"**：
    台账里没有 ⇒ `killed:false` / `goneExitCode`，绝不猜。
15. **"判死"与"暂时不可用"是两件事**（2026-10-11 新增，用户真机反馈后定稿）：
    判死**只有两个来源**——心跳快照 `state == down`（插件退避耗尽 / 不可调和）、
    插件进程已不可用（核心实时查 `PluginBus`）；**请求级失败一律不判死**。
    `tunnel_not_ready`（还没好）⇒ 前台**等它回来再发一次**（确定未执行，不算重放）、
    后台什么都不发地继续等；通道断在请求中途 ⇒ 如实失败**且不重发**。
    同时：**执行器自己察觉断连后优雅退出**（spawn 必带 `--idle-timeout-ms`，插件定时 ping 保活），
    重建前按一次性 token 收掉上一世 agent ⇒ 目标机上不会累积执行器进程。
    协议 §10 与 `tree_local_exec` 不变量 21/22、插件不变量 6/13/14 是同一件事的四份落点。

## 14. M9 语义决策速查（已落地）

M9 阶段定的 14 项语义决策已全部实现，逐项的**实现记录**归档在
[archive/m9-plan.md](archive/m9-plan.md)；这里只留"现在是什么口径"，改代码时按它对照。

| 决策 | 现在的口径 | 落在哪 |
| --- | --- | --- |
| 取消静态超时，改心跳判超时 | 见 §11；本地执行体活性 = 进程存活；**判失活后由传输层重建连接**（一条断掉的 TCP 不会自愈） | `util/liveness.dart`、各通道心跳台账、`tree_local_exec` 的 `SshReconnectPump` |
| 站点隔离矩阵 | 四元组 fail-closed，订阅不得放大，`mode_key` 区分 local/ssh | §9、`plugin/station_scope.dart` |
| token 口径统一 | `ceil(字符/scale)` 唯一换算 + 逐模型学习 | §4、`util/tokens.dart` |
| Q1 上下文超限未压缩 / 超长工具结果 | 阈值触发压缩；超长结果重定向到 `.self/results/` 只送预览 | §4、`llm/llm_result_gate.dart` |
| Q2 删除 cloud 模式 | 只有 local / ssh 两种工作面（`mode_key`） | `workspace_io`、执行器服务 |
| Q3 消息分段 | 思考段 / 正文段 / 工具卡片各自独立成消息，中间输出不并进最终回复 | §3、`ui/widgets/message_panel.dart` |
| Q4 远端 Git | 远端经工作空间 IO 的 exec 通道跑 git，非仓库返回空态 | `files/file_service.dart`、`tree_local_exec` |
| Q5 多文件粘贴 | 输入框支持多附件（上传到 `.input/<日期>/` 后再发消息） | `lib/ui/widgets/message_input.dart` |
| Q6 草稿缓存 | 草稿按 **team + session** 缓存，切会话不丢 | `lib/ui/widgets/message_panel.dart` |
| Q7 下载列表"打开所在位置" | 前端调系统文件管理器定位下载文件 | `lib/ui/services/file_reveal.dart` |
| Q8 工具轮次上限 | 核心**不设上限**；要限由插件订阅 `agent.tool_call` 后 `agent.stop` | `llm/llm_session.dart`、`plugin/agent_events.dart` |
| Q9 spec 工具瘦身 + 索引前置 | `spec` 只有 select/create/update；索引进系统提示词、`select` 直接返回全文 | `spec/spec_service.dart` |
| Q10 grep 无匹配 | 返回**实际扫描清单**与生效的排除目录，区分"真没有"与"被排除" | `tree_local_exec` 的 `GrepOutcome` |
| Q11 站点体系 | 四类站点 / 35 个点位 / 收集站申报工具与点位 | §9、[plugin-development.md](plugin-development.md) |
| Q12 插件布局 | 前端与协议先行、核心侧接线；插件面板 / 编辑器 / UI 槽位 | `lib/ui/widgets/plugin_*`、`plugin/plugin_ui_bridge.dart` |
| Q13 token rate 管道 | 思考 / 正文 / 工具参数**共用同一条节拍器**，速率现读设置 | `agent/conversation_service.dart` 的 `TokenPacer` |
