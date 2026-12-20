import 'package:collection/collection.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/projections/study_projections.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/review/review_algorithm.dart';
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
  required LocalDate today,
}) {
  final eventsByTask = snapshot.studyEvents.groupListsBy(
    (event) => event.taskId,
  );
  final tasks = <TaskRow>[
    for (final task in snapshot.tasks)
      if (!task.isDeleted && task.plannedDate == today)
        _taskRow(task, eventsByTask[task.id] ?? const []),
  ]..sort(_compareTaskRow);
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

final class PlansOverview {
  const PlansOverview({
    required this.goals,
    required this.today,
    required this.upcoming,
    required this.completed,
  });

  final List<GoalProgress> goals;
  final List<TaskRow> today;
  final List<TaskRow> upcoming;
  final List<TaskRow> completed;
}

final class CardMatch {
  const CardMatch({required this.card, required this.review});

  final Flashcard card;
  final ReviewState review;
}

PlansOverview buildPlansOverview({
  required StudySnapshot snapshot,
  required ZoneId zone,
  required LocalDate today,
}) {
  final eventsByTask = snapshot.studyEvents.groupListsBy(
    (event) => event.taskId,
  );
  final todayTasks = <TaskRow>[];
  final upcoming = <TaskRow>[];
  final completed = <TaskRow>[];
  for (final task in snapshot.tasks.where((task) => !task.isDeleted)) {
    final row = _taskRow(task, eventsByTask[task.id] ?? const []);
    if (row.progress == TaskProgress.completed) {
      completed.add(row);
    } else if (task.plannedDate.compareTo(today) > 0) {
      upcoming.add(row);
    } else {
      todayTasks.add(row);
    }
  }
  todayTasks.sort(_compareTaskRow);
  upcoming.sort(_compareTaskRow);
  completed.sort(_compareTaskRow);
  return PlansOverview(
    goals: [
      for (final goal in snapshot.goals.where((goal) => !goal.isDeleted))
        projectGoal(
          goal: goal,
          tasks: snapshot.tasks,
          events: snapshot.studyEvents,
          today: today,
          zone: zone,
        ),
    ],
    today: todayTasks,
    upcoming: upcoming,
    completed: completed,
  );
}

final class WeekDayAgenda {
  const WeekDayAgenda({
    required this.date,
    required this.tasks,
    required this.dueReviewCount,
  });

  final LocalDate date;
  final List<TaskRow> tasks;
  final int dueReviewCount;

  int get completedCount =>
      tasks.where((task) => task.progress == TaskProgress.completed).length;
}

final class WeekAgenda {
  const WeekAgenda({required this.weekStart, required this.days});

  final LocalDate weekStart;
  final List<WeekDayAgenda> days;

  bool get hasTasks => days.any((day) => day.tasks.isNotEmpty);
}

WeekAgenda buildWeekAgenda({
  required StudySnapshot snapshot,
  required ZoneId zone,
  required LocalDate weekStart,
}) {
  final monday = mondayOf(weekStart);
  final sunday = monday.addDays(6);
  final eventsByTask = snapshot.studyEvents.groupListsBy(
    (event) => event.taskId,
  );
  final tasksByDate = <LocalDate, List<TaskRow>>{};
  for (final task in snapshot.tasks) {
    final date = task.plannedDate;
    if (task.isDeleted ||
        date.compareTo(monday) < 0 ||
        date.compareTo(sunday) > 0) {
      continue;
    }
    tasksByDate
        .putIfAbsent(date, () => [])
        .add(_taskRow(task, eventsByTask[task.id] ?? const []));
  }
  final eventsByCard = snapshot.reviewEvents.groupListsBy(
    (event) => event.cardId,
  );
  final activeDueOns = [
    for (final card in snapshot.cards)
      if (!card.isDeleted && !card.archived)
        projectReviewState(eventsByCard[card.id] ?? const [], zone).dueOn,
  ];
  return WeekAgenda(
    weekStart: monday,
    days: [
      for (var offset = 0; offset < 7; offset++)
        () {
          final date = monday.addDays(offset);
          final rows = [...?tasksByDate[date]]..sort(_compareTaskRow);
          return WeekDayAgenda(
            date: date,
            tasks: rows,
            dueReviewCount: activeDueOns
                .where((dueOn) => dueOn == null || dueOn.compareTo(date) <= 0)
                .length,
          );
        }(),
    ],
  );
}

List<CardMatch> queryCards({
  required StudySnapshot snapshot,
  required ZoneId zone,
  String query = '',
  String? tag,
  String? goalId,
  bool includeArchived = false,
}) {
  final needle = query.trim().toLowerCase();
  final eventsByCard = snapshot.reviewEvents.groupListsBy(
    (event) => event.cardId,
  );
  final matches = <CardMatch>[];
  for (final card in snapshot.cards.where((card) => !card.isDeleted)) {
    if (!includeArchived && card.archived) {
      continue;
    }
    if (goalId != null && card.goalId != goalId) {
      continue;
    }
    if (tag != null && !card.tags.contains(tag)) {
      continue;
    }
    if (needle.isNotEmpty &&
        !card.front.toLowerCase().contains(needle) &&
        !card.back.toLowerCase().contains(needle)) {
      continue;
    }
    matches.add(
      CardMatch(
        card: card,
        review: projectReviewState(eventsByCard[card.id] ?? const [], zone),
      ),
    );
  }
  matches.sort((left, right) {
    final due = _compareDue(left.review.dueOn, right.review.dueOn);
    if (due != 0) {
      return due;
    }
    return left.card.id.compareTo(right.card.id);
  });
  return matches;
}

List<DueCard> dueReviewCards({
  required StudySnapshot snapshot,
  required ZoneId zone,
  required LocalDate today,
}) {
  return dueCards(
    cards: snapshot.cards,
    events: snapshot.reviewEvents,
    today: today,
    zone: zone,
  );
}

int _compareTaskRow(TaskRow left, TaskRow right) {
  final priority = right.task.priority.index.compareTo(
    left.task.priority.index,
  );
  if (priority != 0) {
    return priority;
  }
  return left.task.id.compareTo(right.task.id);
}

int _compareDue(LocalDate? left, LocalDate? right) {
  if (left == null && right == null) {
    return 0;
  }
  if (left == null) {
    return -1;
  }
  if (right == null) {
    return 1;
  }
  return left.compareTo(right);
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
  final today = buildTodayOverview(
    snapshot: snapshot,
    zone: zone,
    today: zone.localDate(now),
  );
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
