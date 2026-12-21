import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/theme/theme_mode_controller.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/features/plans/plan_import_sheet.dart';
import 'package:studyflow/features/plans/week_agenda_view.dart';
import 'package:studyflow/features/settings/backup_section.dart';
import 'package:studyflow/features/settings/settings_page.dart';
import 'package:studyflow/features/shared/task_form.dart';
import 'package:studyflow/features/shared/upcoming_reminders.dart';

/// Compact Windows companion window: week calendar, reminders, and settings.
class WindowsCompanionShell extends ConsumerStatefulWidget {
  const WindowsCompanionShell({super.key});

  @override
  ConsumerState<WindowsCompanionShell> createState() =>
      _WindowsCompanionShellState();
}

class _WindowsCompanionShellState extends ConsumerState<WindowsCompanionShell> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    final snapshot = ref.watch(studySnapshotProvider);
    final today = ref.watch(todayProvider);

    ref.listen<AsyncValue<ReminderOccurrence>>(reminderFiresProvider, (
      _,
      next,
    ) {
      final occurrence = next.asData?.value;
      if (occurrence == null) {
        return;
      }
      final task = ref
          .read(studyRepositoryProvider)
          .read()
          .tasks
          .where((item) => item.id == occurrence.taskId)
          .firstOrNull;
      setState(() => _tab = 0);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('提醒：${task?.title ?? '学习计划'}'),
            action: SnackBarAction(
              label: '去完成',
              onPressed: () => setState(() => _tab = 0),
            ),
          ),
        );
    });

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                StudyFlowTokens.space16,
                StudyFlowTokens.space16,
                StudyFlowTokens.space16,
                StudyFlowTokens.space8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('StudyFlow', style: textTheme.headlineMedium),
                        Text(
                          '关闭窗口会最小化到右下角托盘',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('companion-import-plan'),
                    tooltip: '导入计划',
                    onPressed: () => showPlanImportSheet(context, ref),
                    icon: const Icon(Icons.playlist_add),
                  ),
                  IconButton(
                    key: const Key('companion-add-task'),
                    tooltip: '添加任务',
                    onPressed: () => showTaskForm(context, ref),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: snapshot.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stack) => Center(child: Text('$error')),
                data: (data) => switch (_tab) {
                  0 => ListView(
                    padding: const EdgeInsets.all(StudyFlowTokens.space16),
                    children: [WeekAgendaView(snapshot: data, today: today)],
                  ),
                  1 => _ReminderPanel(
                    tasks: buildTodayOverview(
                      snapshot: data,
                      zone: ref.watch(zoneIdProvider),
                      today: today,
                    ).tasks,
                  ),
                  _ => const _CompanionSettingsPanel(),
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_view_week_outlined),
            label: '日历',
          ),
          NavigationDestination(icon: Icon(Icons.alarm_outlined), label: '提醒'),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: '设置',
          ),
        ],
      ),
    );
  }
}

class _ReminderPanel extends ConsumerWidget {
  const _ReminderPanel({required this.tasks});

  final List<TaskRow> tasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final enabled = ref.watch(remindersEnabledProvider);
    return ListView(
      padding: const EdgeInsets.all(StudyFlowTokens.space16),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: enabled,
          onChanged: (value) => ref
              .read(localSettingsProvider.notifier)
              .setRemindersEnabled(value),
          title: const Text('本机提醒总开关'),
          subtitle: const Text('提醒规则跟随快照保存，系统通知仅在本机注册。'),
        ),
        const SystemNotificationPermissionTile(),
        UpcomingRemindersList(enabled: enabled, limit: 20),
        const SizedBox(height: StudyFlowTokens.space24),
        Text('今日任务提醒', style: textTheme.titleMedium),
        const SizedBox(height: StudyFlowTokens.space8),
        if (tasks.isEmpty)
          Text('今天还没有任务，点击右上角 + 添加。', style: textTheme.bodySmall)
        else
          Card(
            child: Column(
              children: [
                for (final row in tasks)
                  ListTile(
                    title: Text(row.task.title),
                    subtitle: Text(
                      row.minutes > 0 ? '已记录 ${row.minutes} 分钟' : '点击设置提醒时间',
                    ),
                    trailing: const Icon(Icons.alarm, size: 18),
                    onTap: () => showTaskForm(context, ref, existing: row.task),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CompanionSettingsPanel extends ConsumerWidget {
  const _CompanionSettingsPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final theme = ref.watch(themeModeProvider);
    return ListView(
      padding: const EdgeInsets.all(StudyFlowTokens.space16),
      children: [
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
        const BackupSection(),
      ],
    );
  }
}
