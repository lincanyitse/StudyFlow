import 'package:collection/collection.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/projections/study_projections.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

final class TaskRow {
  const TaskRow({
    required this.task,
    required this.progress,
    required this.minutes,
  });

  final StudyTask task;
  final TaskProgress progress;
  final int minutes;
}

final class TodayOverview {
  const TodayOverview({
    required this.date,
    required this.tasks,
    required this.minutes,
    required this.dueReviewCount,
  });

  final LocalDate date;
  final List<TaskRow> tasks;
  final int minutes;
  final int dueReviewCount;

  int get completedCount =>
      tasks.where((task) => task.progress == TaskProgress.completed).length;
}

final class QuickMenuSnapshot {
  const QuickMenuSnapshot({
    required this.openTasks,
    required this.dueReviewCount,
    required this.syncStatus,
    required this.nextReminderAt,
  });

  final List<StudyTask> openTasks;
  final int dueReviewCount;
  final SyncStatus syncStatus;
  final DateTime? nextReminderAt;
}

TodayOverview buildTodayOverview({
  required StudySnapshot snapshot,
  required ZoneId zone,
  required DateTime now,
}) {
  final today = zone.localDate(now);
  final eventsByTask = snapshot.studyEvents.groupListsBy(
    (event) => event.taskId,
  );
  final tasks =
      <TaskRow>[
        for (final task in snapshot.tasks)
          if (!task.isDeleted && task.plannedDate == today)
            _taskRow(task, eventsByTask[task.id] ?? const []),
      ]..sort((left, right) {
        final priority = right.task.priority.index.compareTo(
          left.task.priority.index,
        );
        if (priority != 0) {
          return priority;
        }
        return left.task.id.compareTo(right.task.id);
      });
  final week = projectWeek(
    events: snapshot.studyEvents,
    anyDayInWeek: today,
    zone: zone,
  );
  final todayStat = week.days.firstWhere((day) => day.date == today);
  return TodayOverview(
    date: today,
    tasks: tasks,
    minutes: todayStat.minutes,
    dueReviewCount: dueCards(
      cards: snapshot.cards,
      events: snapshot.reviewEvents,
      today: today,
      zone: zone,
    ).length,
  );
}

TaskRow _taskRow(StudyTask task, Iterable<StudyEvent> events) {
  final view = projectTask(events);
  return TaskRow(task: task, progress: view.progress, minutes: view.minutes);
}

QuickMenuSnapshot buildQuickMenu({
  required StudySnapshot snapshot,
  required ZoneId zone,
  required DateTime now,
  required SyncStatus syncStatus,
  DeviceReminderState device = const DeviceReminderState(enabled: true),
}) {
  final today = buildTodayOverview(snapshot: snapshot, zone: zone, now: now);
  final open = [
    for (final row in today.tasks)
      if (row.progress == TaskProgress.open) row.task,
  ].take(5).toList();
  DateTime? next;
  if (device.enabled) {
    final upcoming = const ReminderExpander().expand(
      rules: snapshot.reminderRules,
      from: now,
    );
    if (upcoming.isNotEmpty) {
      next = upcoming.first.at;
    }
  }
  return QuickMenuSnapshot(
    openTasks: open,
    dueReviewCount: today.dueReviewCount,
    syncStatus: syncStatus,
    nextReminderAt: next,
  );
}
