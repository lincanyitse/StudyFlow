import 'package:flutter/widgets.dart';

/// Startup sequence from docs/docs/06-technical-architecture.md.
///
/// Steps that have no implementation yet are recorded as skipped. The app
/// still opens on local UI and does not wait for a network connection.
enum BootstrapStepState { skipped, ready }

final class BootstrapStep {
  const BootstrapStep({
    required this.id,
    required this.description,
    required this.state,
    required this.reason,
  });

  final String id;
  final String description;
  final BootstrapStepState state;
  final String reason;
}

final class BootstrapReport {
  const BootstrapReport(this.steps);

  final List<BootstrapStep> steps;

  static const initial = BootstrapReport([
    BootstrapStep(
      id: 'logging',
      description: '初始化日志与本地配置',
      state: BootstrapStepState.skipped,
      reason: '日志与本地配置尚未接入',
    ),
    BootstrapStep(
      id: 'migration',
      description: '检查 schemaVersion 并执行本地迁移',
      state: BootstrapStepState.skipped,
      reason: '还没有本地数据库',
    ),
    BootstrapStep(
      id: 'ditto',
      description: '初始化 Ditto SDK 与本地数据库',
      state: BootstrapStepState.skipped,
      reason: '留给 POC-01，本次不引入 ditto_live',
    ),
    BootstrapStep(
      id: 'profile',
      description: '加载本地 profile 与设备标识',
      state: BootstrapStepState.skipped,
      reason: '本地个人空间尚未实现',
    ),
    BootstrapStep(
      id: 'notifications',
      description: '初始化通知能力并检查权限',
      state: BootstrapStepState.skipped,
      reason: '未引入通知插件，启动时不申请权限',
    ),
    BootstrapStep(
      id: 'reminders',
      description: '恢复提醒排程',
      state: BootstrapStepState.skipped,
      reason: '还没有提醒规则',
    ),
    BootstrapStep(
      id: 'sync',
      description: '启动 P2P 发现与同步',
      state: BootstrapStepState.skipped,
      reason: '同步默认关闭，不主动发现设备',
    ),
    BootstrapStep(
      id: 'present',
      description: '展示本地数据，不等待连接',
      state: BootstrapStepState.ready,
      reason: '界面直接进入今日页，不阻塞在网络或同步上',
    ),
  ]);
}

BootstrapReport bootstrap() {
  WidgetsFlutterBinding.ensureInitialized();
  return BootstrapReport.initial;
}
