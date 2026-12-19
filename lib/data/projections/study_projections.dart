import 'package:collection/collection.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/review/review_algorithm.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

final class DayStudy {
  const DayStudy({
    required this.date,
    required this.minutes,
    required this.completedTasks,
  });

  final LocalDate date;
  final int minutes;
  final int completedTasks;
}

final class WeekStudy {
  const WeekStudy({required this.weekStart, required this.days});

  final LocalDate weekStart;
  final List<DayStudy> days;

  int get totalMinutes => days.fold(0, (sum, day) => sum + day.minutes);

  int get completedTasks =>
      days.fold(0, (sum, day) => sum + day.completedTasks);
}

final class GoalProgress {
  const GoalProgress({
    required this.goalId,
    required this.title,
    required this.weeklyMinutes,
    required this.totalMinutes,
    required this.openTasks,
    required this.completedTasks,
  });

  final String goalId;
  final String title;
  final int weeklyMinutes;
  final int totalMinutes;
  final int openTasks;
  final int completedTasks;
}

final class DueCard {
  const DueCard({required this.card, required this.state});

  final Flashcard card;
  final ReviewState state;
}

LocalDate mondayOf(LocalDate date) {
  final weekday = DateTime.utc(date.year, date.month, date.day).weekday;
  return date.addDays(1 - weekday);
}

WeekStudy projectWeek({
  required Iterable<StudyEvent> events,
  required LocalDate anyDayInWeek,
  required ZoneId zone,
}) {
  final start = mondayOf(anyDayInWeek);
  final totals = <LocalDate, (int minutes, int completed)>{
    for (var offset = 0; offset < 7; offset++) start.addDays(offset): (0, 0),
  };
  final corrected = correctedEventIds(events);
  for (final event in events) {
    final date = zone.localDate(event.occurredAt);
    final current = totals[date];
    if (current == null || corrected.contains(event.id)) {
      continue;
    }
    totals[date] = (
      current.$1 +
          (event.type.countsMinutes ? (event.durationMinutes ?? 0) : 0),
      current.$2 + (event.type == StudyEventType.taskCompleted ? 1 : 0),
    );
  }
  return WeekStudy(
    weekStart: start,
    days: [
      for (final entry in totals.entries)
        DayStudy(
          date: entry.key,
          minutes: entry.value.$1,
          completedTasks: entry.value.$2,
        ),
    ],
  );
}

GoalProgress projectGoal({
  required LearningGoal goal,
  required Iterable<StudyTask> tasks,
  required Iterable<StudyEvent> events,
  required LocalDate today,
  required ZoneId zone,
}) {
  final goalTasks = tasks.where((task) => task.goalId == goal.id).toList();
  final taskIds = goalTasks.map((task) => task.id).toSet();
  final eventsByTask = events
      .where((event) => taskIds.contains(event.taskId))
      .groupListsBy((event) => event.taskId);
  var openTasks = 0;
  var completedTasks = 0;
  var totalMinutes = 0;
  for (final task in goalTasks.where((task) => !task.isDeleted)) {
    final view = projectTask(eventsByTask[task.id] ?? const []);
    totalMinutes += view.minutes;
    if (view.progress == TaskProgress.completed) {
      completedTasks += 1;
    } else {
      openTasks += 1;
    }
  }
  final week = projectWeek(
    events: eventsByTask.values.expand((list) => list),
    anyDayInWeek: today,
    zone: zone,
  );
  return GoalProgress(
    goalId: goal.id,
    title: goal.title,
    weeklyMinutes: week.totalMinutes,
    totalMinutes: totalMinutes,
    openTasks: openTasks,
    completedTasks: completedTasks,
  );
}

List<DueCard> dueCards({
  required Iterable<Flashcard> cards,
  required Iterable<ReviewEvent> events,
  required LocalDate today,
  required ZoneId zone,
}) {
  final eventsByCard = events.groupListsBy((event) => event.cardId);
  final due = <DueCard>[];
  for (final card in cards) {
    if (card.isDeleted || card.archived) {
      continue;
    }
    final state = projectReviewState(eventsByCard[card.id] ?? const [], zone);
    if (state.isDueOn(today)) {
      due.add(DueCard(card: card, state: state));
    }
  }
  due.sort((left, right) {
    final leftDue = left.state.dueOn;
    final rightDue = right.state.dueOn;
    if (leftDue == null) {
      return rightDue == null ? left.card.id.compareTo(right.card.id) : -1;
    }
    if (rightDue == null) {
      return 1;
    }
    final compare = leftDue.compareTo(rightDue);
    return compare != 0 ? compare : left.card.id.compareTo(right.card.id);
  });
  return due;
}
