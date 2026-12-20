import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/theme/theme_mode_controller.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/features/settings/backup_section.dart';
import 'package:studyflow/features/shared/upcoming_reminders.dart';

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
          subtitle: const Text('应用运行时弹出提醒；授权系统通知后可在后台送达（受系统省电策略影响）。'),
        ),
        const SystemNotificationPermissionTile(),
        UpcomingRemindersList(enabled: reminders),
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
        const BackupSection(),
      ],
    );
  }
}

class SystemNotificationPermissionTile extends ConsumerWidget {
  const SystemNotificationPermissionTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(reminderCapabilitiesProvider);
    final permission = capabilities.asData?.value.permission;
    final (label, granted) = switch (permission) {
      PermissionState.granted => ('系统通知已授权', true),
      PermissionState.denied => ('系统通知未授权，点击申请', false),
      PermissionState.restricted => ('系统通知受限，请检查系统设置', false),
      PermissionState.unsupported => ('当前平台不支持系统通知', true),
      _ => ('检查并开启系统通知', false),
    };
    return ListTile(
      key: const Key('notification-permission'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        granted
            ? Icons.notifications_active_outlined
            : Icons.notifications_off_outlined,
        size: 20,
      ),
      title: Text(label),
      onTap: granted
          ? null
          : () async {
              await ref.read(reminderSchedulerProvider).requestPermission();
              await ref.read(reminderCoordinatorProvider).refresh();
              ref.invalidate(reminderCapabilitiesProvider);
            },
    );
  }
}
