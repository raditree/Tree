import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:tree_core/tree_core.dart';

/// **换代窗口里的执行站命令不许被拒**（known-issues #72 / C2'）。
///
/// 现场：`local_executor` 热重启后 0.23~2.3 s 内，所有 `local.*` 命令都报
/// 「命令 X 不在执行站命令白名单内，拒绝执行（挂载位置复核）」——原因是核心挂载
/// 曾挂到插件自建站的每条命令上（这份挂载只认点位表），插件自己那份 `plugin.<id>`
/// 挂载被 `_releasePluginExecutors` 摘掉后它就浮上来。
///
/// 这里跑**真插件进程 + 真站点中枢**，用 `--hello-delay` 把窗口拉宽到 800ms，
/// 在窗口中间真发一条命令，钉住两件事：
/// 1. 绝不出现「挂载位置复核」那句（C1：核心挂载不再冒充插件命令）；
/// 2. 命令**成功**（C2'：`_forwardStationCommand` 等新一世就绪后投递，而不是当场失败）。
void main() {
  late Directory temp;
  late String script;

  const String command = 'local.file.read';
  const String stationId = 'plugin.probe.execute.probe';

  setUp(() {
    temp = Directory.systemTemp.createTempSync('tree_exec_window_');
    // 测试 cwd = packages/tree_core
    script = p.join(Directory.current.path, 'test', 'fixtures', 'fake_plugin.dart');
    expect(File(script).existsSync(), isTrue, reason: '假插件脚本必须存在');
  });

  tearDown(() async {
    for (int i = 0; i < 5; i++) {
      try {
        if (temp.existsSync()) temp.deleteSync(recursive: true);
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  test('热重启窗口里的 station/command：等新一世就绪后投递，不谎报白名单拒绝', () async {
    final File config = File(p.join(temp.path, 'config', 'plugins.yaml'));
    config.createSync(recursive: true);
    config.writeAsStringSync(
      <String>[
        'enabled: true',
        'plugins:',
        '  - id: probe',
        '    name: 探测插件',
        '    command: "${_slash(Platform.resolvedExecutable)}"',
        '    args: ["${_slash(script)}", "--exec-station", "$command",',
        '           "--hello-delay", "800"]',
        '    granularity: team',
        '    scope: {team_id: team-1}',
        '',
      ].join('\n'),
    );

    final List<String> logs = <String>[];
    final PluginBus bus = PluginBus(
      configFile: config.path,
      coreVersion: 'test',
      heartbeatInterval: const Duration(seconds: 30),
      log: logs.add,
    );
    addTearDown(bus.close);
    // **接上核心自己的挂载位置**（生产由 CoreServer 注入，这里是同一个实现）。
    // 不接这一手，核心那层"假挂载"根本不会被装到插件自建站上——#72 的现场形状就复现不出来，
    // 用例也就变成了"只测 C2'"。接上之后：修复前窗口里会撞到它并报白名单，修复后它压根不挂。
    final ExecuteStationMounts mounts = ExecuteStationMounts(
      pluginManager: bus.handlePluginCommand,
    );
    expect(bus.mountExecuteStations(mounts), isNull, reason: '挂载必须全成功');
    await bus.start();

    // 等自建执行站出现（id 由核心按插件身份拼装：plugin.<pluginId>.<kind>.<name>）。
    ExecuteStation? station;
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(deadline)) {
      final StationInstance? found = bus.stations.station(stationId);
      if (found is ExecuteStation) {
        station = found;
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(station, isNotNull, reason: '插件应自建出执行站；日志：${logs.join(' | ')}');

    Future<StationCommandResult> send() => station!.execute(
      command: command,
      scope: const StationScope(teamId: 'team-1', modeKey: 'local'),
      arguments: const <String, dynamic>{'path': 'a.txt'},
    );

    // 基线：就绪时命令必须成功（否则下面的断言没有意义）。
    final StationCommandResult before = await send();
    expect(before.ok, isTrue, reason: '基线失败：${before.error}');

    // 热重启中（hello 被延迟 800ms ⇒ 窗口足够宽），在窗口中间发一条命令。
    final Future<PluginHotRestartResult> hot = bus.hotRestart('probe');
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final StationCommandResult during = await send();
    expect(
      during.error,
      isNot(contains('挂载位置复核')),
      reason: '核心挂载不许冒充插件命令（C1）；实际：${during.error}',
    );
    expect(
      during.ok,
      isTrue,
      reason: '窗口里的命令应等新一世就绪后投递成功（C2\'）；实际：${during.error}',
    );

    final PluginHotRestartResult result = await hot;
    expect(result.ok, isTrue, reason: result.reason);
    expect(
      result.generation,
      greaterThanOrEqualTo(2),
      reason: '换代代际应递增',
    );

    // 换代之后照常可用（挂载被新一世原地替换，没有留下第二条）。
    final StationCommandResult after = await send();
    expect(after.ok, isTrue, reason: '换代后命令应继续可用：${after.error}');
  }, timeout: const Timeout(Duration(seconds: 90)));
}

/// Windows 反斜杠转 `/`：yaml 里 `\\` 是转义，正斜杠两种平台都认。
String _slash(String path) => path.replaceAll(r'\', '/');
