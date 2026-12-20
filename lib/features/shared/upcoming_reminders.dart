import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/core/time/zone_id.dart';

class UpcomingRemindersList extends ConsumerWidget {
  const UpcomingRemindersList({
    required this.enabled,
    this.limit = 5,
    super.key,
  });

  final bool enabled;
  final int limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    if (!enabled) {
      return const SizedBox.shrink();
    }
    final upcoming = ref.watch(upcomingRemindersProvider).take(limit).toList();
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
