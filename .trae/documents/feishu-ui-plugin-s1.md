# 飞书远程控制 UI 插件 · S1 骨架实施计划

## Context

需求：新增 `runtime: ui` 插件 `tree.ui.feishu`，无主窗口，只有一个悬浮球；点击后弹出配置窗，用于把 TREE agent 接到飞书远程控制。
方案已在 `docs/pluginization/feishu-remote-control-ui-recon.md` 冻结（D1~D8）。本轮只做 **S1 骨架**：
可编译、可启动、能向核心声明身份（`plugin.manage`）、能读写本地配置、能做最小插件管理（只启停 UI 类插件）。
飞书接入（sidecar / 扫码 / 消息 / 保活 / 命令）留到 S2~S5。

本轮收尾按用户要求：**全量测试 + 全量 full 重打包**，进展只用 todo 跟踪，不写计划文档。

## 硬约束（来自既有契约与测试）

- `packages/tree_protocol/test/plugin_repo_contract_test.dart` 要求：`id == 目录名`；`version` 必须是三段数字（`0.1.0`，不能带 `+build`）；`command` 在同一 `plugins/` 下不重名 ⇒ **不能叫 `tree_ui.exe`**。
- 默认 UI 插件已使用 `tree_ui.exe`，因此本插件用 `tree_ui_feishu.exe`。
- 悬浮球声明 `plugin.manage` ⇒ 核心不再自动打开默认引导窗口，本插件必须提供最小管理面。
- 本插件**不申报 branding**（避免与默认界面的品牌图标冲突）。
- **不能照抄** `windows/runner/main.cpp` 里的 RedirectionGuard 自重启：经 explorer 重启会丢掉 `TREE_CORE_URL/TOKEN`，UI 将无法附着核心。

## 文件改动

### 新增：`plugins/tree.ui.feishu/`（已有 windows runner 骨架）

| 文件 | 内容 |
| --- | --- |
| `plugin.json` | id `tree.ui.feishu`、name `飞书远程控制`、version `0.1.0`、runtime `ui`、command `tree_ui_feishu.exe`、granularity `team`、requires.api `>=1.0 <2.0`、可选依赖 `tree.agent >=0.32.0`、`files:["**"]` |
| `pubspec.yaml` | name `tree_ui_feishu`、version `0.1.0+1`、sdk `^3.13.0`；依赖仅 `window_manager ^0.5.2`、`tray_manager ^0.7.0`、`path ^1.9.0`；dev `flutter_test` + `flutter_lints ^6.0.0` |
| `lib/app_version.dart` | `const kAppVersion = '0.1.0';` |
| `lib/io/core_attachment.dart` | 复制默认 UI 的实现（解析 `TREE_CORE_URL/TOKEN/DATA_ROOT/WINDOW_ID`）；`instanceKey` 改为 `ui:feishu:<wsBaseUrl>`，避免与默认 UI 抢同一把单实例锁 |
| `lib/io/app_user_model.dart` | 复制默认 UI 的 FFI 实现（AUMID） |
| `lib/io/single_instance.dart` | 复制默认 UI 的回环端口锁 |
| `lib/io/ui_identity.dart` | 读同目录 `plugin.json`；`capabilities: ['plugin.manage']`；`helloFrame()` **不带 branding** |
| `lib/io/core_ws.dart` | `dart:io WebSocket` 连 `$wsBaseUrl/ws?token=`；连上即发 `ui.hello`；10s 心跳 `{"type":"heartbeat"}`；指数退避重连；暴露连接状态 `ValueNotifier` |
| `lib/io/core_api.dart` | `dart:io HttpClient` + `Authorization: Bearer`：`GET /api/plugin/configs`、`PATCH /api/plugin/configs/{id}`（`{enabled:bool}`）、`POST /api/bootstrap/ticket`、`GET /api/agents`；解析函数拆成纯函数便于单测 |
| `lib/io/config_store.dart` | `<TREE_DATA_ROOT>/tree.ui.feishu/config.json` 原子读写；字段 `agentId`、`pushToolCalls=false`、`keepaliveEnabled=true`、`feishu{appId,appSecret,userCode…}` 占位；坏 JSON 回默认值 |
| `lib/io/tray_service.dart` | 托盘图标/菜单：显示悬浮球、打开配置、退出 |
| `lib/ui/shell_controller.dart` | 悬浮球 56×56 ↔ 配置窗 420×560 的右下角锚定展开/收起（`getBounds`+`setBounds`） |
| `lib/ui/floating_ball_app.dart` | 透明 `MaterialApp`；圆形悬浮球，`DragToMoveArea` 拖动，单击展开配置 |
| `lib/ui/config_window.dart` | 配置窗外壳 + 左侧/顶部 6 个页签 |
| `lib/ui/pages/connection_page.dart` | S2 占位：显示“未接入飞书”，禁用字段 |
| `lib/ui/pages/agent_page.dart` | `GET /api/agents` 只读选择（保存 `agentId`）+ “去默认界面修改”提示 |
| `lib/ui/pages/messages_page.dart` | 开关：推送工具调用（默认关）、每分钟保活（默认开） |
| `lib/ui/pages/commands_page.dart` | `/help` `/new` `/stop` `/status` 列表（S4 才执行） |
| `lib/ui/pages/security_page.dart` | S5 占位（允许的飞书用户、敏感操作确认） |
| `lib/ui/pages/plugins_page.dart` | `GET /api/plugin/configs` 过滤 `runtime == 'ui'`，Switch → `PATCH {enabled}`；停用自身二次确认；按钮用 `POST /api/bootstrap/ticket` 得到 `url` 后 `explorer` 打开 |
| `lib/main.dart` | AUMID → attach → 单实例 → window_manager（frameless/置顶/跳过任务栏/透明）→ 读配置 → 起 WS → 装托盘 → `runApp` |
| `test/ui_identity_test.dart` | hello 帧字段、无 branding、无清单不发 hello |
| `test/config_store_test.dart` | 默认值、往返、坏 JSON 回落、原子写 |
| `test/core_api_test.dart` | `configs` 只保留 UI 条目并合并 running；PATCH body；agents 解析 |
| `test/shell_controller_test.dart` | 右下角锚定的 56→420×560 展开几何（纯函数） |

### 修改：Windows 骨架

- `windows/CMakeLists.txt`：`project(tree_ui_feishu)`、`set(BINARY_NAME "tree_ui_feishu")`。
- `windows/runner/main.cpp`：删掉 RedirectionGuard/自重启与私有参数；初始窗口 **56×56**，用 `SPI_GETWORKAREA` 放到工作区右下角（留 12px 边距），标题 `飞书远程控制`。
- `windows/runner/Runner.rc`：`FileDescription/ProductName` 改 `飞书远程控制`，`OriginalFilename` 改 `tree_ui_feishu.exe`。
- 复制过来的 `generated_plugin_registrant.*` / `generated_plugins.cmake` 会在 `flutter pub get` 时按新依赖重新生成，无需手改。

### 不做（留 S2~S5）

飞书 SDK sidecar、扫码/手动注册、消息收发、单消息保活更新、命令执行、agent 配置写入、`tool/package_ui_plugin.dart` 泛化（S5 打包时再做）。

### 文档

仅追加 `docs/work-log.md` 一行、更新 `docs/project-status.md` 车道 S 状态；**不写** `feishu-remote-control-ui-recon.md`。

## 验证

1. 插件门禁：`cd plugins/tree.ui.feishu` → `flutter pub get` → `flutter analyze lib test` → `flutter test`。
2. 全量静态检查：各 Dart 包 `dart analyze`（`tree_protocol` / `tree_tunnel_protocol` / `tree_agent` / `tree_local_exec` / `tree_core` / `tree_core_cli` / `tool` / `plugins/ssh_executor` / `plugins/self_updater` / 两个 UI 插件）。
3. 全量测试（按 `docs/development.md` §4/§8，串行跑，避免计时敏感用例互相干扰）：上述包的 `dart test`；`plugins/tree.ui.default` 与 `plugins/tree.ui.feishu` 的 `flutter test`；`tree_core_cli` 需 `TREE_CORE_EXE`，无产物则先编译或标注跳过。
4. 全量 full 重打包：`dart run tool/package_windows.dart --flutter <flutter.bat> --bundle-plugins`，确认产出 `dist/tree-desktop-<ver>-windows-x64-full.zip`、自检与插件成品断言通过。
   （full 包按设计只带 headless 插件；`tree.ui.feishu` 是独立 UI 插件，本轮不出 zip。）
5. 真机冒烟：用 `tool/dev_run.ps1` 或手动给插件注入 `TREE_CORE_*` 启动，确认悬浮球出现、点击展开配置窗、插件管理页能列出并启停 UI 插件。

## 风险

- 透明/置顶/无边框在 Windows 上的表现需真机确认；首帧可能有短暂闪白（S1 接受）。
- `flutter build windows` 在提权进程里会因 RedirectionGuard 失败（known-issues #16）；若命中，改为从开始菜单/explorer 打开终端再构建。
- 全量测试耗时长，`tree_core` 计时敏感用例在多套并发时会偶发失败 ⇒ 串行执行，失败单独复跑。
