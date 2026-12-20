import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/router/app_router.dart';
import 'package:studyflow/app/widgets/adaptive_form_sheet.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/features/shared/record_sheet.dart';
import 'package:studyflow/features/shared/task_form.dart';

class PlansPage extends ConsumerStatefulWidget {
  const PlansPage({super.key});

  @override
  ConsumerState<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends ConsumerState<PlansPage> {
  var _weekView = false;

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(studySnapshotProvider);
    final today = ref.watch(todayProvider);
    final textTheme = Theme.of(context).textTheme;
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
      data: (data) {
        final plans = buildPlansOverview(
          snapshot: data,
          zone: ref.watch(zoneIdProvider),
          today: today,
        );
        return Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(
                StudyFlowTokens.space16,
                StudyFlowTokens.space16,
                StudyFlowTokens.space16,
                88,
              ),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _weekView ? '本周安排' : '学习目标',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    SegmentedButton<bool>(
                      key: const Key('plans-view-toggle'),
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('列表'),
                          icon: Icon(Icons.view_list_outlined, size: 18),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('本周'),
                          icon: Icon(
                            Icons.calendar_view_week_outlined,
                            size: 18,
                          ),
                        ),
                      ],
                      selected: {_weekView},
                      onSelectionChanged: (selected) =>
                          setState(() => _weekView = selected.first),
                      style: SegmentedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: StudyFlowTokens.space12),
                if (_weekView)
                  _WeekAgendaView(snapshot: data, today: today)
                else ...[
                  if (plans.goals.isEmpty)
                    FeaturePlaceholder(
                      icon: Icons.flag_outlined,
                      title: '还没有学习目标',
                      reason: '先写下想长期投入的方向，再把任务关联到目标。',
                      actionLabel: '新建学习目标',
                      actionKey: const Key('empty-add-goal'),
                      onAction: () => _showGoalForm(context, ref),
                    )
                  else
                    for (final goal in plans.goals) ...[
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.flag_outlined),
                          title: Text(goal.title),
                          subtitle: Text('本周 ${goal.weeklyMinutes} 分钟'),
                          trailing: const Icon(Icons.chevron_right, size: 20),
                          onTap: () =>
                              context.push(goalDetailPath(goal.goalId)),
                        ),
                      ),
                      const SizedBox(height: StudyFlowTokens.space8),
                    ],
                  const SizedBox(height: StudyFlowTokens.space16),
                  if (plans.today.isEmpty &&
                      plans.upcoming.isEmpty &&
                      plans.completed.isEmpty)
                    Text('还没有任务，可在「今日」页添加。', style: textTheme.bodySmall)
                  else ...[
                    _Group(title: '今日', rows: plans.today),
                    _Group(title: '未来', rows: plans.upcoming),
                    _Group(title: '已完成', rows: plans.completed),
                  ],
                ],
              ],
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                heroTag: 'add-goal',
                onPressed: () => _showGoalForm(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('添加目标'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WeekAgendaView extends ConsumerWidget {
  const _WeekAgendaView({required this.snapshot, required this.today});

  final StudySnapshot snapshot;
  final LocalDate today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekStart = ref.watch(weekStartProvider);
    final agenda = buildWeekAgenda(
      snapshot: snapshot,
      zone: ref.watch(zoneIdProvider),
      weekStart: weekStart,
    );
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('week-prev'),
              tooltip: '上一周',
              onPressed: () =>
                  ref.read(weekStartProvider.notifier).previousWeek(),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${agenda.weekStart.toJson()} ～ ${agenda.weekStart.addDays(6).toJson()}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(
              key: const Key('week-current'),
              onPressed: () =>
                  ref.read(weekStartProvider.notifier).resetToCurrent(),
              child: const Text('本周'),
            ),
            IconButton(
              key: const Key('week-next'),
              tooltip: '下一周',
              onPressed: () => ref.read(weekStartProvider.notifier).nextWeek(),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: StudyFlowTokens.space8),
        for (final day in agenda.days) ...[
          _WeekDayCard(day: day, isToday: day.date == today),
          const SizedBox(height: StudyFlowTokens.space8),
        ],
      ],
    );
  }
}

class _WeekDayCard extends ConsumerWidget {
  const _WeekDayCard({required this.day, required this.isToday});

  final WeekDayAgenda day;
  final bool isToday;

  static const _weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    final weekday =
        _weekdays[DateTime.utc(
              day.date.year,
              day.date.month,
              day.date.day,
            ).weekday -
            1];
    final rules = {
      for (final rule
          in ref.watch(studyRepositoryProvider).read().reminderRules)
        rule.id: rule,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(StudyFlowTokens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: isToday
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: StudyFlowTokens.space8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.brandSoft,
                            borderRadius: BorderRadius.circular(
                              StudyFlowTokens.radiusControl,
                            ),
                          ),
                          child: Text(
                            '今天 · $weekday ${day.date.month}/${day.date.day}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : Text(
                          '$weekday ${day.date.month}/${day.date.day}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium,
                        ),
                ),
                const SizedBox(width: StudyFlowTokens.space8),
                Flexible(
                  child: Text(
                    day.tasks.isEmpty
                        ? '复习 ${day.dueReviewCount}'
                        : '${day.completedCount}/${day.tasks.length} 项 · 复习 ${day.dueReviewCount}',
                    textAlign: TextAlign.end,
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            if (day.tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: StudyFlowTokens.space8),
                child: Text('无安排', style: textTheme.bodySmall),
              )
            else
              for (final row in day.tasks)
                _WeekTaskRow(
                  row: row,
                  reminderTime: row.task.reminderRuleId == null
                      ? null
                      : rules[row.task.reminderRuleId]?.timeOfDay.toJson(),
                ),
          ],
        ),
      ),
    );
  }
}

class _WeekTaskRow extends ConsumerWidget {
  const _WeekTaskRow({required this.row, this.reminderTime});

  final TaskRow row;
  final String? reminderTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    final done = row.progress == TaskProgress.completed;
    return InkWell(
      onTap: () => showTaskForm(context, ref, existing: row.task),
      borderRadius: BorderRadius.circular(StudyFlowTokens.radiusControl),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: StudyFlowTokens.space4),
        child: Row(
          children: [
            IconButton(
              tooltip: done ? '撤销完成' : '完成任务',
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                final actions = ref.read(studyActionsProvider);
                if (done) {
                  await actions.reopenTask(row.task.id);
                } else {
                  await actions.completeTask(row.task.id);
                }
              },
              icon: Icon(
                done ? Icons.check_circle : Icons.circle_outlined,
                size: 20,
                color: done ? colors.brand : colors.textSecondary,
              ),
            ),
            const SizedBox(width: StudyFlowTokens.space4),
            Expanded(
              child: Text(
                row.task.title,
                style: textTheme.bodyMedium?.copyWith(
                  color: done ? colors.textSecondary : colors.textPrimary,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            IconButton(
              tooltip: '记录时长',
              visualDensity: VisualDensity.compact,
              onPressed: () => showRecordSheet(context, ref, row.task),
              icon: Icon(
                Icons.timer_outlined,
                size: 18,
                color: colors.textSecondary,
              ),
            ),
            if (reminderTime != null) ...[
              Icon(Icons.alarm, size: 14, color: colors.textSecondary),
              const SizedBox(width: 2),
              Text(reminderTime!, style: textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _Group extends ConsumerWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<TaskRow> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: StudyFlowTokens.space16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: StudyFlowTokens.space8),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    title: Text(rows[i].task.title),
                    subtitle: Text(rows[i].task.plannedDate.toJson()),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                    onTap: () =>
                        showTaskForm(context, ref, existing: rows[i].task),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _showGoalForm(BuildContext context, WidgetRef ref) {
  return showAdaptiveForm<void>(
    context: context,
    title: '新建目标',
    builder: (context) => const _GoalForm(),
  );
}

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm();

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  final _title = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('goal-title'),
          controller: _title,
          decoration: const InputDecoration(labelText: '名称'),
        ),
        FormSubmitFooter(
          error: _error,
          label: '保存',
          buttonKey: const Key('save-goal'),
          onSubmit: _save,
        ),
      ],
    );
  }

  Future<void> _save() async {
    final result = await ref
        .read(studyActionsProvider)
        .createGoal(title: _title.text);
    if (!mounted) {
      return;
    }
    if (result case Failure(:final error)) {
      setState(() => _error = error.message);
      return;
    }
    Navigator.of(context).pop();
  }
}

class GoalDetailPage extends ConsumerWidget {
  const GoalDetailPage({required this.goalId, super.key});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(studySnapshotProvider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
      data: (data) {
        final goal = data.goals.firstWhereOrNull((item) => item.id == goalId);
        if (goal == null) {
          return const Center(child: Text('找不到这个目标'));
        }
        final tasks = data.tasks.where(
          (task) => task.goalId == goalId && !task.isDeleted,
        );
        return ListView(
          padding: const EdgeInsets.all(StudyFlowTokens.space16),
          children: [
            Text(goal.title, style: Theme.of(context).textTheme.titleMedium),
            if (goal.description.isNotEmpty) Text(goal.description),
            const SizedBox(height: StudyFlowTokens.space12),
            for (final task in tasks)
              ListTile(
                title: Text(task.title),
                onTap: () => showTaskForm(context, ref, existing: task),
              ),
            FilledButton(
              onPressed: () => showTaskForm(context, ref, goalId: goalId),
              child: const Text('为这个目标添加任务'),
            ),
          ],
        );
      },
    );
  }
}
