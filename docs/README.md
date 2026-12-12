# 文档索引

入口文档是仓库根目录的 [README.md](../README.md)；规则约束在 [CONTRIBUTING.md](../CONTRIBUTING.md)。

## 活跃文档（跟着代码走）

| 文档 | 内容 |
| --- | --- |
| [project-status.md](project-status.md) | **项目状态（唯一入口）**：当前阶段、阶段模型、并行车道与下一步、维护规则（完成即迁出到 work-log） |
| [work-log.md](work-log.md) | **Work Log（过去式）**：表格形式，按日期倒序；日期 / 事项 / 结论与关键数字 / 提交号 / 原文档 |
| [plugin-platform.md](plugin-platform.md) | **插件平台硬约束与决策记录**：22 条硬约束条例（核心/插件/UI）、D-1~D-11 拍板记录、关键文件地图、门禁顺序与常见坑、接手第一小时（2026-11-11 迁自 handover.md） |
| [architecture.md](architecture.md) | 进程模型、核心模块、会话与工具循环、前缀缓存策略、并发、工作空间与私有目录、存储、活性口径、安全边界、**提示词资产索引（改提示词先看 §8.1）**、**跨模块不变量** |
| [development.md](development.md) | 环境、构建、测试矩阵（含门控真机 SSH / 编译产物冒烟）、打包与安装包、调试、发布检查单 |
| [team.md](team.md) | 团队与成员语义：成员即 agent、审核闸门、共享工作目录与私有分栏、SSH 跟随、会话并行、派活与回信、活动日志 |
| [plugin-development.md](plugin-development.md) | 写插件的系统指南：一分钟上手、协议与生命周期、站点与点位（点位由核心与插件申报，数量以 `/api/meta` 为准）、scope 两套含义、执行站命令、流式接管、UI 槽位、调试 |
| [exec_station_contract.md](exec_station_contract.md) | **执行站契约**（L-25）：`station/command` 回包信封的六个键、两个执行站命令表逐条对照（本机 8 / SSH 10 与四处能力差异）、失败来源全清单与错误码表、逐命令幂等标注、八环传递链与门禁设计 |
| [pluginization/ui-station-identity-root-fix.md](pluginization/ui-station-identity-root-fix.md) | **UI 站点身份「可晚到」与订阅回执（协议 1.1 根治）**：`ui.hello` 从“前置条件”降级为“身份声明”，身份前到达的 `station/*` 请求有界挂起、hello 后按序补放；新增 `station_ack` 回执与 9 个稳定错误码（`identity_required` / `station_not_found` / `not_broadcast` …）；客户端按码退避重订、`closed` 后恢复；P1~P4 切片、兼容矩阵与风险边界 |
| [pluginization/feishu-remote-control-ui-recon.md](pluginization/feishu-remote-control-ui-recon.md) | **飞书远程控制 UI 插件侦查（FEISHU-REMOTE）**：`runtime: ui` + 声明 `plugin.manage` + 无主窗口悬浮球；核心零改动可承载；飞书接入内置 Go sidecar（官方长连接 + RFC 8628 扫码建应用）；最小插件管理封装仅做 UI 类启停 + 引导页逃生口；不做 agent 配置（避免双实现）；默认只发最终消息、提问必推、60s 单消息保活原地更新；D1~D8 已拍板、S1~S5 切片与 TC-FR-01~14 |
| [pluginization/scope-de-domainization-recon.md](pluginization/scope-de-domainization-recon.md) | **L-23 `scope` 去领域化侦查**（本期不实现）：wire 消费点、4 类判定点、12 个插件的空 `scope` 声明、C1→C2 方案与 S0~S4 执行序 / 验收判据 |
| [pluginization/agent-memory-recon.md](pluginization/agent-memory-recon.md) | **记忆与上下文治理侦察（AGENT-MEM，本期只落档）**：现有 memory.md 与 `agent.memory.*` 执行站命令现状、系统提示词按会话钉住与"来源变了不重建"断言、**文档与代码偏差（基础段 provider 无生产接线）**、可复用能力（llm.embed / llm.call / Sembast）、数据根与 UI/契约接线点、8 条结论、未知项与风险、D1~D4 拍板 |
| [pluginization/agent-memory-upgrade-plan.md](pluginization/agent-memory-upgrade-plan.md) | **记忆与上下文治理方案（AGENT-MEM）**：L0~L4 五层模型（显式长期 / 异步滚动摘要 / 会话记忆 / 共享记忆 / 归档）、四维 score 公式、记忆条目 schema 与 L3 overview、数据根 `<dataRoot>/memory/<agent_id>/` 结构化存储 + 旧文件迁移、异步管道（摘要→向量→提取→去重→修正→衰减）与降级、`memory` 工具、快照段注入 + 只读查看器、9 条 REST 委派、agent 配置页 4 tab、M1~M5 切片与测试矩阵 |
| [pluginization/agent-loop-restructure-recon.md](pluginization/agent-loop-restructure-recon.md) | **Agent loop 三线结构侦察与语义对齐（AC-1）**：Agent 实例 / 消息机 / loop 的现状对照、统一信封与直投/排队语义、队列落档、状态机、广播/执行/中转站点面、12 处冲突点与 AC-1~AC-6 切片 |
| [pluginization/production-line-recon.md](pluginization/production-line-recon.md) | **标准开发流生产线侦查与语义对齐**（本期只落档）：与 Agent 同级的三实体（产线/任务/员工）、20 分钟=用户活跃窗口（单题不设时限、未答次日续答、未答不实施）、打包→执行双模型与 `message` 回环、专家工具与工具白名单、模型信息并入模型配置页（左导航 + 右内容）、`docs/production_lines/` 项目资产 + `line.yaml`/`task.yaml`/`runs` 数据模型、P0~P8 切片与 TC-PL-01~14、D1~D10 全部拍板 |
| [pluginization/production-line-stability-recon.md](pluginization/production-line-stability-recon.md) | **生产线稳定性侦查（STAB-PL-1~9）**：9 张现场截图的逐项根因与代码证据——建任务缺 `id`（P0）、空写域语义冲突、`lfm3` 无中生有、空 Agent 模型页 404、选产线后文件窗空态、执行工具未按角色拆分、选中行无圆角、模型池以 `model_id` 去重导致多端点不能并存、思考档位用兜底值冒充端点声明；含契约分裂/测试盲区/兜底持久化/一字段三身份等横向问题、执行顺序与 D1~D8 待拍板项 |
| [pluginization/production-line-orchestrator-loop-plan.md](pluginization/production-line-orchestrator-loop-plan.md) | **产线主控完整决策循环（D6-O）交付计划**：执行期「继续 / 重试 / 询问 / 停止」四动作、触发时机与优先级、硬护栏（并行/依赖/写域/重试/预算/提问上限）、`line.yaml.orchestrator` 与 `task.yaml.loop` 数据口径、决策 JSON 契约与失败暂停、单线 tick 锁与幂等、REST/UI 入口、O1~O6 切片与验收清单 |
| [pluginization/production-line-completion-recon.md](pluginization/production-line-completion-recon.md) | **生产线功能补齐侦查（PL-COMPLETE）**：后端 P1~P8/D6-O 已落码但产品面仍是骨架的证据链——准备阶段无 REST/UI、任务只有标题+写域、详情/台账/产物不可下钻、手动派发与定时 tick 驱动断链、无实时状态、`limits/policy/docs` 无配置面、手动派发绕过硬护栏、git 分支隔离与 O6 未做；给出三段式工作台形态、REST/事件/驱动/护栏设计、PC-1~PC-8 切片与 TC-PL-C01~15，P1~P8 待拍板 |
| [pluginization/production-line-product-form.md](pluginization/production-line-product-form.md) | **生产线最终产品形态（PL-PRODUCT）**：只做决定的工作台定位与六条设计原则、三个真实用户场景、信息架构（今日/准备/执行/工具四入口）、今日决定优先线框、准备四步（需求五栏→侦查四块→对齐→计划落档）、执行看板与内联详情抽屉（概览/计划/打包/门控/消息专家/台账）、复盘工具与配置、13 状态文案与操作矩阵、空态/异常/依赖态、交互规则、产品验收 PS-1~PS-8 与 PC 切片映射、PF-1~PF-8 待拍板 |
| [pluginization/production-line-gates.md](pluginization/production-line-gates.md) | **生产线门控规范（冻结版）**：L0 产线就绪（项目结构/文档归一化/索引）→ L1 计划门（7 块/需求逐条追踪/任务拆分/出口门禁）→ L2 任务门（派发/执行/出口）→ L3 批次漂移哨兵与集成验收 → L4 稳定性门（租约/幂等/恢复/防篡改）→ L5 产品验收；统一结果契约、错误码、证据目录、UI 禁用规则、TC 映射与变更控制 |
| [pluginization/ui-roundness-visual-upgrade-recon.md](pluginization/ui-roundness-visual-upgrade-recon.md) | **UI 视觉效果升级（更多圆角化）侦查 + 落地**：全仓 36 文件 / 108 行 / 84 处硬编码半径与 10 种数字字面值、主题层只覆盖 Card/Dialog/输入边框、M2 默认值（按钮/菜单/SnackBar/Tooltip/Checkbox 仅 1~4px）、5 档圆角令牌（**2/6/8/16/胶囊**）、表面→令牌映射、文件树/Agent 行/活动栏三处新增圆角面、S1~S4 切片与 D1~D9 拍板；追加文件面板三层头部紧凑化（106→88px）与 **tab 归属编辑器组**（不横跨目录、常显滑块/滚轮横滚/自动滚入视野） |
| [pluginization/ui-settings-layout-and-neutral-theme-recon.md](pluginization/ui-settings-layout-and-neutral-theme-recon.md) | **设置页 IDE 式左右布局 + 中性配色 + 右栏自适应宽度侦查**（本期只落档）：设置页 14 节单列表现状、右栏 240~400px 宽度约束、7 个分类与 620/420 响应式断点、深/浅主题中性 token 对照（绿只留 5 类位置、消息流一起中性化）、窗口 `preferredWidth` 只放宽/用户缩过即停、SET-UI-1~4 切片与测试影响 |
| [doc-normalization-recon.md](doc-normalization-recon.md) | **文档归一化 / 包功能收束 / 复用识别**（本期只落档）：TREE 内 headless 插件 `tree.docnorm`，对目标仓库零侵入；`LanguageAdapter` 六方法 + **首批六族适配器（Dart/Python/Go/Rust/Node-TS（含 Vue 3 SFC）/Web-HTTP（OpenAPI、`.http`））**；三层规则源 + `contract` 契约侦查 + 只增不改（索引追加式）+ `DocPolicy`；双额度预算（`context_cap` / `stage_budget`）；建议四类（复用识别本期不上向量化，见 known-issues #45）；L0/L1/L2 单向依赖；GraphRAG 只对文档建图且**本期上 embeddings（默认 hybrid）**；`tree.storage`（Sembast）；安全默认（门禁只列不跑、规则包 pin+sha256、禁网、baseline dry-run）；**模型池按 `chat/embedding/decision` 分类，新增 JEV 决策模型支持（D33）**；**默认维护项目状态与工作日志（D34/DN-11，已有按仓库规范、缺失用内置模板，只追加/回填）**；**DN-2 已实施：`plugins/tree.docnorm` 的 `docnorm.scan` 六族适配器 + fallback，输出包图/子包/API/依赖与 `degraded`**；**DN-3 已实施：`docnorm.contract` / `docnorm.check` + 三层规则合成（内置 → 根 `docnorm.yaml`）+ `DocPolicy` 四条检查，本仓结果与 `docs_contract_test.dart` 同口径**；D1~D34 默认口径、DN-1~DN-11 切片、P1~P8 拍板记录；本仓仅作 dogfood 示例 |
| [pluginization/tree-storage-recon.md](pluginization/tree-storage-recon.md) | **`tree.storage` 插件侦察与落档（ST 系列）**：headless 插件统一集合存储（Sembast、纯 Dart）；每团队 × 每插件一库 `<data_root>/storage/<team_id>/<plugin_id>/data.semdb`；执行站命令族 `storage.*`（ensure/put/get/delete/query/scan/count/tx/export/import/stats/compact/purge）；namespace=调用方 plugin_id + 白名单；单命令事务 + `rev` CAS，不提供长事务；DB 真源、NDJSON 仅快照；**ST-1~ST-5 已实施（CRUD / 分页 CAS / tx / 导出导入 / 白名单审计 / 维护），ST-6 随 DN-6**；ST-1~ST-6 切片与 TC-ST-01~13 |
| [pluginization/plugin-settings-recon.md](pluginization/plugin-settings-recon.md) | **插件设置服务 `tree.settings`（K 系列，K1~K5 已实施）**：用户拍板 **D 方案——独立设置插件，不做进核心**；`settings.*` 执行站命令族（define/list/get/set/reset/export）+ UI 委派 `/api/plugin-settings/*`；schema + 用户覆盖值 + `settings.changed` 广播；核心零改动、不存值；插件持最终值（设置服务 > env > 插件 config > 默认）；secret 只写不回显；v1 仅 team 作用域；**K1~K5 已实施（`plugins/tree.settings` + UI 设置页「插件设置」卡片；契约测试含并发/未知类型/脱敏）；真核心黑盒随 DN-2 联调**；TC-SET-01~10 |
| [pluginization/model-pool-kinds-recon.md](pluginization/model-pool-kinds-recon.md) | **模型池 kind/protocol 扩展侦察与落档（MP 系列）**：`kind: chat/embedding/decision` + `protocol: openai/jev`，旧模型缺省 chat/openai 且不改文件；embedding 走 `/embeddings`（必填 `dimensions`），JEV 走 typed questions（noul/choice/score，概率+置信度）；选择器按 kind 过滤（Agent/产线打包执行只 chat、docnorm 只 embedding、产线主控可选 decision）；`kind` 创建后不可改；**MP-1~MP-7 已实施（校验 / 绑定过滤 / embedding / JEV / 探测 / UI 编辑器），docnorm 消费随 DN-9**；MP-1~MP-7 切片与 TC-MP-01~13 |
| [conversation-sembast-and-collapse-recon.md](conversation-sembast-and-collapse-recon.md) | **会话存储 Sembast 化 + 中栏工具折叠侦查与拍板**：显示/详细双 store、seq 排序键、jsonl 一次性迁移、详情端点、N>3 折叠组与 TC-COLLAPSE-01 零位移判据（F1~F4 执行规格） |
| [subagent-out-of-main-feed-plan.md](subagent-out-of-main-feed-plan.md) | **临时员工消息不进主消息流（SUB-FEED-OUT，S1~S5 已实施，默认 UI 1.0.36）**：中栏连续 `运行命令×1/思考×1` 折叠条的根因（`visible` 谓词让零高度行断组，实测 117 行窗口里 65 行是 temp 行、切出 34 根条 / 数据面过滤后 52 行 4 根条）；改为**数据面过滤** `GET /api/conversations/{agentId}?view=main`（`total/offset/has_more/at/from/before` 在过滤集上自洽，理由：`MessageFeed` 要求连续全局下标，客户端丢行会留洞）、实时帧按 `subagent_id`/id 直达 `SubagentTranscript`（新增 `ingest/byId/touch`）、在途摘存与 clear 顺序、详情同步合并来源、`MessageList.visible` 主栏退役 + 折叠对隐藏行透明；TC-SUB-01~09、R1~R5 风险与 D1~D5 拍板记录 |
| [scroll-model-rewrite-recon.md](scroll-model-rewrite-recon.md) | **中栏消息列表滚动模型重写（路线 2，实施中）**：反向 ListView + `before` 向上分页 + 锚点保持；取消全局槽位表 / `maxScrollExtent` 估算 / `padAboveStamp`·`contentShiftStamp` 补偿层；`MessageFeed` 连续窗口与全局下标、尾巴冻结与缓冲、实测裁剪、`at=`/`from=` 重锚、滑块几何只读 `total`、折叠单点锚点校正；I-1~I-8 不变量、R1~R8 切片与 TC-COLLAPSE-01 在新模型下的判据 |
| [pluginization/ui-hot-restart-recon.md](pluginization/ui-hot-restart-recon.md) | **tree.agent 与两个 UI 插件的热重启支持（方案定稿，待实施）**：UI 插件今天走的是「强杀 + 换新窗口号」的假热重启（含五条代码证据）；本次给 UI 补一条与 stdio 同语义、换 WS 传输的 `suspend → 视图状态入池 → 等退出 → 同一 window_id 重拉 → 推回切片`；三条新帧名、`ui.lifecycle` 能力、`uiSuspendGrace` 退出宽限、默认 UI / 飞书的状态 schema 与恢复顺序、tree.agent「中断定性权归旧世」的语义修正、S1~S7 切片与 17 条验收清单 |
| [conversation-scroll-jitter-recon.md](conversation-scroll-jitter-recon.md) | **默认 UI 对话页滚动抖动 / 跳动 / 滚不动的因素清单（P0~P5，只收集不修改）**：按模型与列表、面板与数据流、渲染与行高、跟随贴底、滑块与输入设备、帧路径与环境六组登记 47 条因素（每条带 file:line 与触碰的不变量），五条最像真机症状的组合链与验证顺序；**含 2026-11-26 真机视频取证（逐帧位移/重排判定、-249px 两次复位、25 次画面变化 0 次连续位移）与插卡位移 widget 探针**，并据此补记 6 条、把 P1 由 7 条复判为 11 条；**§10 为当日二次核对（只读）**：新增 2-11「挂起续跑把阅读位置拽回窗口最新端 + `following` 落成假」、坐标对照表（热重启改造后面板侧漂移最大）、S1 未开工与探针文件缺失 |
| [conversation-loading-and-density-recon.md](conversation-loading-and-density-recon.md) | **对话页三症状侦查（2026-12-02 语义修正，只侦查不修改）**：滚到假顶端后彻底滚不动（最顶上总是一组折叠工具）/ 折叠组的**显示数据**被一次性拉进内存（详情早已懒加载）/ **展开后**太密；根因收束为"折叠组只是渲染成零高度，列表仍按原始行数构建、补页、裁剪"——探针 A 证明 500 条折叠工具会构建 500 个零高度子项（首帧 517ms）、探针 B 证明无输入 20 帧内连锁补页 94 次、窗口 210→5004 行而 `pixels/max` 卡在 72/72；另记滚轮输入丢量（0.8/1.5 阻尼少 27%/31%）与展开组组尾高度账多算一条控制条；运行版本 1.0.36 二进制已含 `tool-row-marker`/`collapsed-run-marker`（纯文本行）并实机截图核对；给出"组摘要显示数据 + visualRow 投影"、预取刹车、硬上限、展开态留白四刀与 TC-LOAD-01~06 / TC-DENSITY-01 |
| [pluginization/session-auto-title-plan.md](pluginization/session-auto-title-plan.md) | **会话自动命名（TITLE-AUTO）方案**：路线 3 两段式（首条消息规则即时出标题 → 首轮收尾 LLM 精修一次）；复用 `session.rename` 写库 + `session_renamed` 广播，核心/协议零改动；哨兵值 + pending 值双判据保护手动改名；默认会话、配置面、T1~T3 切片与 TC-TITLE-01~14，D1~D4 待拍板 |
| [pluginization/agent-context-handover-and-snapshot-recon.md](pluginization/agent-context-handover-and-snapshot-recon.md) | **上下文 handover 与系统提示词快照留档（车道 R）**：`prompts.jsonl` 版本化留档（含摘要的 `effective_system`、sha256 去重、REST 历史/版本查询）；`handover` 工具写 pending、轮边界显式摘要 + 显式切点重建（同一模型，不换模型）；不做 head；S1~S3 切片、切点算法与测试清单 |
| [ssh-tunnel-protocol.md](ssh-tunnel-protocol.md) | **SSH 执行器「中转站」协议**：core ⇄ ssh_executor 插件 ⇄ tree_agent 三层的消息面、错误码、分块帧、版本协商、后台任务落盘台账与 PTY 契约（中转站 =「处理拓展点位」：首选 `ssh.execute` 点位投递、`tunnel.*` 作兼容层） |
| [scroll-jitter-fix-plan.md](scroll-jitter-fix-plan.md) | **中栏对话页滚动问题根治计划（SCROLL-FIX，S1~S7 分期）**：把位置收成「视口锚点事务」+「目标制滚动推进器」两根梁，删掉补白帧后猜 / sticky 跳底布尔 / `maxScrollExtent` 当判据三套机制；冻结 P-1~P-7 不变量与 7 条补丁红线、TC-SC-01~17 验收用例、改前改后量化门槛（单帧位移 ≤8px、连续位移帧 ≥60%、锚点位移 ≤0.5px）、各期范围/规模/风险/回滚；**D1~D5 已拍板**（S4 缓动推进 + 临界阻尼、S6 按像素补页、每期一个验收包、S5 删 3 个跨帧布尔、2-11 并入 S5）；**S1 已落地**：`test/scroll_probe.dart`（逐帧探针 + 已知红门禁）+ `test/scroll_invariants_test.dart`（TC-SC-00~17，基线红 12 / 绿 5） |
| [tmarkdown-and-file-explorer-recon.md](tmarkdown-and-file-explorer-recon.md) | **TMarkDown 自研渲染轮子 + 右侧文件浏览器 + 右键工具栏（侦查与计划已定稿，D1~D12 已拍板，未实施）**：**主索引**（全貌、结论速览、接线总图六个插座、拍板记录、W/T 任务拆分、门禁与范围），细节按主题分五册 —— [A 需求→现状](tmarkdown/A-requirements-vs-status.md)（逐条对证据）/ [B 侦查详情](tmarkdown/B-recon-details.md)（搬运式布局、二进制三套口径、大文件规模、引擎缺口、附件证据链）/ [C 文件浏览器方案](tmarkdown/C-file-explorer.md)（tab 三条、树 reveal、分块读、二进制卡、快捷键）/ [D 右键菜单方案](tmarkdown/D-context-menu.md)（统一入口与定值，M2 默认 48px/300ms/16 的三个数字）/ [E TMarkDown 能力](tmarkdown/E-tmarkdown-capabilities.md)（内嵌文件卡与媒体、懒渲染、折叠、HTML/流程图、渲染态编辑、附件持久化）/ [F 分期与规模](tmarkdown/F-phasing.md)（**7 期划分**、每期改动文件清单与实测行数、依赖与 5 分钟验收点） |
| [message-render-plan.md](message-render-plan.md) | **消息渲染重写计划（中栏纯文本 + 自研 Markdown + 自研 LaTeX）**：取消工具/内容卡片与复制按钮、用户消息留轻底与代码块留浅底、工具行「标识 名称 内容 >」、折叠组「运行命令×12 · 编辑×8 · 读取×3 · 思考×13 >」与展开树形 `│`/`V`、系统提示（notice）与半途消息（无气泡时间线段）、自研引擎结构（block/inline AST + 记忆化 + 定居分块）、首批 9 项 Markdown 语法、LaTeX 首批符号、跨行框选口径（视觉优先，公式可 WidgetSpan）、M1~M4 分期与红线、与 SCROLL-FIX 的耦合；**R-D1~R-D8 已拍板** |
| [real-data-verification.md](real-data-verification.md) | **真实会话数据验收（2026-11-27）**：把当前会话最近 400 行显示行做成只读快照 fixture，跑六项实测——切入首帧 ≈510ms（窗口化只排 4 行）、静置 12 帧行高 0 变化 / pixels 0 漂移、连滚 400 格稳定推进且单帧 ≤8px（台阶 0、卡顿 0、不丢内容）、折叠展开控制条漂移 0.00px（pixels 补偿 250px）、阻尼 0.3/0.8/1.5 的 10 格位移 62/120/120px（**0.8 以上被"单帧 8px"天花板吸收，需拍板 a 保无台阶 / b 保阻尼可感**）；并记录本轮抓到的 3 个真 bug（滚轮基准被重置、ticker 首拍哨兵用 `Duration.zero`、单帧缺封顶） |
| [known-issues.md](known-issues.md) | 已知问题台账（现象 / 根因 / 修复 / 验证 / 遗留），按发现顺序编号 |
| [../CHANGELOG.md](../CHANGELOG.md) | 版本变更记录（自首个开源版本 1.0.0 起） |

各模块的 README（职责 / 入口 / **不变量** / 测试）：
[tree_core](../packages/tree_core/README.md) ·
[tree_protocol](../packages/tree_protocol/README.md) ·
[tree_local_exec](../packages/tree_local_exec/README.md) ·
[tree_core_cli](../packages/tree_core_cli/README.md) ·
[lib（Flutter UI）](../lib/README.md) ·
[插件仓（tree-plugins，本地 clone 在 `plugins/`）](../plugins/README.md)

tree_core 内部的 6 个平台模块（`plugin` / `server` / `settings` / `store` / `util` / `ws`）各自也有 README
（文件清单 + 不变量 + 测试）：见 [tree_core 的模块地图](../packages/tree_core/README.md#模块地图)。
领域模块（agent / 文件 / 执行器）的 README 在插件仓各插件下。

## 归档（历史，不再更新）

服务端线（Python 后端）与更早形态的文档都收在 [archive/](archive/README.md)：M9 的 14 项决策实施记录、
"8 大项改造"的评审 / 方案 / 测试报告、最初的 SSH 设计、team 工具诊断与改造记录、某次运行的团队编制。
**M9 决策的"现在是什么口径"已整合进 [architecture.md §14](architecture.md)**；
**与现行文档冲突时以现行文档为准。**

## 写文档的要求

见 [CONTRIBUTING.md §3 文档制度](../CONTRIBUTING.md)：先说结论再给证据、给路径与符号名、
命令可直接复制、不写个人绝对路径；模块行为改动必须同步该模块 README 的"不变量"节。
新增/移动文档要同步本索引（有门禁测试兜底）。
