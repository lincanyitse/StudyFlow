import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/features/shared/record_sheet.dart';
import 'package:studyflow/features/shared/task_form.dart';

class WeekAgendaView extends ConsumerWidget {
  const WeekAgendaView({
    required this.snapshot,
    required this.today,
    super.key,
  });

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
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              onPressed: () =>
                  ref.read(weekStartProvider.notifier).previousWeek(),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${agenda.weekStart.toJson()} ～ ${agenda.weekStart.addDays(6).toJson()}',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(
              key: const Key('week-current'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () =>
                  ref.read(weekStartProvider.notifier).resetToCurrent(),
              child: const Text('本周'),
            ),
            IconButton(
              key: const Key('week-next'),
              tooltip: '下一周',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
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
