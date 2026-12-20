import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/domain/review/review_event.dart';

import '../../support/study_harness.dart';

void main() {
  test('buildWeekAgenda groups tasks by day and counts due reviews', () async {
    final harness = StudyHarness();
    final mondayTask = valueOf(
      await harness.actions.createTask(
        title: '周一任务',
        plannedDate: const LocalDate(2026, 12, 14),
      ),
    );
    harness.tick();
    final fridayTask = valueOf(
      await harness.actions.createTask(
        title: '周五任务',
        plannedDate: const LocalDate(2026, 12, 18),
      ),
    );
    harness.tick();
    valueOf(
      await harness.actions.completeTask(fridayTask.id, durationMinutes: 30),
    );
    harness.tick();
    final deleted = valueOf(
      await harness.actions.createTask(
        title: '已删除',
        plannedDate: const LocalDate(2026, 12, 16),
      ),
    );
    harness.tick();
    valueOf(await harness.actions.deleteTask(deleted.id));
    harness.tick();
    valueOf(
      await harness.actions.createTask(
        title: '下周一',
        plannedDate: const LocalDate(2026, 12, 21),
      ),
    );
    harness.tick();
    final newCard = valueOf(
      await harness.actions.createCard(front: '新卡', back: '答案'),
    );
    harness.tick();
    final reviewedCard = valueOf(
      await harness.actions.createCard(front: '周五到期', back: '答案'),
    );
    harness.tick();
    harness.clock.instant = DateTime.utc(2026, 12, 17, 2);
    valueOf(
      await harness.actions.reviewCard(
        cardId: reviewedCard.id,
        rating: ReviewRating.good,
      ),
    );

    final agenda = buildWeekAgenda(
      snapshot: harness.repository.read(),
      zone: harness.zone,
      weekStart: const LocalDate(2026, 12, 16),
    );

    expect(agenda.weekStart, const LocalDate(2026, 12, 14));
    expect(agenda.days, hasLength(7));
    expect(agenda.days.first.date, const LocalDate(2026, 12, 14));
    expect(agenda.days.last.date, const LocalDate(2026, 12, 20));
    expect(agenda.days[0].tasks.single.task.id, mondayTask.id);
    expect(agenda.days[2].tasks, isEmpty);
    expect(agenda.days[4].tasks.single.progress, TaskProgress.completed);
    expect(agenda.days[4].completedCount, 1);
    expect(agenda.hasTasks, isTrue);

    expect(agenda.days.map((day) => day.dueReviewCount), [1, 1, 1, 1, 2, 2, 2]);
    expect(newCard.id, isNotEmpty);
  });

  test('a reviewed card counts only from its due date onward', () async {
    final harness = StudyHarness();
    final card = valueOf(
      await harness.actions.createCard(front: '问题', back: '答案'),
    );
    harness.clock.instant = DateTime.utc(2026, 12, 14, 2);
    valueOf(
      await harness.actions.reviewCard(
        cardId: card.id,
        rating: ReviewRating.good,
      ),
    );

    final agenda = buildWeekAgenda(
      snapshot: harness.repository.read(),
      zone: harness.zone,
      weekStart: const LocalDate(2026, 12, 14),
    );

    expect(agenda.days.map((day) => day.dueReviewCount), [0, 1, 1, 1, 1, 1, 1]);
  });
}
