import 'package:test/test.dart';
import 'package:tree_core/tree_core.dart';

/// 钉住两件事：
/// 1. 插件挂载优先于核心实现；卸载后必须回落核心实现
///    —— 用仍然归核心执行的 `plugin.*` 点位（#43 之后领域命令不在表里了，
///    「核心那侧的挂载位置」只剩平台面两族）；
/// 2. **核心挂载不许冒充插件命令**（known-issues #72）：`mountInto` 只给点位表里
///    认得的命令挂载。否则那份挂载对 `local.*` / `ssh.*` 恒为拒绝，平时被插件的
///    100 优先级压着看不见，插件热重启（`plugin.<id>` 挂载被摘）时浮上来，把调用方
///    误导成「命令不在执行站命令白名单内」，而且失败没有码。
void main() {
  test('插件挂载优先于核心；unmount 后回落核心实现', () async {
    final ExecuteStation station = ExecuteStation(
      id: StationHubIds.executePlugin,
      description: 'fallback 夹具',
      commands: <String>['plugin.list'],
    );
    station.mount(
      command: 'plugin.list',
      mountId: 'core.execute.plugin.list',
      handler: (StationCommandContext context) async =>
          StationCommandOutcome.ok(<String, dynamic>{'mount': 'core'}),
    );
    station.mount(
      command: 'plugin.list',
      mountId: 'plugin.local_executor',
      priority: 100,
      handler: (StationCommandContext context) async =>
          StationCommandOutcome.ok(<String, dynamic>{'mount': 'plugin'}),
    );
    StationCommandResult result = await station.execute(
      command: 'plugin.list',
      scope: const StationScope(modeKey: 'local'),
      arguments: const <String, dynamic>{},
    );
    expect((result.payload! as Map)['mount'], 'plugin');
    station.unmount('plugin.local_executor');
    result = await station.execute(
      command: 'plugin.list',
      scope: const StationScope(modeKey: 'local'),
      arguments: const <String, dynamic>{},
    );
    expect((result.payload! as Map)['mount'], 'core');
  });

  test('核心挂载只挂点位表认得的命令：插件命令不许被冒充（#72）', () async {
    // 一个「自建执行站」形状的实例：它声明两条命令，一条归核心（plugin.list）、
    // 一条是插件自己的（local.file.read）。
    final ExecuteStation station = ExecuteStation(
      id: 'plugin.demo.execute.local',
      description: '自建执行站夹具',
      commands: <String>['plugin.list', 'local.file.read'],
    );
    final ExecuteStationMounts mounts = ExecuteStationMounts(
      pluginManager: _noopPluginManager,
    );
    expect(
      mounts.mountInto(station),
      isNull,
      reason: '挂载必须全成功（不许因为跳过插件命令就报错）',
    );

    // 归核心的那条：照旧由核心挂载处理。
    final StationCommandResult core = await station.execute(
      command: 'plugin.list',
      scope: const StationScope(modeKey: 'local'),
      arguments: const <String, dynamic>{},
    );
    expect(
      core.error,
      isNot(contains('挂载位置复核')),
      reason: 'plugin.list 是点位表里的命令，不该被自己的白名单复核拒掉；实际：${core.error}',
    );

    // 插件命令：核心挂载**没有**挂上去 ⇒ 失败原因里绝不能出现「白名单复核」那句
    // （修复前它会对每条 local.* 恒报那句，且没有码）。
    final StationCommandResult pluginCommand = await station.execute(
      command: 'local.file.read',
      scope: const StationScope(modeKey: 'local'),
      arguments: const <String, dynamic>{'path': 'a.txt'},
    );
    expect(
      pluginCommand.ok,
      isFalse,
      reason: '没有插件挂载时插件命令当然不成功，但不许谎报成白名单拒绝',
    );
    expect(
      '${pluginCommand.error}',
      isNot(contains('挂载位置复核')),
      reason: '核心挂载不该挂到插件命令上（#72 的假挂载）；实际：${pluginCommand.error}',
    );
  });
}

/// `plugin.*` 族入口的空实现：本用例只关心"挂不挂"，不关心命令内容。
Future<Map<String, dynamic>> _noopPluginManager({
  required String command,
  required String pluginId,
  required String sourcePluginId,
  Map<String, dynamic>? arguments,
}) async => <String, dynamic>{'ok': true};
