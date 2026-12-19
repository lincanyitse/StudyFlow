import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/router/app_router.dart';
import 'package:studyflow/app/widgets/adaptive_form_sheet.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/features/shared/task_form.dart';

class PlansPage extends ConsumerWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(studySnapshotProvider);
    final today = ref.watch(todayProvider);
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
                Text('学习目标', style: Theme.of(context).textTheme.titleMedium),
                if (plans.goals.isEmpty)
                  const FeaturePlaceholder(
                    title: '还没有学习计划',
                    reason: '长期目标会列在这里。名称就够了。',
                    nextStep: '下一步：新建一个学习目标。',
                  )
                else
                  for (final goal in plans.goals)
                    ListTile(
                      title: Text(goal.title),
                      subtitle: Text('本周 ${goal.weeklyMinutes} 分钟'),
                      onTap: () => context.push(goalDetailPath(goal.goalId)),
                    ),
                const SizedBox(height: StudyFlowTokens.space16),
                _Group(title: '今日', rows: plans.today),
                _Group(title: '未来', rows: plans.upcoming),
                _Group(title: '已完成', rows: plans.completed),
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

class _Group extends ConsumerWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<TaskRow> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: StudyFlowTokens.space12),
            child: Text('没有任务'),
          )
        else
          for (final row in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(row.task.title),
              subtitle: Text(row.task.plannedDate.toJson()),
              onTap: () => showTaskForm(context, ref, existing: row.task),
            ),
      ],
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
