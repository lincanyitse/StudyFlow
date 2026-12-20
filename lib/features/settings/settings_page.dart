import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/theme/theme_mode_controller.dart';
import 'package:studyflow/app/widgets/confirm_dialog.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/backup/backup_archive.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    final theme = ref.watch(themeModeProvider);
    final status = ref.watch(syncStatusProvider);
    final reminders = ref.watch(remindersEnabledProvider);
    final durable = ref.watch(durableStorageProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        StudyFlowTokens.space16,
        StudyFlowTokens.space16,
        StudyFlowTokens.space16,
        StudyFlowTokens.space32,
      ),
      children: [
        Text('提醒', style: textTheme.titleMedium),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: reminders,
          onChanged: (value) {
            ref.read(localSettingsProvider.notifier).setRemindersEnabled(value);
          },
          title: const Text('提醒总开关'),
          subtitle: const Text('应用运行时会弹出提醒；系统定时通知尚未接入，关闭应用后不会响铃。'),
        ),
        _UpcomingReminders(enabled: reminders),
        const SizedBox(height: StudyFlowTokens.space24),
        Text('外观', style: textTheme.titleMedium),
        const SizedBox(height: StudyFlowTokens.space8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.light, label: Text('浅色')),
              ButtonSegment(value: ThemeMode.dark, label: Text('深色')),
              ButtonSegment(value: ThemeMode.system, label: Text('跟随系统')),
            ],
            selected: {theme},
            onSelectionChanged: (selected) {
              ref
                  .read(localSettingsProvider.notifier)
                  .setTheme(themePreferenceOf(selected.first));
            },
          ),
        ),
        const SizedBox(height: StudyFlowTokens.space24),
        Text('同步', style: textTheme.titleMedium),
        ListTile(
          key: AppSection.syncStatusKey,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            status == SyncStatus.needsAttention
                ? Icons.error_outline
                : Icons.smartphone_outlined,
            color: status == SyncStatus.needsAttention
                ? colors.danger
                : colors.brand,
          ),
          title: Text(status.label),
          subtitle: const Text('设备之间的同步还没有接入，数据保存在这台设备上。'),
        ),
        const SizedBox(height: StudyFlowTokens.space16),
        Text('存储', style: textTheme.titleMedium),
        const SizedBox(height: StudyFlowTokens.space8),
        Text(
          durable
              ? '学习数据写在本机快照文件里。主题、提醒开关和设备标识不进备份，也不会同步。'
              : '这次运行的学习数据只在内存里。主题、提醒开关和设备标识不进备份。',
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: StudyFlowTokens.space24),
        Text('备份与恢复', style: textTheme.titleMedium),
        const SizedBox(height: StudyFlowTokens.space8),
        Text(
          '备份是明文压缩包，不包含本机的主题和提醒开关。',
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: StudyFlowTokens.space12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('export-backup'),
            onPressed: () => _export(context, ref),
            icon: const Icon(Icons.upload_outlined, size: 20),
            label: const Text('导出备份'),
          ),
        ),
        const SizedBox(height: StudyFlowTokens.space8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('import-backup'),
            onPressed: () => _import(context, ref),
            icon: const Icon(Icons.download_outlined, size: 20),
            label: const Text('从备份恢复'),
          ),
        ),
        const SizedBox(height: StudyFlowTokens.space24),
        Text('数据', style: textTheme.titleMedium),
        const SizedBox(height: StudyFlowTokens.space8),
        Text(
          '清空只影响这台设备，不会删除其他设备上的副本。',
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: StudyFlowTokens.space8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('clear-data'),
            onPressed: () => _clear(context, ref),
            style: TextButton.styleFrom(foregroundColor: colors.danger),
            icon: const Icon(Icons.delete_outline, size: 20),
            label: const Text('清空本地数据'),
          ),
        ),
      ],
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final exported = await ref.read(studyActionsProvider).exportBackup();
    if (exported case Failure(:final error)) {
      if (context.mounted) {
        _showMessage(context, error.message);
      }
      return;
    }
    final bytes = (exported as Success<Uint8List, dynamic>).value;
    await ref
        .read(backupGatewayProvider)
        .share(bytes, filename: 'studyflow-backup.zip');
    if (context.mounted) {
      _showMessage(context, '备份已准备好');
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final bytes = await ref.read(backupGatewayProvider).pick();
    if (!context.mounted) {
      return;
    }
    if (bytes == null) {
      _showMessage(context, '没有读到备份文件。系统文件选择还没有接入。');
      return;
    }
    final preview = await ref.read(studyActionsProvider).inspectBackup(bytes);
    if (!context.mounted) {
      return;
    }
    if (preview case Failure()) {
      _showMessage(context, '这份备份无法读取');
      return;
    }
    final info = (preview as Success<RestorePreview, dynamic>).value;
    final confirmed = await showConfirmDialog(
      context: context,
      title: '恢复备份',
      content:
          '来源设备 ${info.createdByDeviceId}，时间 ${info.createdAt.toIso8601String()}，版本 ${info.appVersion}。目标 ${info.counts['goals']}，任务 ${info.counts['tasks']}。恢复前会先保留当前数据。',
      confirmLabel: '确认恢复',
      confirmKey: const Key('confirm-restore'),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final vault = ref.read(backupVaultProvider);
    final result = await ref
        .read(studyActionsProvider)
        .restoreBackup(
          bytes: bytes,
          confirmed: true,
          saveCurrent: (current) =>
              vault.keep(current, label: 'before-restore'),
        );
    if (!context.mounted) {
      return;
    }
    _showMessage(context, result is Failure ? '恢复没有完成' : '已恢复备份');
  }

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: '清空本地数据',
      content: '这只会清空这台设备上的学习数据，不影响其他设备的副本。',
      confirmLabel: '清空',
      confirmKey: const Key('confirm-clear'),
    );
    if (confirmed != true) {
      return;
    }
    await ref.read(studyActionsProvider).clearLocalData(confirmed: true);
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _UpcomingReminders extends ConsumerWidget {
  const _UpcomingReminders({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    if (!enabled) {
      return const SizedBox.shrink();
    }
    final upcoming = ref.watch(upcomingRemindersProvider).take(5).toList();
    final tasks = {
      for (final task in ref.watch(studyRepositoryProvider).read().tasks)
        task.id: task,
    };
    final zone = ref.watch(zoneIdProvider);
    if (upcoming.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: StudyFlowTokens.space8),
        child: Text('未来 14 天暂无提醒，可在编辑任务时填写提醒时间。', style: textTheme.bodySmall),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: StudyFlowTokens.space8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('即将到来的提醒', style: textTheme.bodySmall),
          for (final item in upcoming)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.alarm, size: 18),
              title: Text(tasks[item.taskId]?.title ?? '学习计划'),
              subtitle: Text(_formatReminderTime(zone, item.at)),
            ),
        ],
      ),
    );
  }
}

String _formatReminderTime(ZoneId zone, DateTime instant) {
  final wall = zone.wallTime(instant);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(wall.month)}-${two(wall.day)} ${two(wall.hour)}:${two(wall.minute)}';
}
