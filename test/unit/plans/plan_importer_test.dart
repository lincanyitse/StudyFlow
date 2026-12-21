import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/application/use_cases/plan_importer.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/plans/plan_import.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

import '../../support/study_harness.dart';
import '../../support/unwrap.dart';

void main() {
  test('imports goal, table-driven dates, and per-task reminders', () async {
    final harness = StudyHarness();
    final draft = unwrapOrFail(
      PlanImportParser.parseMarkdownText(
        '---\n'
        'title: 14 天商务沟通与个人营销训练\n'
        'description: 从技术开发者到技术服务提供者\n'
        'startDate: 2026-12-21\n'
        'weeklyTargetMinutes: 350\n'
        '---\n'
        '- [ ] Day 1 · 自我介绍｜时长：50m｜提醒：20:00\n'
        '- [ ] Day 1 · 补充录音｜提醒：21:30\n'
        '- [ ] Day 14 · 综合模拟\n',
      ),
      (error) => error.displayMessage,
    );

    final result = valueOf(
      await PlanImporter(actions: harness.actions).importPlan(
        draft: draft,
        startDate: const LocalDate(2027, 1, 4),
        reminderMode: PlanReminderMode.fromFile,
      ),
    );
    expect(result.createdTasks, 3);
    expect(result.createdReminders, 2);

    final snapshot = harness.repository.read();
    final goal = snapshot.goals.single;
    expect(goal.id, result.goalId);
    expect(goal.startDate, const LocalDate(2027, 1, 4));
    expect(goal.weeklyTargetMinutes, 350);
    expect(goal.description, '从技术开发者到技术服务提供者');

    final tasks = snapshot.tasks;
    expect(tasks.map((t) => t.plannedDate), [
      const LocalDate(2027, 1, 4),
      const LocalDate(2027, 1, 4),
      const LocalDate(2027, 1, 17),
    ]);
    expect(tasks.every((t) => t.goalId == goal.id), isTrue);
    expect(tasks.every((t) => t.reminderRuleId != null), isFalse);
    expect(tasks.where((t) => t.reminderRuleId == null), hasLength(1));

    final rules = snapshot.reminderRules;
    expect(rules, hasLength(2));
    expect(rules.map((r) => r.repeat), everyElement(ReminderRepeat.once));
    expect(rules.map((r) => r.onDate), [
      const LocalDate(2027, 1, 4),
      const LocalDate(2027, 1, 4),
    ]);
    expect(rules.map((r) => r.timeOfDay), [
      const LocalTime(20, 0),
      const LocalTime(21, 30),
    ]);
  });

  test('applies uniform, file-default, and no-reminder modes', () async {
    final harness = StudyHarness();
    const draft = PlanImportDraft(
      title: '商务训练',
      description: '简介\n\n## 附件：评分表.md\n\n满分 100',
      anchorDate: LocalDate(2026, 12, 21),
      weeklyTargetMinutes: 350,
      defaultReminderTime: LocalTime(19, 0),
      tasks: [
        PlanTaskDraft(
          title: 'Day 1 · 自我介绍',
          dayOffset: 0,
          estimatedMinutes: 50,
          priority: TaskPriority.normal,
          reminderTime: LocalTime(9, 0),
          sourceLine: 1,
        ),
        PlanTaskDraft(
          title: 'Day 2 · 逻辑表达',
          dayOffset: 1,
          estimatedMinutes: 50,
          priority: TaskPriority.high,
          sourceLine: 2,
        ),
      ],
      warnings: [],
    );

    final fromFile = valueOf(
      await PlanImporter(actions: harness.actions).importPlan(
        draft: draft,
        startDate: const LocalDate(2026, 12, 21),
        reminderMode: PlanReminderMode.fromFile,
      ),
    );
    expect(fromFile.createdReminders, 2);

    final uniform = valueOf(
      await PlanImporter(actions: harness.actions).importPlan(
        draft: draft,
        startDate: const LocalDate(2026, 12, 21),
        reminderMode: PlanReminderMode.uniform,
        uniformReminderTime: const LocalTime(8, 30),
      ),
    );
    expect(uniform.createdReminders, 2);

    final none = valueOf(
      await PlanImporter(actions: harness.actions).importPlan(
        draft: draft,
        startDate: const LocalDate(2026, 12, 21),
        reminderMode: PlanReminderMode.none,
      ),
    );
    expect(none.createdReminders, 0);

    final snapshot = harness.repository.read();
    expect(snapshot.goals, hasLength(3));
    expect(snapshot.goals.first.description, contains('## 附件：评分表.md'));
    expect(snapshot.goals.first.weeklyTargetMinutes, 350);
    expect(snapshot.tasks.take(2).map((t) => t.priority), [
      TaskPriority.normal,
      TaskPriority.high,
    ]);

    final fileRules = snapshot.reminderRules
        .where((r) => r.id.startsWith('device-a-') && r.onDate != null)
        .toList();
    expect(
      snapshot.reminderRules.map((r) => r.timeOfDay),
      containsAll([
        const LocalTime(9, 0),
        const LocalTime(19, 0),
        const LocalTime(8, 30),
      ]),
    );
    expect(fileRules, isNotEmpty);
  });
}
