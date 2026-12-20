import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:studyflow/data/repositories/file_study_repository.dart';
import 'package:studyflow/data/repositories/local_settings.dart';
import 'package:studyflow/data/repositories/local_settings_store.dart';
import 'package:studyflow/data/repositories/snapshot_store.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';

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

  /// The report after local settings and the snapshot opened successfully.
  static const localReady = BootstrapReport([
    BootstrapStep(
      id: 'logging',
      description: '初始化日志与本地配置',
      state: BootstrapStepState.ready,
      reason: '本机设置已读取',
    ),
    BootstrapStep(
      id: 'migration',
      description: '检查 schemaVersion 并执行本地迁移',
      state: BootstrapStepState.ready,
      reason: '已打开本地快照并检查 schemaVersion',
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
      state: BootstrapStepState.ready,
      reason: '已读取本机 deviceId',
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

sealed class BootstrapResult {}

final class BootstrapReady extends BootstrapResult {
  BootstrapReady({
    required this.repository,
    required this.settings,
    required this.directory,
  });

  final StudyRepository repository;
  final LocalSettings settings;
  final Directory directory;
  final BootstrapReport report = BootstrapReport.localReady;
}

final class BootstrapStorageFailure extends BootstrapResult {
  BootstrapStorageFailure({
    required this.failure,
    required this.recovery,
    required this.directory,
  });

  final SnapshotDecodeFailure failure;
  final SnapshotRecovery recovery;
  final Directory directory;
  final BootstrapReport report = BootstrapReport.initial;
}

/// Directory for the snapshot and device settings.
///
/// Mobile sandbox paths need `path_provider`. Until that plugin can be
/// installed, Windows uses `%LOCALAPPDATA%\StudyFlow` and other platforms
/// use `~/.studyflow`. `STUDYFLOW_DATA_DIR` overrides both.
Directory defaultStudyDataDirectory() {
  final override = Platform.environment['STUDYFLOW_DATA_DIR'];
  if (override != null && override.trim().isNotEmpty) {
    return Directory(override.trim());
  }
  if (Platform.isWindows) {
    final base = Platform.environment['LOCALAPPDATA'];
    if (base != null && base.isNotEmpty) {
      return Directory('$base\\StudyFlow');
    }
  }
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home != null && home.isNotEmpty) {
    return Directory('$home${Platform.pathSeparator}.studyflow');
  }
  return Directory(
    '${Directory.systemTemp.path}${Platform.pathSeparator}studyflow',
  );
}

Future<BootstrapResult> openStudyStorage(Directory directory) async {
  final store = FileSnapshotStore(directory);
  final settingsFuture = LocalSettingsStore(
    File('${directory.path}/settings.json'),
  ).load();
  // If the snapshot fails first, the settings error must not go unhandled.
  settingsFuture.ignore();
  try {
    final repository = await FileStudyRepository.open(store);
    final settings = await settingsFuture;
    return BootstrapReady(
      repository: repository,
      settings: settings,
      directory: directory,
    );
  } on SnapshotStoreException catch (error) {
    try {
      await settingsFuture;
    } catch (_) {
      // Surface the snapshot failure; settings I/O has still settled.
    }
    return BootstrapStorageFailure(
      failure: error.failure,
      recovery: store,
      directory: directory,
    );
  }
}

Future<BootstrapResult> bootstrap({Directory? directory}) {
  WidgetsFlutterBinding.ensureInitialized();
  return openStudyStorage(directory ?? defaultStudyDataDirectory());
}
