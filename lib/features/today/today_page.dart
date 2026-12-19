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
                  const FeaturePlaceholder(
                    title: '今天还没有安排',
                    reason: '学习任务会显示在这里。离线时也可以添加。',
                    nextStep: '下一步：添加今天要完成的任务。',
                  )
                else
                  for (final row in overview.tasks) _TaskTile(row: row),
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
    final total = overview.tasks.length;
    final done = overview.completedCount;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(StudyFlowTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              overview.date.toJson(),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: StudyFlowTokens.space8),
            Text('学习 $done / $total 项 · ${overview.minutes} 分钟'),
            const SizedBox(height: StudyFlowTokens.space12),
            FilledButton.tonal(
              onPressed: () => context.go(AppSection.review.path),
              child: Text('今日复习 ${overview.dueReviewCount} 张'),
            ),
            const SizedBox(height: StudyFlowTokens.space4),
            Text(
              '数据保存在本机',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.textSecondary),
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
    return ListTile(
      contentPadding: EdgeInsets.zero,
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
        icon: Icon(done ? Icons.check_circle : Icons.circle_outlined),
      ),
      title: Text(row.task.title),
      subtitle: Text(
        done ? '已完成 · ${row.minutes} 分钟' : '未完成 · ${row.minutes} 分钟',
      ),
      trailing: Icon(Icons.notes, color: colors.textSecondary),
      onTap: () => showRecordSheet(context, ref, row.task),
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
