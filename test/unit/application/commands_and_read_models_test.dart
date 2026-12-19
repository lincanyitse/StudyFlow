import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';

import '../../support/study_harness.dart';

void main() {
  test('updates, reminders, and card queries follow the snapshot', () async {
    final harness = StudyHarness();
    final goal = valueOf(await harness.actions.createGoal(title: '英语'));
    harness.tick();
    final renamed = valueOf(
      await harness.actions.updateGoal(id: goal.id, title: '英语听力'),
    );
    expect(renamed.title, '英语听力');
    harness.tick();
    final archived = valueOf(
      await harness.actions.updateGoal(
        id: goal.id,
        status: GoalStatus.archived,
      ),
    );
    expect(archived.status, GoalStatus.archived);
    harness.tick();
    valueOf(await harness.actions.restoreGoal(goal.id));

    final today = valueOf(
      await harness.actions.createTask(title: '精听', goalId: goal.id),
    );
    final tomorrow = valueOf(
      await harness.actions.createTask(
        title: '跟读',
        plannedDate: const LocalDate(2026, 12, 19),
      ),
    );
    harness.tick();
    valueOf(await harness.actions.updateTask(id: today.id, title: '精听第一课'));
    harness.tick();
    final reminded = valueOf(
      await harness.actions.setTaskReminder(
        taskId: today.id,
        timeOfDay: const LocalTime(8, 30),
        repeat: ReminderRepeat.daily,
      ),
    );
    expect(reminded.reminderRuleId, isNotNull);
    expect(
      harness.repository.read().reminderRules.single.timeOfDay,
      const LocalTime(8, 30),
    );
    harness.tick();
    final cleared = valueOf(await harness.actions.clearTaskReminder(today.id));
    expect(cleared.reminderRuleId, isNull);

    harness.tick();
    valueOf(await harness.actions.completeTask(today.id));
    harness.tick();
    valueOf(await harness.actions.deleteTask(tomorrow.id));

    final plans = buildPlansOverview(
      snapshot: harness.repository.read(),
      zone: harness.zone,
      today: harness.zone.localDate(harness.clock.instant),
    );
    expect(plans.goals.single.goalId, goal.id);
    expect(plans.completed.single.task.title, '精听第一课');
    expect(plans.today, isEmpty);
    expect(plans.upcoming, isEmpty);

    final card = valueOf(
      await harness.actions.createCard(
        front: 'volatile',
        back: '易失',
        goalId: goal.id,
        tags: const ['词汇'],
      ),
    );
    harness.tick();
    valueOf(await harness.actions.updateCard(id: card.id, back: '可见性'));
    final matches = queryCards(
      snapshot: harness.repository.read(),
      zone: harness.zone,
      query: 'vola',
      tag: '词汇',
      goalId: goal.id,
    );
    expect(matches.single.card.back, '可见性');
    harness.tick();
    valueOf(await harness.actions.archiveCard(card.id));
    expect(
      queryCards(snapshot: harness.repository.read(), zone: harness.zone),
      isEmpty,
    );
    expect(
      queryCards(
        snapshot: harness.repository.read(),
        zone: harness.zone,
        includeArchived: true,
      ),
      hasLength(1),
    );
    harness.tick();
    valueOf(await harness.actions.deleteCard(card.id));
    expect(
      queryCards(
        snapshot: harness.repository.read(),
        zone: harness.zone,
        includeArchived: true,
      ),
      isEmpty,
    );
  });
}
