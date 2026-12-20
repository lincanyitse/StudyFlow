import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/confirm_dialog.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/data/backup/backup_archive.dart';

class BackupSection extends ConsumerWidget {
  const BackupSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
