import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:tree_core/tree_core.dart';
import 'package:tree_protocol/tree_protocol.dart';

/// 本轮片 B 的 UI 站点总线测试：
/// - 订阅通道抽象（topic 过滤 / seq / 溢出 lagged）；
/// - `ui.hello` 身份、广播站白名单、四态投递；
/// - UI 自建站生命周期与 `/api/meta` 发现面。
///
/// 只覆盖片 B 语义：routes 一律为空，不测 REST 委派（片 C）。
void main() {
  group('WS 站点通道（单元）', () {
    test('topics 过滤发生在投递时；空数组不过滤；seq 只给真正投递的帧', () async {
      final List<Map<String, dynamic>> frames = <Map<String, dynamic>>[];
      final WsConnectionOutbox outbox = WsConnectionOutbox(
        sink: frames.add,
        autoDrain: false,
      );
      final WsStationSubscriberChannel channel = WsStationSubscriberChannel(
        channelId: 'conn-1',
        pluginId: 'ui.alpha',
        stationId: 'system.broadcast',
        point: 'system.broadcast',
        scope: StationScope.parse(<String, dynamic>{}),
        topics: <String>['ping'],
        sink: frames.add,
        outbox: outbox,
      );

      await channel.deliver(_broadcastRequest('pong', 1));
      expect(channel.pendingCount, 0, reason: 'topic 不在白名单内应被过滤掉');
      await channel.deliver(_broadcastRequest('ping', 2));
      await channel.deliver(_broadcastRequest('ping', 3));
      expect(channel.lastSeq, 2);
      channel.drainNow();
      expect(frames.length, 2);
      expect(frames[0]['type'], WsOutboundType.stationDelivery);
      expect(frames[0]['state'], StationDeliveryState.data.wire);
      expect(frames[0]['seq'], 1);
      expect(frames[1]['seq'], 2);

      final WsStationSubscriberChannel wildcard = WsStationSubscriberChannel(
        channelId: 'conn-2',
        pluginId: 'ui.alpha',
        stationId: 'system.broadcast',
        point: 'system.broadcast',
        scope: StationScope.parse(<String, dynamic>{}),
        sink: frames.add,
        autoDrain: false,
      );
      await wildcard.deliver(_broadcastRequest('anything', 4));
      expect(wildcard.pendingCount, 1, reason: '空 topics 表示不过滤');
    });

    test('队列溢出发 lagged + from_seq，不静默丢帧', () async {
      final List<Map<String, dynamic>> frames = <Map<String, dynamic>>[];
      final WsStationSubscriberChannel channel = WsStationSubscriberChannel(
        channelId: 'conn-1',
        pluginId: 'ui.alpha',
        stationId: 'system.broadcast',
        point: 'system.broadcast',
        scope: StationScope.parse(<String, dynamic>{}),
        sink: frames.add,
        queueCapacity: 2,
        autoDrain: false,
      );
      for (int i = 1; i <= 5; i++) {
        await channel.deliver(_broadcastRequest('ping', i));
      }
      channel.drainNow();
      final List<Map<String, dynamic>> lagged = frames
          .where(
            (Map<String, dynamic> f) =>
                f['state'] == StationDeliveryState.lagged.wire,
          )
          .toList();
      expect(lagged, isNotEmpty, reason: '溢出必须有可诊断的 lagged 帧');
      final Map<String, dynamic> first = lagged.first;
      expect(first['from_seq'], 1, reason: 'from_seq 必须等于最早被丢掉的 data 帧序号');
      expect((first['reason'] as String).trim(), isNotEmpty);
      expect(
        frames.any(
          (Map<String, dynamic> f) =>
              f['state'] == StationDeliveryState.data.wire,
        ),
        isTrue,
        reason: '溢出后当前帧仍应继续投递（不静默丢弃）',
      );
    });
  });

  group('UI 站点总线（集成）', () {
    late Directory temp;
    late PluginBus bus;
    late CoreServer server;
    late _Client client;
    final List<_WsClient> sockets = <_WsClient>[];

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('tree_ui_station_');
      final File config = File('${temp.path}/plugins.yaml');
      await config.writeAsString('''
enabled: true
plugins:
  - id: ui.alpha
    name: Alpha UI
    command: dart
    runtime: ui
    enabled: false
  - id: ui.beta
    name: Beta UI
    command: dart
    runtime: ui
    enabled: false
  - id: headless.one
    name: Headless
    command: dart
    runtime: node
    enabled: false
  - id: legacy.binary
    name: Legacy Binary
    command: dart
    runtime: binary
    enabled: false
  - id: legacy.python
    name: Legacy Python
    command: dart
    runtime: python
    enabled: false
  - id: no.runtime
    name: No Runtime
    command: dart
    enabled: false
''');
      bus = PluginBus(
        configFile: config.path,
        log: (_) {},
      );
      server = await CoreServer.start(
        enableHeartbeat: false,
        pluginBus: bus,
        // 协议 1.1：挂起队列的时限 / 上限调小，便于在同一用例里验证补放与拒绝。
        stationPendingTtl: const Duration(milliseconds: 500),
        stationPendingCapacity: 3,
      );
      client = _Client(server);
    });

    tearDown(() async {
      for (final _WsClient socket in sockets) {
        await socket.close();
      }
      sockets.clear();
      client.close();
      await server.close();
      if (temp.existsSync()) {
        temp.deleteSync(recursive: true);
      }
    });

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 40));

    /// 等这条订阅通道**真的建好**：订阅成功必回一帧点名本站的 `reset`。
    ///
    /// 投递只给通道已建好的订阅。跨主体时序（测试直接 `station.publish`）不能靠
    /// 挂钟：满负载跑全量时 40ms 内核心还没处理到该连接的订阅帧，publish 就先跑完，
    /// 那个窗口只收到稍后的 `reset`，之后永远等不到 `data`（假红）。
    Future<void> awaitSubscribed(_WsClient ws, String stationId) => ws.until(
      (Map<String, dynamic> f) =>
          f['type'] == WsOutboundType.stationDelivery &&
          f['station_id'] == stationId &&
          f['state'] == StationDeliveryState.reset.wire,
      reason: '订阅 $stationId 应回带 reset',
    );

    /// 等核心侧状态到位：注册成功 / 站点注销**没有确认帧**，只能轮询核心。
    /// 条件可以是同步读核心，也可以是异步打 `/api/meta`。
    Future<void> waitUntil(
      FutureOr<bool> Function() condition, {
      Duration timeout = const Duration(seconds: 5),
      required String reason,
    }) async {
      final DateTime deadline = DateTime.now().add(timeout);
      while (DateTime.now().isBefore(deadline)) {
        if (await condition()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      throw TimeoutException('超时等待$reason');
    }

    /// `/api/meta` 的 `ui[].connections` 就是窗口数（见条例 20），用来观察连接增减。
    Future<int> windowCount(String pluginId) async {
      final _Res res = await client.send('GET', ApiPaths.meta);
      for (final dynamic row in (res.json['ui'] as List<dynamic>)
          .cast<Map<String, dynamic>>()) {
        if (row['plugin_id'] == pluginId) return (row['connections'] as num).toInt();
      }
      return 0;
    }

    test('终端输出站：信封缺 team_id 整帧被拒（UI 收不到），带上 team_id 才送达', () async {
      // 现场（2026-12-03）：执行器插件发布终端帧时只带了 mode_key，核心的投递闸门
      // （StationIsolation.checkMessageScope）按 fail-closed 整帧拒掉 ⇒ 终端能打开、
      // 屏幕永远空白、敲键无反应。这条用例把「插件 → 核心广播站 → UI 订阅」这一段
      // 整个钉住：真站、真 WS 桥、真 UI 订阅路径（三段各自的单测都没穿过这一段）。
      const String stationId = 'plugin.local_executor.broadcast.terminal';
      final String? error = bus.stations.register(
        BroadcastStation(
          id: stationId,
          description: '本机终端输出（测试用）',
          shared: true,
        ),
      );
      expect(error, isNull, reason: error);

      final _WsClient ws = await _connect(server);
      sockets.add(ws);
      ws.send(_hello('ui.alpha'));
      // UI 的终端订阅是**通配 scope**（不按 team / mode 收窄）：只要消息自证得了
      // 归属就必须收到——这正是「订阅侧空 = 不设条件」的口径。
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{
          'station_id': stationId,
          'scope': <String, dynamic>{},
        },
      });
      await awaitSubscribed(ws, stationId);

      final BroadcastStation station =
          bus.stations.pointFor(stationId)! as BroadcastStation;
      Map<String, dynamic> frameBytes() => <String, dynamic>{
        'type': 'terminal_output',
        'terminal_id': 'term_1',
        'bytes': base64Encode(utf8.encode('hi')),
      };

      // ① 复现现场：插件只带 mode_key（没有 team_id）⇒ 整帧被拒，不进公告板
      final StationPublishResult noTeam = await station.publish(
        topic: 'terminal.term_1.output',
        scope: StationScope.parse(<String, dynamic>{'mode_key': 'local'}),
        payload: frameBytes(),
        sourcePluginId: 'local_executor',
      );
      expect(noTeam.boardSeq, 0, reason: '被拒的帧不许进公告板');
      expect(noTeam.deliveries, isEmpty);
      expect(
        noTeam.skipped.join(),
        contains('team_id'),
        reason: '拒绝原因必须点名 team_id（否则排障只能靠猜）',
      );

      // ② 修好之后：信封带上 team_id（UI 通配订阅照收），帧按期送达
      final StationPublishResult withTeam = await station.publish(
        topic: 'terminal.term_1.output',
        scope: StationScope.parse(<String, dynamic>{
          'mode_key': 'local',
          'team_id': 'team-1',
        }),
        payload: frameBytes(),
        sourcePluginId: 'local_executor',
      );
      expect(withTeam.boardSeq, 1);
      expect(withTeam.skipped, isEmpty);
      await ws.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['station_id'] == stationId &&
            f['state'] == StationDeliveryState.data.wire,
        reason: '终端输出帧应送达 UI 订阅',
      );
      final Map<String, dynamic> data = ws.frames.firstWhere(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['station_id'] == stationId &&
            f['state'] == StationDeliveryState.data.wire,
      );
      expect(data['topic'], 'terminal.term_1.output');
      final Map<String, dynamic> payload =
          data['payload'] as Map<String, dynamic>;
      expect(payload['type'], 'terminal_output');
      expect(payload['terminal_id'], 'term_1');
      expect(base64Decode(payload['bytes'] as String), utf8.encode('hi'));
    });

    test('订阅广播站收到 data；topics 过滤；空 scope 通配', () async {
      final _WsClient ws = await _connect(server);
      sockets.add(ws);
      ws.send(_hello('ui.alpha'));

      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{
          'station_id': 'system.broadcast',
          'scope': <String, dynamic>{},
          'topics': <String>['ping'],
        },
      });
      // 每条新通道订阅成功都先发 reset（seq 从 1 重新计数）：断线重连后 UI 靠它
      // 清掉旧水位，否则会把重放的首批帧当"重复"丢掉（E2E-04 丢帧根因）。
      await awaitSubscribed(ws, 'system.broadcast');

      final BroadcastStation station =
          bus.stations.pointFor('system.broadcast')! as BroadcastStation;
      await station.publish(
        topic: 'pong',
        scope: StationScope.parse(<String, dynamic>{
          'team_id': 'team-1',
          'mode_key': 'local',
        }),
        payload: <String, dynamic>{'n': 1},
        sourcePluginId: 'headless.one',
      );
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(
        ws.frames.where(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationDelivery &&
              f['state'] == StationDeliveryState.data.wire,
        ),
        isEmpty,
        reason: 'topic 不在白名单内不应投递（订阅时的 reset 不算 data）',
      );

      await station.publish(
        topic: 'ping',
        scope: StationScope.parse(<String, dynamic>{
          'team_id': 'team-1',
          'mode_key': 'local',
        }),
        payload: <String, dynamic>{'n': 2},
        sourcePluginId: 'headless.one',
      );
      await ws.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['state'] == StationDeliveryState.data.wire,
        reason: '广播 data 帧',
      );
      final Map<String, dynamic> data = ws.frames.firstWhere(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['state'] == StationDeliveryState.data.wire,
      );
      expect(data['station_id'], 'system.broadcast');
      expect(data['point'], 'system.broadcast');
      expect(data['topic'], 'ping');
      expect(data['origin_plugin_id'], 'headless.one');
      expect((data['payload'] as Map<String, dynamic>)['n'], 2);
      expect(data['seq'], 1);
      expect((data['scope'] as Map<String, dynamic>)['team_id'], 'team-1');
    });

    test('同一条连接订阅多个广播站：每个站都能收到投递（槽位键必须带站点 id）', () async {
      final _WsClient ws = await _connect(server);
      sockets.add(ws);
      ws.send(_hello('ui.alpha'));
      // UI 启动就同时订多个广播站；订阅键位里**不含站点 id**，所以桥内部若拿它
      // 当连接内的槽位键，后一条订阅会把前一条 dispose 掉——表现为「只有最后订的
      // 那个站能收到帧，其余站的 delivered 照常涨、界面一帧都没有」。
      for (final String stationId in <String>[
        'system.broadcast',
        'system.broadcast.turn.done',
      ]) {
        ws.send(<String, dynamic>{
          'type': WsInboundType.stationSubscribe,
          'data': <String, dynamic>{'station_id': stationId, 'scope': <String, dynamic>{}},
        });
      }
      await awaitSubscribed(ws, 'system.broadcast');
      await awaitSubscribed(ws, 'system.broadcast.turn.done');

      final StationScope scope = StationScope.parse(<String, dynamic>{
        'team_id': 'team-1',
        'mode_key': 'local',
      });
      for (final String stationId in <String>[
        'system.broadcast',
        'system.broadcast.turn.done',
      ]) {
        final BroadcastStation station =
            bus.stations.pointFor(stationId)! as BroadcastStation;
        await station.publish(
          topic: 'ping',
          scope: scope,
          payload: <String, dynamic>{'station': stationId},
          sourcePluginId: 'headless.one',
        );
      }
      for (final String stationId in <String>[
        'system.broadcast',
        'system.broadcast.turn.done',
      ]) {
        await ws.until(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationDelivery &&
              f['state'] == StationDeliveryState.data.wire &&
              f['station_id'] == stationId,
          reason: '$stationId 的 data 帧',
        );
      }
    });

    test('协议 1.1：身份前到达的订阅 / 注册被挂起，hello 后按序补放并回执', () async {
      final _WsClient ws = await _connect(server);
      sockets.add(ws);

      // 故意把业务帧发在 hello 之前（known-issues #49 的原始顺序）。
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{
          'station_id': 'system.broadcast',
          'scope': <String, dynamic>{},
        },
      });
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationRegister,
        'data': <String, dynamic>{
          'kind': 'broadcast',
          'name': 'notice',
          'readme': '挂起补放',
        },
      });
      await settle();
      expect(
        ws.frames.where(
          (Map<String, dynamic> f) => f['type'] == WsOutboundType.error,
        ),
        isEmpty,
        reason: '身份未到时不得以 error 拒收（必须挂起）',
      );

      ws.send(_hello('ui.alpha'));
      await awaitSubscribed(ws, 'system.broadcast');
      await waitUntil(
        () => bus.stations.station('plugin.ui.alpha.broadcast.notice') != null,
        reason: '挂起的注册请求被补放',
      );
      final List<Map<String, dynamic>> acks = ws.frames
          .where(
            (Map<String, dynamic> f) =>
                f['type'] == WsOutboundType.stationAck,
          )
          .toList();
      expect(
        acks.any(
          (Map<String, dynamic> f) =>
              f['request'] == StationRequestName.subscribe && f['ok'] == true,
        ),
        isTrue,
        reason: '订阅成功必须有回执',
      );
      expect(
        acks.any(
          (Map<String, dynamic> f) =>
              f['request'] == StationRequestName.register && f['ok'] == true,
        ),
        isTrue,
        reason: '注册成功必须有回执',
      );

      // 白名单仍生效：中转 / 执行 / 收集站一律 not_broadcast（失败也回执）。
      for (final String stationId in <String>[
        StationHubIds.relayToolPre,
        StationHubIds.executePlugin,
        StationHubIds.collect,
      ]) {
        ws.send(<String, dynamic>{
          'type': WsInboundType.stationSubscribe,
          'data': <String, dynamic>{
            'station_id': stationId,
            'scope': <String, dynamic>{},
          },
        });
        await ws.until(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationAck &&
              f['station_id'] == stationId &&
              f['ok'] == false,
          reason: '$stationId 拒绝',
        );
        expect(
          ws.frames.lastWhere(
            (Map<String, dynamic> f) =>
                f['type'] == WsOutboundType.stationAck &&
                f['station_id'] == stationId,
          )['code'],
          StationErrorCodes.notBroadcast,
        );
      }
    });

    test('身份超时：挂起请求逐条回 identity_required；hello 后可重发', () async {
      final _WsClient ws = await _connect(server);
      sockets.add(ws);
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{
          'station_id': 'system.broadcast',
          'scope': <String, dynamic>{},
        },
      });
      await ws.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationAck &&
            f['ok'] == false &&
            f['code'] == StationErrorCodes.identityRequired,
        reason: 'TTL 到期拒绝',
      );

      ws.send(_hello('ui.alpha'));
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{
          'station_id': 'system.broadcast',
          'scope': <String, dynamic>{},
        },
      });
      await awaitSubscribed(ws, 'system.broadcast');
    });

    test('挂起队列溢出：超上限的那条回 identity_queue_overflow，不牵连已挂起请求', () async {
      final _WsClient ws = await _connect(server);
      sockets.add(ws);
      for (int i = 0; i < 4; i++) {
        ws.send(<String, dynamic>{
          'type': WsInboundType.stationSubscribe,
          'data': <String, dynamic>{
            'station_id': 'system.broadcast',
            'scope': <String, dynamic>{},
          },
        });
      }
      await ws.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationAck &&
            f['ok'] == false &&
            f['code'] == StationErrorCodes.identityQueueOverflow,
        reason: '溢出拒绝',
      );

      ws.send(_hello('ui.alpha'));
      await awaitSubscribed(ws, 'system.broadcast');
    });

    test('未知 plugin_id：error 后关闭连接', () async {
      final _WsClient ghost = await _connect(server);
      sockets.add(ghost);
      ghost.send(_hello('ui.ghost'));
      await ghost.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.error &&
            ((f['data'] as Map<String, dynamic>)['error'] as String).contains(
              'plugins.yaml',
            ),
        reason: '未知 plugin_id 拒绝',
      );
      expect(
        ((ghost.frames.first['data'] as Map<String, dynamic>)['error'] as String)
            .trim(),
        isNotEmpty,
      );
      await ghost.closed;
    });

    test('片 D：只有归一化 ui 能连；binary/python/未知/空 runtime 一律拒绝', () async {
      for (final String pluginId in <String>[
        'legacy.binary',
        'legacy.python',
        'headless.one',
        'no.runtime',
      ]) {
        final _WsClient ws = await _connect(server);
        sockets.add(ws);
        ws.send(_hello(pluginId));
        await ws.until(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.error &&
              ((f['data'] as Map<String, dynamic>)['error'] as String).contains(
                '不是 ui',
              ),
          reason: '$pluginId 不是 ui，必须拒绝',
        );
        await ws.closed;
      }
    });

    test('站点注销 / 插件下线 → closed + reason', () async {
      // 插件自建站（模拟无头插件注册后下线；站点保留但订阅必须收到 closed）。
      final String stationId = 'plugin.headless.one.broadcast.notice';
      bus.stations.register(
        BroadcastStation(
          id: stationId,
          description: '无头插件通知',
          readme: '测试用自建广播站',
        ),
      );
      final _WsClient ws = await _connect(server);
      sockets.add(ws);
      ws.send(_hello('ui.alpha'));
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{'station_id': stationId, 'scope': <String, dynamic>{}},
      });
      await awaitSubscribed(ws, stationId);

      bus.onPluginOffline?.call('headless.one');
      await ws.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['state'] == StationDeliveryState.closed.wire,
        reason: '插件下线 closed',
      );
      final Map<String, dynamic> closed = ws.frames.firstWhere(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['state'] == StationDeliveryState.closed.wire,
      );
      expect((closed['reason'] as String).trim(), isNotEmpty);

      // 显式注销同样补 closed。
      final String builtId = 'plugin.headless.one.broadcast.other';
      bus.stations.register(
        BroadcastStation(
          id: builtId,
          description: '注销测试',
          readme: '注销测试',
        ),
      );
      ws.send(<String, dynamic>{
        'type': WsInboundType.stationSubscribe,
        'data': <String, dynamic>{'station_id': builtId, 'scope': <String, dynamic>{}},
      });
      await awaitSubscribed(ws, builtId);
      bus.stations.unregister(builtId);
      await ws.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationDelivery &&
            f['station_id'] == builtId &&
            f['state'] == StationDeliveryState.closed.wire,
        reason: '站点注销 closed',
      );
    });

    test('同插件两个窗口订阅同站，各自收到投递（seq 各自从 1 开始）', () async {
      final _WsClient a = await _connect(server);
      final _WsClient b = await _connect(server);
      sockets.addAll(<_WsClient>[a, b]);
      final List<String> windows = <String>['w1', 'w2'];
      for (int i = 0; i < windows.length; i++) {
        final _WsClient ws = i == 0 ? a : b;
        // 多窗口：`ui.hello.window_id` 让连接与窗口对上（核心只记录、不做路由）。
        ws.send(_hello('ui.alpha', windowId: windows[i]));
        ws.send(<String, dynamic>{
          'type': WsInboundType.stationSubscribe,
          'data': <String, dynamic>{'station_id': 'system.broadcast', 'scope': <String, dynamic>{}},
        });
      }
      // 两个窗口都等到各自通道建好，再 publish：投递只给已建好的订阅。
      for (final _WsClient ws in <_WsClient>[a, b]) {
        await awaitSubscribed(ws, 'system.broadcast');
      }
      final BroadcastStation station =
          bus.stations.pointFor('system.broadcast')! as BroadcastStation;
      await station.publish(
        topic: 'broadcast',
        scope: StationScope.parse(<String, dynamic>{
          'team_id': 'team-1',
          'mode_key': 'local',
        }),
        payload: <String, dynamic>{'once': true},
        sourcePluginId: 'headless.one',
      );
      for (final _WsClient ws in <_WsClient>[a, b]) {
        await ws.until(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationDelivery &&
              f['state'] == StationDeliveryState.data.wire,
          reason: '两个窗口都应收到',
        );
        final Map<String, dynamic> data = ws.frames.firstWhere(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationDelivery &&
              f['state'] == StationDeliveryState.data.wire,
        );
        expect(data['seq'], 1);
      }
    });

    test('自建站：注册广播成功、注册收集/执行被拒、最后连接断开注销、关一个窗口不销毁、自环带 origin', () async {
      final _WsClient a = await _connect(server);
      final _WsClient b = await _connect(server);
      sockets.addAll(<_WsClient>[a, b]);
      a.send(_hello('ui.alpha'));
      b.send(_hello('ui.alpha'));
      await settle();

      a.send(<String, dynamic>{
        'type': WsInboundType.stationRegister,
        'data': <String, dynamic>{
          'kind': 'broadcast',
          'name': 'notice',
          'readme': '主窗口通知其它窗口',
        },
      });
      await settle();
      final String stationId = 'plugin.ui.alpha.broadcast.notice';
      // 注册成功现在有回执（协议 1.1），但仍轮询核心状态兜住帧时序。
      await waitUntil(
        () => bus.stations.station(stationId) != null,
        reason: '广播自建站注册到位',
      );

      // 收集 / 执行：WS 侧不允许（失败也走 station_ack）。
      for (final String kind in <String>['collect', 'execute', 'relay']) {
        a.send(<String, dynamic>{
          'type': WsInboundType.stationRegister,
          'data': <String, dynamic>{'kind': kind, 'name': 'bad-$kind', 'readme': 'x'},
        });
      }
      await a.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationAck &&
            f['request'] == StationRequestName.register &&
            f['ok'] == false &&
            a.frames
                    .where(
                      (Map<String, dynamic> x) =>
                          x['type'] == WsOutboundType.stationAck &&
                          x['ok'] == false,
                    )
                    .length >=
                3,
        reason: '非广播 kind 拒绝',
      );

      // 两窗口都订阅；a 触发，自己与 b 都收到，且 origin = ui.alpha（自环可见）。
      for (final _WsClient ws in <_WsClient>[a, b]) {
        ws.send(<String, dynamic>{
          'type': WsInboundType.stationSubscribe,
          'data': <String, dynamic>{'station_id': stationId, 'scope': <String, dynamic>{}},
        });
      }
      // 两窗口的通道都建好后再触发，否则慢的那个窗口收不到这一条。
      for (final _WsClient ws in <_WsClient>[a, b]) {
        await awaitSubscribed(ws, stationId);
      }
      a.send(<String, dynamic>{
        'type': WsInboundType.stationTrigger,
        'data': <String, dynamic>{
          'station_id': stationId,
          'topic': 'notice',
          'scope': <String, dynamic>{'team_id': 'team-1', 'mode_key': 'local'},
          'payload': <String, dynamic>{'text': 'hello'},
        },
      });
      for (final _WsClient ws in <_WsClient>[a, b]) {
        await ws.until(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationDelivery &&
              f['state'] == StationDeliveryState.data.wire,
          reason: '自建站投递',
        );
        final Map<String, dynamic> data = ws.frames.firstWhere(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationDelivery &&
              f['state'] == StationDeliveryState.data.wire,
        );
        expect(data['origin_plugin_id'], 'ui.alpha');
        expect((data['payload'] as Map<String, dynamic>)['text'], 'hello');
      }

      // 关一个窗口：站还在（最后一个连接才销毁）。先等核心连接表真少一条，
      // 否则这条 expect 只是在「还没处理完关闭」时侥幸通过。
      await a.close();
      sockets.remove(a);
      await waitUntil(
        () async => await windowCount('ui.alpha') == 1,
        reason: '关一个窗口后连接数降到 1',
      );
      expect(bus.stations.station(stationId), isNotNull, reason: '还有一条连接时不能注销自建站');

      // 最后一个窗口关：站点注销，其它订阅者（无）不会留残。
      await b.close();
      sockets.remove(b);
      await waitUntil(
        () => bus.stations.station(stationId) == null,
        reason: '最后一条连接断开应注销自建站',
      );
    });

    test('/api/meta：版本、ui 聚合、can_manage_plugins、广播站与空 routes', () async {
      final _Res before = await client.send('GET', ApiPaths.meta);
      expect(before.status, 200);
      expect(before.json['core_version'], server.version);
      expect(before.json['api_version'], CoreServer.apiVersion);
      expect(
        before.json['ui_contract'],
        treeUiContractVersion,
        reason: '零依赖 UI 自持契约：版本号必须随发现面发布',
      );
      expect(before.json['routes'], isEmpty, reason: '片 B 没有委派路由，不得编造静态清单');
      expect(before.json['can_manage_plugins'], isFalse);
      expect(before.json['ui'], isEmpty);
      final List<dynamic> stations = before.json['stations'] as List<dynamic>;
      expect(
        stations.any((dynamic s) => (s as Map<String, dynamic>)['station_id'] == 'system.broadcast'),
        isTrue,
      );

      final _WsClient a = await _connect(server);
      final _WsClient b = await _connect(server);
      sockets.addAll(<_WsClient>[a, b]);
      a.send(_hello('ui.alpha', capabilities: <Object?>['plugin.manage', 'ui.custom']));
      b.send(_hello('ui.alpha', version: '9.9.9', capabilities: <Object?>['ui.custom', <String, dynamic>{'x': 1}]));
      // 两个 hello 都进了连接表再读 meta：挂钟等待会让聚合面读到旧状态。
      await waitUntil(
        () async => await windowCount('ui.alpha') == 2,
        reason: '两个窗口的 hello 都入表',
      );

      final _Res after = await client.send('GET', ApiPaths.meta);
      expect(after.json['can_manage_plugins'], isTrue, reason: '存在声明 plugin.manage 的活连接');
      final List<dynamic> ui = after.json['ui'] as List<dynamic>;
      final Map<String, dynamic> alpha = ui
          .cast<Map<String, dynamic>>()
          .firstWhere((Map<String, dynamic> row) => row['plugin_id'] == 'ui.alpha');
      expect(alpha['connections'], 2);
      expect(alpha['capabilities'], contains('plugin.manage'));
      expect(alpha['capabilities'], contains('ui.custom'));
      final List<dynamic> capabilities = after.json['capabilities'] as List<dynamic>;
      expect(capabilities, contains('ui.custom'));
      expect(
        capabilities.any((dynamic c) => c is Map && c['x'] == 1),
        isTrue,
        reason: '未知 capability 原样透传（不解释、不强制转字符串）',
      );

      // 站点发现面只允许广播站：内置中转 / 执行 / 收集都不得出现。
      // 判据按**类型**而不是点名字（点位表会增减；#43 之后内置执行站只剩两个，
      // 逐个点名的断言只会在表变化时静默失去覆盖）。
      final List<String> ids = (after.json['stations'] as List<dynamic>)
          .map((dynamic s) => (s as Map<String, dynamic>)['station_id'] as String)
          .toList();
      expect(ids, contains('system.broadcast'));
      expect(
        ids.where(
          (String id) =>
              bus.stations.station(id)?.kind != StationKind.broadcast,
        ),
        isEmpty,
        reason: '发现面出现了非广播站点位：$ids',
      );
      expect(ids, isNot(contains(StationHubIds.relayToolPre)));
      expect(ids, isNot(contains(StationHubIds.executePlugin)));
      expect(ids, isNot(contains(StationHubIds.collect)));
    });

    test('trigger 只能发布自己注册的自建广播站', () async {
      final _WsClient beta = await _connect(server);
      sockets.add(beta);
      beta.send(_hello('ui.beta'));
      beta.send(<String, dynamic>{
        'type': WsInboundType.stationRegister,
        'data': <String, dynamic>{'kind': 'broadcast', 'name': 'beta', 'readme': 'beta 的自建站'},
      });
      // 同一条连接的帧按序处理，注册无需再等 hello；但要等站真的在，
      // 否则 alpha 触发时拿到的是「站点不存在」而不是「不是插件 ui.alpha」的拒绝。
      await waitUntil(
        () => bus.stations.station('plugin.ui.beta.broadcast.beta') != null,
        reason: 'beta 的自建站注册到位',
      );

      final _WsClient alpha = await _connect(server);
      sockets.add(alpha);
      alpha.send(_hello('ui.alpha'));
      await settle();
      alpha.send(<String, dynamic>{
        'type': WsInboundType.stationTrigger,
        'data': <String, dynamic>{
          'station_id': 'plugin.ui.beta.broadcast.beta',
          'topic': 'x',
          'scope': <String, dynamic>{'team_id': 't', 'mode_key': 'local'},
          'payload': <String, dynamic>{},
        },
      });
      await alpha.until(
        (Map<String, dynamic> f) =>
            f['type'] == WsOutboundType.stationAck &&
            f['request'] == StationRequestName.trigger &&
            f['ok'] == false,
        reason: '不能触发别人的自建站',
      );
      expect(
        alpha.frames.lastWhere(
          (Map<String, dynamic> f) =>
              f['type'] == WsOutboundType.stationAck &&
              f['request'] == StationRequestName.trigger,
        )['code'],
        StationErrorCodes.notOwner,
      );
    });
  });
}

Map<String, dynamic> _hello(
  String pluginId, {
  String version = '1.0.0',
  List<Object?> capabilities = const <Object?>[],
  String windowId = '',
}) => <String, dynamic>{
  'type': WsInboundType.uiHello,
  'data': <String, dynamic>{
    'plugin_id': pluginId,
    'version': version,
    'capabilities': capabilities,
    if (windowId.isNotEmpty) 'window_id': windowId,
  },
};

StationRequest _broadcastRequest(String topic, int value) => StationRequest(
  requestId: 'req-$value',
  stationId: 'system.broadcast',
  kind: StationKind.broadcast,
  scope: StationScope.parse(<String, dynamic>{'team_id': 'team-1', 'mode_key': 'local'}),
  payload: <String, dynamic>{'value': value},
  topic: topic,
  originPluginId: 'headless.one',
);

Future<_WsClient> _connect(CoreServer server) async {
  final WebSocket socket = await WebSocket.connect(
    '${server.handshake.wsBaseUrl}${CoreServer.wsPath}?token=${server.token}',
  );
  return _WsClient(socket);
}

class _Client {
  _Client(this._server) : _http = HttpClient();

  final CoreServer _server;
  final HttpClient _http;

  Future<_Res> send(String method, String path) async {
    final HttpClientRequest request = await _http.openUrl(
      method,
      Uri.parse('${_server.handshake.httpBaseUrl}$path'),
    );
    request.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${_server.token}',
    );
    final HttpClientResponse response = await request.close();
    final String text = await utf8.decoder.bind(response).join();
    return _Res(
      response.statusCode,
      text.trim().isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>,
    );
  }

  void close() => _http.close(force: true);
}

class _Res {
  const _Res(this.status, this.json);

  final int status;
  final Map<String, dynamic> json;
}

class _WsClient {
  _WsClient(this._socket) {
    _subscription = _socket.listen(
      (dynamic data) {
        final Object? decoded = jsonDecode(data.toString());
        if (decoded is Map<String, dynamic>) frames.add(decoded);
      },
      onDone: () {
        if (!_done.isCompleted) _done.complete();
      },
      onError: (Object _) {
        if (!_done.isCompleted) _done.complete();
      },
    );
  }

  final WebSocket _socket;
  late final StreamSubscription<dynamic> _subscription;
  final List<Map<String, dynamic>> frames = <Map<String, dynamic>>[];
  final Completer<void> _done = Completer<void>();

  Future<void> get closed => _done.future;

  void send(Map<String, dynamic> frame) => _socket.add(jsonEncode(frame));

  Future<void> until(
    bool Function(Map<String, dynamic> frame) predicate, {
    Duration timeout = const Duration(seconds: 5),
    String? reason,
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (frames.any(predicate)) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    throw TimeoutException(
      '超时等待${reason ?? '帧'}；已收到：${frames.map((Map<String, dynamic> f) => f['type']).toList()}',
    );
  }

  Future<void> close() async {
    await _subscription.cancel();
    await _socket.close();
  }
}
