import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/features/shared/record_sheet.dart';
import 'package:studyflow/features/shared/task_form.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(studySnapshotProvider);
    final today = ref.watch(todayProvider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
      data: (data) {
        final overview = buildTodayOverview(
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
                _Summary(overview: overview),
                const SizedBox(height: StudyFlowTokens.space16),
                if (overview.tasks.isEmpty)
                  FeaturePlaceholder(
                    icon: Icons.today_outlined,
                    title: '今天还没有安排',
                    reason: '学习任务会显示在这里，离线时也可以添加。',
                    actionLabel: '添加任务',
                    actionKey: const Key('empty-add-task'),
                    onAction: () => showTaskForm(context, ref),
                  )
                else
                  for (final row in overview.tasks) ...[
                    _TaskTile(row: row),
                    const SizedBox(height: StudyFlowTokens.space8),
                  ],
              ],
            ),
            const Positioned(right: 16, bottom: 16, child: _AddTaskButton()),
          ],
        );
      },
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.overview});

  final TodayOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    final total = overview.tasks.length;
    final done = overview.completedCount;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          StudyFlowTokens.space20,
          StudyFlowTokens.space20,
          StudyFlowTokens.space20,
          StudyFlowTokens.space8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    overview.date.toJson(),
                    style: textTheme.titleMedium,
                  ),
                ),
                Text(
                  '已完成 $done / $total 项',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: StudyFlowTokens.space8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${overview.minutes}', style: textTheme.headlineMedium),
                const SizedBox(width: StudyFlowTokens.space4),
                Text(
                  '分钟',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: StudyFlowTokens.space12),
            const Divider(height: 1),
            InkWell(
              onTap: () => context.go(AppSection.review.path),
              borderRadius: BorderRadius.circular(
                StudyFlowTokens.radiusControl,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: StudyFlowTokens.space12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.style_outlined, size: 20, color: colors.brand),
                    const SizedBox(width: StudyFlowTokens.space8),
                    Expanded(child: Text('今日复习', style: textTheme.bodyMedium)),
                    Text(
                      overview.dueReviewCount > 0
                          ? '${overview.dueReviewCount} 张待复习'
                          : '暂无到期卡片',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: StudyFlowTokens.space4),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskTile extends ConsumerWidget {
  const _TaskTile({required this.row});

  final TaskRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = row.progress == TaskProgress.completed;
    final colors = context.studyColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: StudyFlowTokens.space12,
          vertical: StudyFlowTokens.space4,
        ),
        leading: IconButton(
          tooltip: done ? '撤销完成' : '完成任务',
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
            color: done ? colors.brand : colors.textSecondary,
          ),
        ),
        title: Text(
          row.task.title,
          style: textTheme.bodyLarge?.copyWith(
            color: done ? colors.textSecondary : colors.textPrimary,
            decoration: done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          done ? '已完成 · ${row.minutes} 分钟' : '预计 ${row.minutes} 分钟',
          style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        trailing: Tooltip(
          message: '记录时长',
          child: Icon(
            Icons.chevron_right,
            size: 20,
            color: colors.textSecondary,
          ),
        ),
        onTap: () => showRecordSheet(context, ref, row.task),
      ),
    );
  }
}

class _AddTaskButton extends ConsumerWidget {
  const _AddTaskButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FloatingActionButton.extended(
      heroTag: 'add-task',
      onPressed: () => showTaskForm(context, ref),
      icon: const Icon(Icons.add),
      label: const Text('添加任务'),
    );
  }
}
