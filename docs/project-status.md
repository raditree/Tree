# 项目状态

> 只回答三件事：**现在什么阶段**、**几条车道在跑**、**每条车道下一步做什么**。
> 过去式 → [work-log.md](work-log.md)；文档索引 → [README.md](README.md)。

**当前：快速迭代**（按切片交付新能力；本期主线 PL-COMPLETE 生产线功能补齐）｜ 版本线 `1.0.23+1`
**出口**：PC-1~PC-10 切片全合入 + 全量测试绿 + 无阻塞缺陷（真模型 E2E 待有模型池环境）→ 稳定性迭代 / 发版窗口

---

## 阶段模型

| 阶段 | 允许 | 门禁 | 晋级 |
| --- | --- | --- | --- |
| 快速迭代 | 按切片交付新能力 | analyze → 受影响包测试 → 契约 | 切片全合入 + 全量绿 + 无阻塞缺陷 |
| 稳定性迭代 | 只修缺陷、补测试 | 全量测试 + E2E + 真机清单 | P0/P1 清零 |
| 发版窗口 | 只做发版工程 | 产物自检 + 全新/覆盖安装 + 回滚 | 资产发布且真机通过 |
| 维护期 | 只接用户阻断问题 | 针对性测试 + 发版前回归 | 新需求或改造立项 |
| 大版本迭代 | 跨仓/协议/架构改造 | 契约门禁 + 双轨验证 + 迁移演练 | 方案 S 系列完成 + 旧路径退役 |

## 并行车道

同一阶段内允许多条车道并行；**最多 3 条「进行中」**，各自独立提交、门禁与回滚。
状态：`进行中` / `待开始` / `排队` / `空闲`。

| 车道 | 当前一步 | 状态 | 下一步 | 方案 |
| --- | --- | --- | --- | --- |
| **A UI 移仓** | MIG-UI-7 清理与真机验收（S6） | 进行中 | 车道 D 发版 | [ui-source-migration-recon.md](pluginization/ui-source-migration-recon.md) §6 |
| **B 核心收窄** | — | 空闲（S7 已完成） | 待新任务（S9 归车道 C） | 同上 §2.5 |
| **C 去插件化** | CORE-DEPLUG-1 | 排队（最后做） | 默认界面发现 → ssh 能力判定 | 同上 §2.5 |
| **D 发版** | REL-1.0.23：两仓源码提交已推送 + 新 tag（桌面 `v1.0.23+1` / 插件 `v1.0.9` / UI 1.0.38+1），两仓 GitHub + Gitee；本批提交见 work-log 2026-12-06 | 进行中 | 出包与 Release 资产上传 | [work-log.md](work-log.md)（2026-12-06 REL-1.0.23） |
| **E 稳定性** | STAB-PL-1~9 产线与模型池问题侦查 + 落地（D1~D7 全部完成，含 D7-5 数据副本回归） | 进行中 | 真机验收产线文件窗 / 角色配置 | [production-line-stability-recon.md](pluginization/production-line-stability-recon.md) |
| **G 设置页与配色** | — | 已完成（SET-UI-1~4） | 待新任务 | [ui-settings-layout-and-neutral-theme-recon.md](pluginization/ui-settings-layout-and-neutral-theme-recon.md) §5 |
| **H 标准开发流生产线** | **Task 1~11 全部落地，PC-1~10 功能完整**：执行驱动与状态真值、结构硬门、归一化预检写入 + 复合就绪门、1 分钟理解（LLM #1 摘要 + 双查询 + RRF + `evidence_id` + 60s partial）、任务输入/附件（`.input` 落盘 + sha256 + 图片边界 + 视觉/非视觉 + PDF/Office 只存）、记忆端口（`agent.memory.get/record`，产线只存 hash/sources）、任务拆分器（PG-03~07 + plan-vN）、计划 7 块 + REQ 追踪 + 起草/批判/修正 + DEC + BG-01~08、UI 四入口 + 准备四步 + 计划审查 + 右栏 `productionTask` + 结构/归一化页 + `broadcast.task_state`（单调 seq + 3s 轮询）、稳定性（租约/fencing、幂等、事件日志/对账、独立 gate runner + `gate.json` 封签、SLO 指标） | 进行中（功能完整，PC-1~10 全部落地；剩余仅真模型 E2E） | 在有模型池/密钥的环境执行真模型 E2E（AG-11 / TC-PL-C15）；确定性 E2E 已覆盖全链路与异常五路径，前置与证据留存见 `plugins/tree.production.line/tool/e2e_real_model.md` | [production-line-product-form.md](pluginization/production-line-product-form.md) ＋ [production-line-completion-recon.md](pluginization/production-line-completion-recon.md) ＋ [production-line-gates.md](pluginization/production-line-gates.md) |
| **I 存储插件 tree.storage** | — | 已完成（ST-1~ST-6；docnorm 已接入） | 待新任务 | [tree-storage-recon.md](pluginization/tree-storage-recon.md) §7 |
| **J 模型池 kind/protocol** | — | 已完成（MP-1~MP-7；embedding 已被 DN-9 消费） | 待新任务（JEV 待产线主控） | [model-pool-kinds-recon.md](pluginization/model-pool-kinds-recon.md) §7 |
| **K 插件设置服务 tree.settings** | — | 已完成（K1~K5；真核心黑盒随 DN-2 联调） | 新任务 | [plugin-settings-recon.md](pluginization/plugin-settings-recon.md) §7 |
| **L UI 圆角化** | RND-UI-1 + S1~S4 已落地（UI 插件 `f208763`；版本随发版车道 D） | 已完成 | 真机视觉验收（深/浅、240px 窄栏、tab 溢出） | [ui-roundness-visual-upgrade-recon.md](pluginization/ui-roundness-visual-upgrade-recon.md) §4 |
| **M 核心与 UI 生命周期** | 最后一个 UI 进程退出 ⇒ 核心收尾剩余插件并退出；全部停用/卸载/从未连上 ⇒ 保持引导页模式 | 已完成 | 真机 E2E-14（托盘退出 / 直接结束 UI 进程 / 全部停用） | [ui-pluginization.md](pluginization/ui-pluginization.md) §4.1.1 ＋ `ui-pluginization_acceptance.md` D-13/E-16/E2E-14 |
| **N 记忆与上下文治理** | **M1~M8 已完成**（M8 = 重复条目止血）：水位落盘 + L2 只吃增量（重启不再全量重扫）、去重加固（先回填向量 / 去掉 tag·type 硬门 / 归一化全等必合并 / 2-gram Dice 兜底）、同题不同内容改成**双表述并存**（新的在前、旧的带日期，旧版进 L4）并写 `origins` 父级 id，`recall` 带 `来源：` 行；`merge` 增 `conflict`。M7 仍是工具面治理：`update` / `merge` / `merge_show`、`in` 直写回附相似、时间统一绝对日期。验证：`tree.agent` analyze 0、全量 **768** 项绿（新增 D19/D20 回归 7 条）、插件已打包换入并经 REST 热重启（generation 7 / health ok） | 已完成 | 存量重复清理（P1）另开任务用 `merge_show`/`merge` 治理；排期 known-issues #55 | [agent-memory-recon.md](pluginization/agent-memory-recon.md) ＋ [agent-memory-upgrade-plan.md](pluginization/agent-memory-upgrade-plan.md) §10/§11.2/§11.3/§11.4 |
| **O 热重启可靠性** | P0~P3 已落地：tree.agent 真实转储/续跑（中断轮次收尾、pending 重放）、生命周期系统广播、UI 运行态与末尾页自愈、suspend 全程日志 | 已完成 | 真机复验「agent 自调 plugin_hot_restart 不再卡住」 | [work-log.md](work-log.md)（2026-11-22 热重启） |
| **P 中栏滚动模型重写** | **R2~R3 完成 + 真机验收热修 H1~H5**（四症状「卡顿/跳动/滚到一半卡住/贴底没做好」+ 左栏锁定误报：前瞻补页、连续性失败先 `at=` 保位自愈、贴底忽略缓冲、`msg_chunk` 不再整面板 `setState`（R7 提前落地）、bridge `locked` 改传子代理视角判据；analyze 0、全量 1056 项绿）；R8 文档收尾进行中 | 进行中 | R4 新侧落后裁剪实测补偿 → R5 seek 精修 → R6 | [scroll-model-rewrite-recon.md](scroll-model-rewrite-recon.md) §4.2 |
| **Q 会话自动命名** | **T1~T3 全部落地**：规则段 + `title_source`（`e6984b9`）、LLM 精修 + 配置项（`cf5df22`）、配置接口 + 设置卡片 + 默认会话可重命名（`87c6fff`）；记忆 LLM 已泛化为「后台异步处理模型」并作为标题精修缺省模型（`899f538`），且模型链局部优先（`88aec20`） | 已完成 | 真机视觉验收：首条消息即时标题 / 首轮后精修 / 手动改名不被覆盖 / 设置卡片三处即时保存 | [session-auto-title-plan.md](pluginization/session-auto-title-plan.md) §10 |
| **R 上下文 handover 与快照留档** | **S1~S3 全部落地**：`prompts.jsonl` 版本化留档（initial/compact/handover/legacy + sha256 去重）、`handover` 工具 + pending 记录 + 轮边界整体替换（`replaceContext`，不动压缩语义）、`prompt-snapshot` 的 `history` / `?version=N`；tree.agent analyze 0、全量 **685** 项绿 | 已完成 | UI 提示词面板版本选择（S4，可后置） | [agent-context-handover-and-snapshot-recon.md](pluginization/agent-context-handover-and-snapshot-recon.md) §6 |
| **S 飞书远程控制 UI 插件** | **S1~S5 全部落地**（版本 0.2.6）：悬浮球 + 配置窗、`plugin.manage` 最小启停封装；Go sidecar（stdio 行协议、`larkws` 长连接、发消息/原地更新、扫码建应用）；控制面（命令、broadcast 订阅、单条保活、绑定白名单、群聊 @ 门槛、提问转发）；**会话级自动推送**（桌面端发起/唤醒续跑也推，中途正文补推，收尾写状态行）+ **运行中拒绝 `/new`**；**悬浮球外壳**（球=窗口右下角那颗 56×56，展开时叠在面板上、点球即收即放，无扩散绿光晕、无双击最大化；窗口改无边框 popup，修掉"最小宽度 136px 撑宽 → 球出屏 / 每轮右漂"与 DPI 双重换算；启动先上屏 + 点击/拖动 6px 阈值 + 上屏守护 + 主动重合成（复刻"改窗口尺寸"那一脚）+ 画面自检写面板）；连接/安全/消息页；打包链通用化并产出 `dist/tree-ui-feishu-0.2.6.zip`。兼容旧核心：无 `plugin.resume` 时 2s 冷启动兜底。分发：全量版支持 `--bundle-ui`（zip 按 archive 进索引，首启解到 `plugins/<id>/` 并**默认停用**）；插件仓 release 资产在 `dist/plugins-release/`。门禁：`flutter analyze` 0、插件单测 44、Go 单测全绿；`tree_core` 718 通过（2 跳过）。飞书更新链路：占位/保活用互动卡片（PATCH 只支持卡片），更新失败退化成新消息 | 已完成（待真机验收） | 真飞书验收：自动推送（桌面端发起 / 唤醒续跑 / 中途正文）、运行中 `/new` 被拒、扫码注册 / 绑定 / 长连接保活 / 提问回答 / 群聊 @；两处既有协议债见 work-log 2026-11-25 | [feishu-remote-control-ui-recon.md](pluginization/feishu-remote-control-ui-recon.md) §10/§11 |
| **U agent 交互六项修复** | **六项全部落地**（插件仓 `e5968a9`）：工具关停真停（关闭竞速 + `local.exec.cancel` 杀本机进程树）、压缩中状态（`compacting`）与压缩期先储存、`direct` 消息改"下一次空窗期注入"（界面先储存，agent 报 `insert_point` 空窗期信号后才投递；不再等整轮）、纯附件消息、附件说明段逐条标类型（多附件"无法查看"的根因是提示词语义，已用真端点探针证伪"端点不解析"）、两级停止（`stopping` 红键 + `force` 关工具，不牵涉 subagent）。`tree.agent` 709 / `local_executor` 12 / UI 1196 全绿；协议包 69 通过 + 1 红（车道 Q 遗留 #60） | 已完成 | 真机复验：右栏关真 `terminal`（进程消失）、压缩中发消息、生成中发消息当跳即答、纯附件、3 图 + 1 视频、长工具连点两次停止；SSH 侧"只收敛不杀远端"见 [known-issues.md](known-issues.md) #59 | 侦察与计划在 agent 私有目录 `.tree/<agent>/.self/plan/20261128-agent-ux-six-fixes/`（不入仓）；取舍见 [known-issues.md](known-issues.md) #59/#60 |
| **V 对话页加载与展开密度** | **S1 + S2 完成（含 Task 4、Task 5、Task 6 的 6.2/6.3）**：后端 `units` 单元分页（run 摘要、单条成组、`before`/`at`/`from`）+ `runs/{runId}` 组员按需端点 + `tree_protocol` ACL；UI `RunSummary`/`_visualRows`、主对话页切 unit（首屏/补页/定位/裁剪走单元游标）、展开按需拉组员、raw 端点自动回退；实时尾部连续工具/思考本地折叠；展开/收起控制条零位移；按消息 id 定位可自动展开 run 内部组员；`ScrollDriver` 到达目标才完成、unit 高度账本 run-aware、展开组员行距 +2、长组每 20 条分段、`kWorkingTailExempt=2`；展开组改"分窗 20 条 + 同高骨架"（异步组员到货零跳变，「展开更多」按状态行锚点原地摊开）；revision 变化显式重排 sliver，补页后 `maxScrollExtent` 真增长。验证：`tree.agent` 776、`tree_protocol` 70、UI 全量 **1215 通过**（新增 `visual_row_test`/`message_panel_units_test`/`scroll_driver_test`）；Task 6 的 6.1~6.5 已收口 | 进行中 | 剩余：实机验收（5.5 截图）；见 [spec.md](../.trae/specs/fix-conversation-loading-and-density/spec.md) | [conversation-loading-and-density-recon.md](conversation-loading-and-density-recon.md) |
| **T RENDER 消息渲染重写** | **M1~M5 全部落地**（插件 1.0.26+1 起）：中栏「纯文本 + 轻交互」；自研 Markdown 引擎（块/行内解析 + 主题缓存样式 + 渲染 + 标尺 `MdMetrics`）；卡片与复制键全撤；提问块/系统提示折叠形态；**自研 LaTeX**（上下标/希腊字母/分式/根号/求和积分，行内 `WidgetSpan`、块级居中、代码块内不渲染）；**Markdown 表格**（对齐/表头底色/横向滚动）+ **可点链接**（工作区路径 → 右栏）；全套行高标尺 ≤1px（`RowStyle`/`RowMetrics`/`RowExpandStore`）；**M5 工具行纯文本化**（悬停/选中只换字色不铺底、编辑/写入两行块 + 分段红绿增删行、形态判定收口 `ToolRowShape` 与行高标尺共用） | 进行中 | ① 真机验收 M5（两行块 / 纯文本强调 / 33px 行距）→ ② 滚动修复 S4 余项（TC-SC-09/10）与 S5/S6 | [message-render-plan.md](message-render-plan.md) §8~§11 ＋ [scroll-jitter-fix-plan.md](scroll-jitter-fix-plan.md) §S4 |
| **W LLM Responses 协议** | **R1~R9 全部落地**：`protocol=responses`（`/responses` 端点、`input`/扁平工具/`reasoning` 字段、流式事件）；工具结果经 `function_call_output.output` 直传图像/文件，Responses 失败自动回退 chat 并记日志；**推理项**（`encrypted_content` + summary）可落库并跨轮回放；**MCP 工具图像/音频**经客户端→插件→核心宿主→Agent 工具完整透传；**R8 增量上下文**（`previous_response_id` 默认关，按 `agent×session` 只存计数 + 内容指纹，压缩/换模型/改写/失败即清链，`previous_response_not_found` 同轮全量重试一次，`messages` 永远保留全量）；**R9 工具读到的音频/视频**（`read` 按魔数/扩展名识别 → `WorkspaceMediaFileResolver` 现读 → Files API 上传拿 `file_id` → Responses `input_file`；`if_audio` / `if_video` 闸门，无内联回退）。验证：R1~R7 时 `tree.agent` analyze 0、全量 **797 通过**；R8/R9 新增 `responses_codec` / `llm_session` / `llm_agent_engine` / `vision_files` / `station_tools` / `agent_runtime` 用例全绿（详见 work-log 2026-12-05）；`mcp` 23、`tree_core` plugin 相关 25 通过 | 已完成 | 真机端点验证（Responses 可用性、增量上下文连续性、推理项回放、音视频 `file_id` 上传与回退日志） | [llm-responses-protocol-recon.md](pluginization/llm-responses-protocol-recon.md) §3/§6/§7/§9 |
| **X 窗口外壳与轻提示** | **全部落地**：自绘标题栏（win32 摘 `WS_CAPTION` 保留缩放边框 + Dart 红黄绿交通灯 / 拖动区）；取消窗口最小尺寸并逐级自动折叠（Agent 列 → 右栏 <1120 → 左栏 <700），任意宽度不溢出；会话栏头部合并（标题行即当前 Agent 名 + 拖动区）；`AppToast` 全站替代 `SnackBar`（去重计数 / 悬停暂停），集成终端例外走屏右上角就地胶囊 | 已完成 | 真机视觉验收：窄窗任意缩放 / 红黄绿键 / 连续提示去重计数 / 终端反馈不遮光标 | [../plugins/tree.ui.default/lib/README.md](../plugins/tree.ui.default/lib/README.md) 不变量 38 ＋ [work-log.md](work-log.md)（2026-12-05） |
| **Y 文件面板 git 状态着色** | **已完成**：files 插件接回第 14 条 `GET /api/files/{workspaceId}/git-status`（历史 / 分支仍下线），本机 `git status --porcelain=v1 -z`、SSH 两步探测 + base64 回传，非仓库 / 无 git / 根不存在一律静默；UI 整行名字染色 + 行尾字母 + 目录聚合子项状态，增删改后重拉 | 已完成 | 真机看本机与 SSH 同口径的 `M/U/A/D/R/I` 着色 | [pluginization/ui-pluginization.md](pluginization/ui-pluginization.md) §4.5 ＋ [work-log.md](work-log.md)（2026-12-05） |
| **Z 左栏会话列表与时间线结构线** | **已完成**（2026-12-06）：左栏会话列表去掉行间横线，当前会话 / 悬停只靠底色两档（`primaryContainer` 0.40 / 0.18）区分、**文字不变色不加粗**；行左侧 pin 键（未置顶悬停才插入、已置顶常驻，点一下即置顶 / 取消置顶，出没不影响行高）；时间线连接轨与分级线线宽**拆成两项设置**（出厂 1.5 / 1.0，连接轨沿用旧键不丢老设置），粗细只动线不挪字 | 已完成 | 真机视觉验收：悬停 / 当前会话底色、pin 键出没时行不抖、设置页两个滑杆拖动即时生效 | [../plugins/tree.ui.default/lib/README.md](../plugins/tree.ui.default/lib/README.md) 不变量 36 / 39 ＋ [work-log.md](work-log.md)（2026-12-06） |

**车道 H 门控覆盖**（冻结版 [production-line-gates.md](pluginization/production-line-gates.md)）：
LG-01~07 就绪门（结构 / 文档归一化 / 包图 / 文档图 / 代码索引 / 测试映射 / 复合就绪）；
PG-00~10 计划门（7 块 / REQ 追踪 / 依赖 / 尺寸 / 写域 / 任务门控 / 集成 / 契约变更 / 迁移前置）；
TG-01~16 任务门（输入 / 依赖 / 写域 / 预算 / 就绪 / 围栏 / 租约 / 出口）；
BG-01~12 批次门（范围 / API / schema / golden / 依赖图 / 数据 / 文档 / 追踪 / 集成）；
SG-01~06 稳定性门（单执行者 / 幂等 / 崩溃恢复 / 门控防篡改 / 换模型回归 / 恢复 SLO）；
AG-01~10 已由确定性 E2E 覆盖，AG-11（真模型端到端）待有模型池环境执行。
**已知限制**：① 真模型 E2E 需本机模型池 / 密钥（见 [known-issues.md](known-issues.md) #53）；
② PDF / Office / 非视觉图片附件首版只存不读（设计性限制，见 [known-issues.md](known-issues.md) #51）。

**车道依赖**：`A：1 → 2 → 3 → 4 → 5`；`C` 必须等 `A` 的 S6 之后（行为改造不污染移仓回滚点）；
`B`、`E`、`G` 与 `A` 无依赖，可并行；`D` 需阶段切到发版窗口。
`L` 只改 UI 插件仓，与 `A` 同仓：已在 A 未触碰的文件区域内完成（按文件区域避让）。
`G` 只改 UI 插件仓，不动核心/协议；D1~D6 已有默认口径（见方案 §8），可直接开工。
`H` 必须先完成 P0 文档归一化（产线的项目资产与索引依赖它），之后按 P1→P8 顺序推进
（P7 已按用户定稿取消：不做模型硬绑定，`lfm3` 仅是新建产线模板默认值，模型由用户在模型池自选）；
P0 的语义、切片与拍板项见 [doc-normalization-recon.md](doc-normalization-recon.md) §7/§8（TREE 内插件，对目标仓库零侵入；本质=包功能收束，供产线免做全面侦查）；
`H` 的 P0 前置拆成两条独立车道：`I`（存储）与 `J`（模型池）。`DN-2` 只需 `J MP-1`（schema 兼容）即可开工；
`DN-4` 前需 `I ST-1~ST-3`（已完成）；`DN-9` 前需 `J MP-5`（已完成）；`P3` 前需 `J MP-6`（已完成）与 P8 golden set。
`H` 只新增 `tree.production.line` 插件与 UI 面，不改核心面 35 条基线；`I`/`J` 同样不新增核心点位。
`H` 的 **PL-COMPLETE 功能补齐**按三分口径处理（[§2.3](pluginization/production-line-completion-recon.md#L76-L98)）：
4 条驱动/护栏属**缺陷**（PC-1 先修）；准备阶段 UI、任务编辑、配置面、事件推送属**欠交付/新能力**，按 PC-2~PC-7 交付。
**P1 已拍板（2026-11-14）：切快速迭代，按 PC-1~PC-8 推进。**
`K`（`tree.settings`）与 `I`/`J` 无依赖，可并行；`H` 的设置项在 K 落地前用 `.docnorm/config.json` + env，不阻塞。

## 并行规则

1. 每条待办有稳定 ID（如 `MIG-UI-3`）+ 至少一个方案文档定位；口头事项不进表。
2. 车道内按方案顺序推进；跨车道依赖只在上表写一行，不隐式阻塞。
3. 同一文件区域的改动尽量不跨车道并行，避免回滚互相污染。
4. 完成即从本表移除当前一步，在 [work-log.md](work-log.md) 表格加一行，并推进“下一步”。
5. 阶段切换改顶部“当前”，并在下面追加一行记录。

## 阶段变更记录

| 日期 | 变更 | 依据 |
| --- | --- | --- |
| 2026-11-14 | **稳定性迭代 → 快速迭代**；主线切到 PL-COMPLETE 生产线功能补齐，按 PC-1~PC-8 切片交付 | 用户 2026-11-14 拍板「切到快速迭代」；方案与三分口径见 [production-line-completion-recon.md](pluginization/production-line-completion-recon.md) §2.3/§8 |
| 2026-11-12 | **大版本迭代 → 稳定性迭代**；车道 E 接产线与模型池 9 项问题，先出侦查文档 | 用户 2026-11-12 拍板：本期只侦察、只修缺陷；证据见 [production-line-stability-recon.md](pluginization/production-line-stability-recon.md) |
| 2026-11-08 | 建立本文件；判定为**大版本迭代** | 跨仓/契约/路由收窄同时进行 |
