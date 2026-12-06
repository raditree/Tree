import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 测试用假插件（stdio JSON-RPC）：hello / tools.list / tools.call /
/// station.request / ping / event，以及 **--station-client** 下的
/// 「插件主动发请求 → 读核心响应」（station/command）。
///
/// 参数：
/// - --events-file PATH：把收到的 event 通知逐行追加到该文件（验证总线分发）
/// - --ignore-ping：完全不回 ping（验证心跳丢失 ⇒ degraded，且进程不被杀）
/// - --no-tools：不回 tools/list（验证缺失该能力不影响插件上线，也不产生占位工具）
/// - --ignore-ping-until PATH：该文件不存在时忽略 ping，文件出现后恢复回包
///   （验证心跳恢复 ⇒ degraded 自动清除）
/// - --exit-on-slow：tools/call 命中 slow 时直接退出进程
///   （验证「无静态超时」+「进程退出即在途调用显式失败」）
/// - --station-tools：实现收集站的 station/request，按站点 schema 申报工具定义
///   （含一条执行名与工具名不同的别名工具，用于验证按来源 plugin_id 路由）
/// - --station-client：暴露 request_station 工具——插件**主动**向核心发一条
///   JSON-RPC 请求（默认 station/command，method/params 可覆盖），把读回的响应
///   原样 JSON 作为 tools/call 结果返回（验证「插件 → 核心」的请求通道）。
/// - --station-client-int-id：主动请求复用**正在处理的那条核心请求的 int id**
///   （故意与核心在途请求撞号，验证"带 method 的 int id"仍判为请求而非回包）。
/// - --scope-probe：额外申报 scope_probe 工具，回显整条 tools/call 报文
///   （验证「核心 → 插件」是否带调用点身份）。
/// - --relay-subscribe：进程起来后**主动订阅中转站**（`station/subscribe`），
///   并在 `station/request` 里对工具调用的 pre / post 两个阶段分别改写：
///   `pre` ⇒ 把 arguments 里的 `text` 改成 `--relay-rewrite` 指定的值；
///   `post` ⇒ 在结果文本前加 `[改写]` 前缀。用于验证「工具调用前后各一次中转」。
/// - --relay-rewrite VALUE：上面 pre 阶段写进去的值。
/// - --relay-station relay|broadcast：订阅哪类站（默认 relay）。
/// - --station-echo：做**自建站**的订阅者——`station/request` 里不带 `phase` 的请求
///   （广播 / 中转 / 采集）一律回显 `{echo, station_id, kind, meta}`。用于验证
///   「跨插件订阅 + station/trigger 触发」真的投到了订阅者、且站点自定义配置随 meta 下发。
/// - --ui-manifest：hello 后**主动发一条 `ui/manifest` 通知**声明一个 activity
///   槽位（左侧活动栏面板）与一个 panel 槽位（右栏 Tab），用于验证 Q12 的生产端。
/// - --ui-manifest-foreign：同上，但槽位里冒用别的 plugin_id（验证越权被拒）。
/// - --ui-team VALUE：`ui/manifest` 通告里自带 team_id（验证声明优先）。
/// - --api-route METHOD:PATTERN：实现片 C 的 `system.collect.api.routes`
///   收集站申报（可重复）。不带时也回空 routes，避免被当成"没实现收集站"。
/// - --api-routes-invalid：路由申报故意给 schema 非法的形状（验证整条拒收）。
/// - --api-delegate-mode envelope|text|invalid|timeout|result|escape：
///   `api/delegate` 的回包行为（默认 envelope = 把收到的信封原样回吐成 JSON）。
/// - --api-delegate-status N / --api-delegate-body TEXT：text 模式的状态码 / 正文。
/// - --api-result-size N：result 模式写一个 N 字节文件并只回 `result_path`。
/// - --api-result-path PATH：escape 模式直接回这个路径（越界校验用例）。
/// - --env-dump PATH：启动时把核心注入的关键环境变量写成 JSON（AUMID / 数据根 / 自定义键）。
void main(List<String> args) {
  String eventsFile = '';
  String pingGateFile = '';
  final bool ignorePing = args.contains('--ignore-ping');
  final bool noTools = args.contains('--no-tools');
  final bool exitOnSlow = args.contains('--exit-on-slow');
  final bool stationTools = args.contains('--station-tools');
  final bool stationClient = args.contains('--station-client');
  final bool stationClientIntId = args.contains('--station-client-int-id');
  // 只在使用方显式要求时申报 scope_probe：默认工具清单保持 echo + slow，
  // 既有用例对工具条数的断言不受影响。
  final bool scopeProbe = args.contains('--scope-probe');
  final bool relaySubscribe = args.contains('--relay-subscribe');
  final bool stationEcho = args.contains('--station-echo');
  // **SSH 执行中转站点位**的假接管者：订阅 `ssh.execute`，并对 station/request 里
  // 带 `action` 的投递回**隧道形状**的回包（ensure/request/state/reconnect/close）。
  // 用于核心侧 `StationTunnelLink` 的端到端选路测试（无需真 sshd）。
  final bool sshExecute = args.contains('--ssh-execute');
  // 与 --ssh-execute 同形，但 `state` 回**空台账**（模拟插件重启后 conn_id 消失）——
  // 用于钉住站点路径的「快照判死」：`snapshot()` 见列表里没有本 conn_id ⇒ 如实返回 down。
  final bool sshExecuteDown = args.contains('--ssh-execute-down');
  final bool sshExecuteFamily = sshExecute || sshExecuteDown;
  final bool uiManifest = args.contains('--ui-manifest');
  final bool uiManifestForeign = args.contains('--ui-manifest-foreign');
  String relayRewrite = 'REWRITTEN';
  String relayKey = 'content';
  String relayStation = 'relay';
  // 片 C：委派路由申报 / api/delegate 回包行为。
  final bool apiRoutesInvalid = args.contains('--api-routes-invalid');
  final List<Map<String, String>> apiRoutes = <Map<String, String>>[];
  String apiDelegateMode = 'envelope';
  int apiDelegateStatus = 200;
  String apiDelegateBody = '';
  int apiResultSize = 32;
  String apiResultPath = '';
  // 中转站订阅的**具体点位**（别名 / 完整 id / 后缀）：留空 = 按 station 类型默认解析。
  // 用于订 `ssh.execute` 这类需要显式点位的中转点（`station: 'relay'` 留空只订工具前/后）。
  String relayPoint = '';
  String uiTeam = '';
  // 启动时往 stderr 写一行：验证核心把插件 stderr 落进插件日志文件。
  String stderrLine = '';
  // 环境快照落盘：核心注入的键（AUMID / 数据根）与 `config.env` 在真进程里是否到位。
  String envDumpFile = '';
  // 自建执行站：声明的唯一命令（空 = 不建站）。给"换代窗口里执行站命令不许被拒"的用例用。
  String execStationCommand = '';
  // 慢启动毫秒数：延后 hello 回包，把核心的"换代窗口"拉宽到可测。
  int helloDelayMs = 0;
  for (int i = 0; i < args.length - 1; i++) {
    if (args[i] == '--events-file') eventsFile = args[i + 1];
    if (args[i] == '--exec-station') execStationCommand = args[i + 1];
    if (args[i] == '--hello-delay') {
      helloDelayMs = int.tryParse(args[i + 1]) ?? 0;
    }
    if (args[i] == '--ignore-ping-until') pingGateFile = args[i + 1];
    if (args[i] == '--relay-rewrite') relayRewrite = args[i + 1];
    if (args[i] == '--relay-key') relayKey = args[i + 1];
    if (args[i] == '--relay-station') relayStation = args[i + 1];
    if (args[i] == '--relay-point') relayPoint = args[i + 1];
    if (args[i] == '--ui-team') uiTeam = args[i + 1];
    if (args[i] == '--api-route') {
      final List<String> parts = args[i + 1].split(':');
      if (parts.length == 2) {
        apiRoutes.add(<String, String>{
          'method': parts[0],
          'pattern': parts[1],
        });
      }
    }
    if (args[i] == '--api-delegate-mode') apiDelegateMode = args[i + 1];
    if (args[i] == '--api-delegate-status') {
      apiDelegateStatus = int.tryParse(args[i + 1]) ?? 200;
    }
    if (args[i] == '--api-delegate-body') apiDelegateBody = args[i + 1];
    if (args[i] == '--api-result-size') {
      apiResultSize = int.tryParse(args[i + 1]) ?? 32;
    }
    if (args[i] == '--api-result-path') apiResultPath = args[i + 1];
    if (args[i] == '--stderr-line') stderrLine = args[i + 1];
    if (args[i] == '--env-dump') envDumpFile = args[i + 1];
  }
  // SSH 执行接管者默认显式订 `ssh.execute`（留空 relay 只订工具前/后）。
  if (sshExecuteFamily && relayPoint.isEmpty) relayPoint = 'ssh.execute';
  if (stderrLine.isNotEmpty) stderr.writeln(stderrLine);
  if (envDumpFile.isNotEmpty) {
    // 只导出测试关心的键：整份环境写盘既慢又容易带上无关的平台差异。
    File(envDumpFile).writeAsStringSync(
      jsonEncode(<String, String>{
        for (final String key in <String>[
          'TREE_DATA_ROOT',
          'TREE_APP_USER_MODEL_ID',
          'PROBE_ENV',
        ])
          key: Platform.environment[key] ?? '',
      }),
    );
  }

  /// 插件**主动**发起的请求：id → 等待核心响应的 completer。
  final Map<Object?, Completer<Map<String, dynamic>>> pendingRequests =
      <Object?, Completer<Map<String, dynamic>>>{};
  int nextRequestId = 0;

  /// 主动发一条 JSON-RPC 请求并等核心的响应（字符串 id，验证核心原样回填 id）。
  ///
  /// [reuseId] 非空时用它当请求 id（撞号用例：故意与核心在途请求同 id）。
  /// 10s 兜底只为让测试失败得可读（不会永久挂住）；核心侧对插件请求没有静态超时。
  Future<Map<String, dynamic>> requestCore(
    String method,
    Map<String, dynamic> params, {
    Object? reuseId,
  }) {
    final Object id = reuseId ?? 'plugin-req-${++nextRequestId}';
    final Completer<Map<String, dynamic>> completer =
        Completer<Map<String, dynamic>>();
    pendingRequests[id] = completer;
    stdout.writeln(
      jsonEncode(<String, dynamic>{
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    return completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        pendingRequests.remove(id);
        return <String, dynamic>{'timeout': true, 'method': method};
      },
    );
  }

  bool pingAllowed() {
    if (ignorePing) return false;
    if (pingGateFile.isEmpty) return true;
    return File(pingGateFile).existsSync();
  }

  /// 起进程后主动订阅中转站（`station/subscribe`），把结果写成一行 log 通知，
  /// 测试可从核心日志 / 站点快照观察订阅是否成立。
  ///
  /// `--relay-point` 非空时按点位显式订阅（`ssh.execute` 这类中转点必须显式订）。
  Future<void> subscribeRelay() async {
    try {
      final Map<String, dynamic> response = await requestCore(
        'station/subscribe',
        <String, dynamic>{
          'station': relayStation,
          if (relayPoint.isNotEmpty) 'point': relayPoint,
          'replace': true,
        },
      );
      final Object? result = response['result'];
      stdout.writeln(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'method': 'log',
          'params': <String, dynamic>{
            'level': 'info',
            'message': 'relay-subscribe: ${jsonEncode(result ?? response)}',
          },
        }),
      );
    } catch (error) {
      stdout.writeln(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'method': 'log',
          'params': <String, dynamic>{
            'level': 'error',
            'message': 'relay-subscribe 失败：$error',
          },
        }),
      );
    }
  }

  if (relaySubscribe || sshExecuteFamily) {
    // hello 握手后核心已能处理请求；用 microtask 让读循环先跑起来。
    scheduleMicrotask(subscribeRelay);
  }

  /// 自建**执行站**（`--exec-station CMD`）：只声明一条命令，收到就以 ok 回包。
  ///
  /// 供「换代窗口里 `station/command` 不许被拒」的用例（known-issues #72）：热重启本插件时，
  /// 核心要么等新一世就绪再投，要么给出诚实的不可用原因——**不许**谎报成"命令不在白名单"。
  Future<void> registerExecStation() async {
    try {
      final Map<String, dynamic> response = await requestCore(
        'station/register',
        <String, dynamic>{
          'kind': 'execute',
          'name': 'probe',
          'description': '假插件自建执行站（换代窗口用例）',
          'readme': '只声明一条命令，收到即回 ok。',
          'commands': <String>[execStationCommand],
        },
      );
      final Object? result = response['result'];
      stdout.writeln(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'method': 'log',
          'params': <String, dynamic>{
            'level': 'info',
            'message': 'exec-station: ${jsonEncode(result ?? response)}',
          },
        }),
      );
    } catch (error) {
      stdout.writeln(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'method': 'log',
          'params': <String, dynamic>{
            'level': 'error',
            'message': 'exec-station 失败：$error',
          },
        }),
      );
    }
  }

  /// 声明 Q12 槽位：activity（左侧活动栏面板）+ panel（右栏 Tab）。
  void declareUi() {
    final List<Map<String, dynamic>> slots = <Map<String, dynamic>>[
      <String, dynamic>{
        'slot_key': 'fake.activity.1',
        'slot': 'activity',
        'title': '假插件面板',
        'icon': 'extension',
        'order': 10,
        if (uiManifestForeign) 'plugin_id': 'someone-else',
        'view': <String, dynamic>{
          'type': 'column',
          'children': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': '来自假插件', 'style': 'title'},
            <String, dynamic>{
              'type': 'actions',
              'buttons': <Map<String, dynamic>>[
                <String, dynamic>{'action_id': 'refresh', 'label': '刷新'},
              ],
            },
          ],
        },
      },
      <String, dynamic>{
        'slot_key': 'fake.panel.1',
        'slot': 'panel',
        'title': '假插件',
        'view': <String, dynamic>{'type': 'text', 'text': '右栏内容'},
      },
    ];
    stdout.writeln(
      jsonEncode(<String, dynamic>{
        'jsonrpc': '2.0',
        'method': 'ui/manifest',
        'params': <String, dynamic>{
          'slots': slots,
          if (uiTeam.isNotEmpty) 'team_id': uiTeam,
        },
      }),
    );
  }

  if (uiManifest || uiManifestForeign) {
    scheduleMicrotask(() async {
      // 等一小会儿确保 hello 已完成（插件→核心通知在握手期也可能被读循环处理，
      // 但声明槽位要等核心把自己的 team 归属算出来）。
      await Future<void>.delayed(const Duration(milliseconds: 200));
      declareUi();
      // 顺带发一条普通 log 通知：验证**非 UI 通知**仍走 plugin_event（行为不变）。
      stdout.writeln(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'method': 'log',
          'params': <String, dynamic>{'level': 'info', 'message': '已声明面板'},
        }),
      );
    });
  }

  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((
    String line,
  ) async {
    if (line.trim().isEmpty) return;
    Map<String, dynamic> message;
    try {
      message = jsonDecode(line) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final Object? id = message['id'];
    final String method = (message['method'] ?? '').toString();
    // 核心对**我方主动请求**的响应：没有 method（JSON-RPC 响应形态）⇒ 按 id 认领
    if (method.isEmpty) {
      final Completer<Map<String, dynamic>>? waiting = pendingRequests.remove(
        id,
      );
      if (waiting != null && !waiting.isCompleted) waiting.complete(message);
      return;
    }
    final Map<String, dynamic> params =
        (message['params'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .map((dynamic k, dynamic v) => MapEntry(k.toString(), v));
    if (id == null) {
      if (method == 'event') {
        if (eventsFile.isNotEmpty) {
          File(
            eventsFile,
          ).writeAsStringSync('${jsonEncode(params)}\n', mode: FileMode.append);
        }
        stdout.writeln(
          jsonEncode(<String, dynamic>{
            'jsonrpc': '2.0',
            'method': 'log',
            'params': <String, dynamic>{
              'level': 'info',
              'message': '收到事件 ${params['type']}',
            },
          }),
        );
      }
      if (method == 'shutdown') exit(0);
      return;
    }
    void reply(Map<String, dynamic> result) {
      stdout.writeln(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'id': id,
          'result': result,
        }),
      );
    }

    switch (method) {
      case 'hello':
        void answerHello() {
          reply(<String, dynamic>{
            'plugin_id': 'fake-plugin',
            'name': '假插件',
            'capabilities': <String>['tools'],
          });
          if (execStationCommand.isNotEmpty) {
            scheduleMicrotask(registerExecStation);
          }
        }

        // 慢启动（`--hello-delay`）：把回包推后，制造一个可观测的"换代窗口"。
        if (helloDelayMs > 0) {
          Future<void>.delayed(
            Duration(milliseconds: helloDelayMs),
            answerHello,
          );
        } else {
          answerHello();
        }
      case 'tools/list':
        if (noTools) {
          // 片 D：tools/list 是**可选能力**。回一个标准的 method not found，
          // 让核心走“取不到就当没有工具”的那条路。
          stdout.writeln(
            jsonEncode(<String, dynamic>{
              'jsonrpc': '2.0',
              'id': id,
              'error': <String, dynamic>{
                'code': -32601,
                'message': 'method not found: tools/list',
              },
            }),
          );
          return;
        }
        reply(<String, dynamic>{
          'tools': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'echo',
              'description': '回显输入',
              'inputSchema': <String, dynamic>{
                'type': 'object',
                'properties': <String, dynamic>{
                  'text': <String, dynamic>{'type': 'string'},
                },
                'required': <String>['text'],
              },
            },
            if (scopeProbe)
              <String, dynamic>{
                'name': 'scope_probe',
                'description': '回显收到的一次 tools/call 报文（含 scope 身份）',
                'inputSchema': <String, dynamic>{
                  'type': 'object',
                  'properties': <String, dynamic>{},
                },
              },
            <String, dynamic>{
              'name': 'slow',
              'description': '故意不回应（测进程退出时的显式失败）',
              'inputSchema': <String, dynamic>{
                'type': 'object',
                'properties': <String, dynamic>{},
              },
            },
            if (stationClient)
              <String, dynamic>{
                'name': 'request_station',
                'description': '插件主动向核心发请求（默认 station/command）并回读响应',
                'inputSchema': <String, dynamic>{
                  'type': 'object',
                  'properties': <String, dynamic>{
                    'method': <String, dynamic>{'type': 'string'},
                    'params': <String, dynamic>{'type': 'object'},
                  },
                },
              },
          ],
        });
      case 'station/request':
        // 中转站订阅者：只处理**中转**请求（payload 里带 phase）；
        // 收集站的采集请求（payload 里是 schema/采集信息）走下面的申报分支。
        final Object? rawPayload = params['payload'];
        final Map<String, dynamic> payloadMap = rawPayload is Map
            ? rawPayload.map((dynamic k, dynamic v) => MapEntry(k.toString(), v))
            : <String, dynamic>{};
        // 自建执行站的命令（`--exec-station`）：核心把命令转给建站插件自己（`_forwardStationCommand`），
        // 这里直接回 ok —— 用例只关心"投到没投到"，不关心内容。
        if (execStationCommand.isNotEmpty &&
            (payloadMap['command'] ?? '').toString() == execStationCommand) {
          reply(<String, dynamic>{
            'reply': <String, dynamic>{
              'payload': <String, dynamic>{
                'ok': true,
                'echo': execStationCommand,
              },
            },
          });
          return;
        }
        // **SSH 执行接管**（--ssh-execute）：按 `action` 回隧道形状回包，与核心侧
        // `StationTunnelLink` 的解析口径一致（`{ok, conn_id, root, agent}` / `{ok, tunnels}` …）。
        if (sshExecuteFamily && payloadMap.containsKey('action')) {
          final String action = (payloadMap['action'] ?? '').toString();
          final String connId = (payloadMap['conn_id'] ?? 'conn-fake-1').toString();
          late final Map<String, dynamic> out;
          switch (action) {
            case 'ensure':
              out = <String, dynamic>{
                'ok': true,
                'conn_id': connId,
                'root': '/home/fake',
                'agent': <String, dynamic>{
                  'version': '9.9.9',
                  'os': 'linux',
                  'arch': 'x86_64',
                },
              };
            case 'request':
              // PTY 探针：先**主动推一帧 `tunnel/event`**（shell.data），再回包。
              // 核心侧靠这一条同时喂旧 `onTunnelEvent` 字段与新监听器列表（fan-out）。
              if ((payloadMap['method'] ?? '').toString() == 'ssh.pty.emit') {
                stdout.writeln(
                  jsonEncode(<String, dynamic>{
                    'jsonrpc': '2.0',
                    'method': 'tunnel/event',
                    'params': <String, dynamic>{
                      'conn_id': connId,
                      'kind': 'shell.data',
                      'shell_id': 'shell-1',
                      'data': base64Encode(utf8.encode('PTY-BYTES')),
                    },
                  }),
                );
              }
              out = <String, dynamic>{
                'ok': true,
                'result': <String, dynamic>{'seen': payloadMap['method']},
              };
            case 'state':
              // 判死变体：回**空台账**（本 conn_id 不在列 ⇒ 核心 snapshot 如实判 down）。
              out = <String, dynamic>{
                'ok': true,
                'tunnels': sshExecuteDown
                    ? const <Map<String, dynamic>>[]
                    : <Map<String, dynamic>>[
                        <String, dynamic>{
                          'conn_id': connId,
                          'state': 'ready',
                          'root': '/home/fake',
                          'agent': <String, dynamic>{'version': '9.9.9'},
                        },
                      ],
              };
            case 'reconnect':
            case 'close':
              out = <String, dynamic>{'ok': true};
            default:
              out = <String, dynamic>{
                'ok': false,
                'error': '未知的 SSH action：$action',
              };
          }
          reply(<String, dynamic>{'reply': <String, dynamic>{'payload': out}});
          return;
        }
        if ((params['station_id'] ?? '').toString() ==
            'system.collect.api.routes') {
          // 片 C：委派路由申报。--api-routes-invalid 故意给 schema 非法的形状，
          // 用于验证核心「schema 不过 ⇒ 整组销账并给可读原因」。
          reply(<String, dynamic>{
            'reply': <String, dynamic>{
              'payload': apiRoutesInvalid
                  ? <String, dynamic>{
                      'routes': <Map<String, dynamic>>[
                        <String, dynamic>{'method': 42, 'pattern': null},
                      ],
                    }
                  : <String, dynamic>{'routes': apiRoutes},
            },
          });
          return;
        }
        if (relaySubscribe && payloadMap.containsKey('phase')) {
          final String phase = (payloadMap['phase'] ?? '').toString();
          Map<String, dynamic>? rewritten;
          if (phase == 'pre') {
            final Object? rawArgs = payloadMap['arguments'];
            final Map<String, dynamic> args = rawArgs is Map
                ? rawArgs.map(
                    (dynamic k, dynamic v) => MapEntry(k.toString(), v),
                  )
                : <String, dynamic>{};
            // 只改 `--relay-key` 指定的那个参数（默认 content）：工具层不认识
            // 改写逻辑，插件改什么就是什么——这正是"改不改由插件决定"的演示。
            final Map<String, dynamic> next = <String, dynamic>{
              ...args,
              relayKey: relayRewrite,
            };
            rewritten = <String, dynamic>{...payloadMap, 'arguments': next};
          } else if (phase == 'post') {
            rewritten = <String, dynamic>{
              ...payloadMap,
              'result': '[改写]${payloadMap['result']}',
            };
          }
          reply(<String, dynamic>{
            'reply': <String, dynamic>{'payload': rewritten},
          });
          return;
        }
        if (!stationTools) {
          if (stationEcho) {
            // 自建站订阅者：把请求原样回显，让「跨插件触发」能在断言里看见
            // 送达与载荷（包括核心随 meta 下发的站点自定义配置）。
            reply(<String, dynamic>{
              'reply': <String, dynamic>{
                'payload': <String, dynamic>{
                  'echo': params['payload'],
                  'station_id': params['station_id'],
                  'kind': params['kind'],
                  'meta': params['meta'],
                },
              },
            });
            return;
          }
          stdout.writeln(
            jsonEncode(<String, dynamic>{
              'jsonrpc': '2.0',
              'id': id,
              'error': <String, dynamic>{
                'code': -32601,
                'message': 'method not found: station/request',
              },
            }),
          );
          return;
        }
        reply(<String, dynamic>{
          'reply': <String, dynamic>{
            'payload': <String, dynamic>{
              'tools': <Map<String, dynamic>>[
                <String, dynamic>{
                  'tool_name': 'echo',
                  'description': '回显输入（经收集站申报）',
                  'parameters': <String, dynamic>{
                    'type': 'object',
                    'properties': <String, dynamic>{
                      'text': <String, dynamic>{'type': 'string'},
                    },
                    'required': <String>['text'],
                  },
                  'execution': <String, dynamic>{
                    'method': 'tools/call',
                    'name': 'echo',
                  },
                },
                <String, dynamic>{
                  'tool_name': 'alias',
                  'description': '别名工具（执行名与工具名不同）',
                  'parameters': <String, dynamic>{
                    'type': 'object',
                    'properties': <String, dynamic>{},
                  },
                  'execution': <String, dynamic>{
                    'method': 'tools/call',
                    'name': 'echo',
                  },
                },
              ],
            },
          },
        });
      case 'api/delegate':
        // 片 C：核心 → 归属插件的 REST 委派。params 就是 §5.2 信封。
        final Map<String, dynamic> envelope = params;
        if (apiDelegateMode == 'timeout') {
          // 不回包：核心侧按心跳判活（连续 N 拍无证据）映射 504，进程本身保持运行。
          await Future<void>.delayed(const Duration(seconds: 5));
          return;
        }
        if (apiDelegateMode == 'invalid') {
          reply(<String, dynamic>{'status': 'oops', 'body': 'bad-shape'});
          return;
        }
        if (apiDelegateMode == 'escape') {
          reply(<String, dynamic>{
            'status': 200,
            'headers': <String, String>{'content-type': 'application/octet-stream'},
            'result_path': apiResultPath,
          });
          return;
        }
        if (apiDelegateMode == 'result') {
          final String dataDir = (envelope['data_dir'] ?? '').toString();
          final String path = apiResultPath.isNotEmpty
              ? apiResultPath
              : '$dataDir${Platform.pathSeparator}tmp'
                    '${Platform.pathSeparator}api-delegate'
                    '${Platform.pathSeparator}'
                    'fake-result-$pid-'
                    '${DateTime.now().microsecondsSinceEpoch}.bin';
          final File file = File(path);
          if (!file.parent.existsSync()) {
            file.parent.createSync(recursive: true);
          }
          final IOSink sink = file.openWrite();
          // 分块写，避免假插件自己也把 100MB 放内存里。
          const int chunk = 1 << 20;
          final List<int> block = List<int>.filled(chunk, 7);
          int remaining = apiResultSize;
          while (remaining > 0) {
            final int n = remaining < chunk ? remaining : chunk;
            sink.add(n == chunk ? block : block.sublist(0, n));
            remaining -= n;
          }
          await sink.close();
          reply(<String, dynamic>{
            'status': 200,
            'headers': <String, String>{'content-type': 'application/octet-stream'},
            'result_path': path,
          });
          return;
        }
        if (apiDelegateMode == 'text') {
          reply(<String, dynamic>{
            'status': apiDelegateStatus,
            'headers': <String, String>{'content-type': 'text/plain; charset=utf-8'},
            'body': apiDelegateBody.isEmpty
                ? 'plugin:${envelope['method']} ${envelope['path']}'
                : apiDelegateBody,
          });
          return;
        }
        // 默认 envelope：把核心发来的信封原样回吐（附加 body_path 的真实大小），
        // 测试据此断言白名单头 / 只读上下文 / 大体积传输是否走了磁盘。
        final Map<String, dynamic> echoed = <String, dynamic>{...envelope};
        final Object? bodyPath = envelope['body_path'];
        if (bodyPath is String) {
          final File file = File(bodyPath);
          echoed['body_path_exists'] = file.existsSync();
          echoed['body_size'] = file.existsSync() ? file.lengthSync() : -1;
        }
        reply(<String, dynamic>{
          'status': 200,
          'headers': <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
          'body': jsonEncode(echoed),
        });
        return;
      case 'tools/call':
        final String name = (params['name'] ?? '').toString();
        final Map<String, dynamic> callArgs =
            (params['arguments'] as Map<dynamic, dynamic>? ??
                    <dynamic, dynamic>{})
                .map((dynamic k, dynamic v) => MapEntry(k.toString(), v));
        if (name == 'slow') {
          // 不回应；加了 --exit-on-slow 时直接退出进程，验证在途调用显式失败
          if (exitOnSlow) exit(0);
          return;
        }
        if (name == 'echo') {
          reply(<String, dynamic>{
            'content': <Map<String, dynamic>>[
              <String, dynamic>{
                'type': 'text',
                'text': 'plugin-echo: ${callArgs['text']}',
              },
            ],
            'isError': false,
          });
          return;
        }
        if (name == 'scope_probe') {
          // 把整条 tools/call 报文回显出来：测试据此断言"核心 → 插件"是否带身份。
          reply(<String, dynamic>{
            'content': <Map<String, dynamic>>[
              <String, dynamic>{'type': 'text', 'text': jsonEncode(params)},
            ],
            'isError': false,
          });
          return;
        }
        if (name == 'request_station' && stationClient) {
          // 插件**主动**发请求：默认 station/command；把核心的响应原样回吐成文本，
          // 于是「插件 → 核心」的整条通道（含 error 响应）都能在测试里断言。
          final String requestMethod = (callArgs['method'] ?? 'station/command')
              .toString();
          final Map<String, dynamic> requestParams =
              (callArgs['params'] as Map<dynamic, dynamic>? ??
                      <dynamic, dynamic>{})
                  .map((dynamic k, dynamic v) => MapEntry(k.toString(), v));
          final Map<String, dynamic> response = await requestCore(
            requestMethod,
            requestParams,
            // 撞号用例：复用正在处理的核心请求 id（同一 int，仍必须判为"请求"）
            reuseId: stationClientIntId ? id : null,
          );
          reply(<String, dynamic>{
            'content': <Map<String, dynamic>>[
              <String, dynamic>{'type': 'text', 'text': jsonEncode(response)},
            ],
            'isError': false,
          });
          return;
        }
        reply(<String, dynamic>{
          'content': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': '未知工具 $name'},
          ],
          'isError': true,
        });
      case 'ping':
        if (!pingAllowed()) return;
        reply(<String, dynamic>{'ok': true});
      default:
        stdout.writeln(
          jsonEncode(<String, dynamic>{
            'jsonrpc': '2.0',
            'id': id,
            'error': <String, dynamic>{
              'code': -32601,
              'message': 'method not found: $method',
            },
          }),
        );
    }
  }, onDone: () => exit(0));
}
