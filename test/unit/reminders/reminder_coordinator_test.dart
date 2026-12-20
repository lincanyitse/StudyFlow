import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/application/services/in_process_reminder_scheduler.dart';
import 'package:studyflow/application/services/reminder_coordinator.dart';
import 'package:studyflow/core/platform_capabilities/platform_capabilities.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

import '../../support/study_harness.dart';

void main() {
  test('rebuilds on snapshot changes and honors the device switch', () {
    fakeAsync((async) {
      final harness = StudyHarness();
      harness.clock.instant = DateTime.utc(2026, 12, 20, 1);
      final scheduler = InProcessReminderScheduler(
        clock: harness.clock,
        platform: PlatformCapabilities.android,
      );
      final coordinator = ReminderCoordinator(
        scheduler: scheduler,
        repository: harness.repository,
        clock: harness.clock,
        enabled: true,
      );
      async.flushMicrotasks();
      expect(coordinator.upcoming(), isEmpty);

      late StudyTask task;
      harness.actions
          .createTask(title: '晨读')
          .then((result) => task = unwrap(result));
      async.flushMicrotasks();
      harness.tick();
      harness.actions.setTaskReminder(
        taskId: task.id,
        timeOfDay: const LocalTime(10, 0),
        repeat: ReminderRepeat.daily,
      );
      async.flushMicrotasks();

      final upcoming = coordinator.upcoming(limit: 50);
      expect(upcoming, hasLength(14));
      expect(upcoming.first.at, DateTime.utc(2026, 12, 20, 2));
      expect(upcoming.first.taskId, task.id);

      coordinator.setEnabled(false);
      async.flushMicrotasks();
      expect(coordinator.upcoming(), isEmpty);
      harness.clock.instant = DateTime.utc(2026, 12, 20, 2, 0, 5);
      async.elapse(const Duration(seconds: 30));
      expect(scheduler.deviceState.notificationIds, isEmpty);

      coordinator.setEnabled(true);
      async.flushMicrotasks();
      expect(coordinator.upcoming(limit: 50), hasLength(14));
      coordinator.dispose();
      async.flushMicrotasks();
    });
  });

  test('fires a due reminder once and skips completed one-shot tasks', () {
    fakeAsync((async) {
      final harness = StudyHarness();
      harness.clock.instant = DateTime.utc(2026, 12, 20, 1);
      final scheduler = InProcessReminderScheduler(
        clock: harness.clock,
        platform: PlatformCapabilities.android,
      );
      final coordinator = ReminderCoordinator(
        scheduler: scheduler,
        repository: harness.repository,
        clock: harness.clock,
        enabled: true,
      );
      final fired = <String?>[];
      coordinator.fires.listen((occurrence) => fired.add(occurrence.taskId));

      late StudyTask doneTask;
      harness.actions
          .createTask(title: '已完成单次')
          .then((result) => doneTask = unwrap(result));
      async.flushMicrotasks();
      harness.tick();
      harness.actions.setTaskReminder(
        taskId: doneTask.id,
        timeOfDay: const LocalTime(10, 0),
        repeat: ReminderRepeat.once,
        onDate: harness.zone.localDate(harness.clock.instant),
      );
      async.flushMicrotasks();
      harness.tick();
      harness.actions.completeTask(doneTask.id);
      async.flushMicrotasks();

      late StudyTask pendingTask;
      harness.actions
          .createTask(title: '待提醒')
          .then((result) => pendingTask = unwrap(result));
      async.flushMicrotasks();
      harness.tick();
      harness.actions.setTaskReminder(
        taskId: pendingTask.id,
        timeOfDay: const LocalTime(10, 0),
        repeat: ReminderRepeat.once,
        onDate: harness.zone.localDate(harness.clock.instant),
      );
      async.flushMicrotasks();
      expect(coordinator.upcoming().map((item) => item.taskId), [
        pendingTask.id,
      ]);

      harness.clock.instant = DateTime.utc(2026, 12, 20, 2, 0, 5);
      async.elapse(const Duration(seconds: 30));
      expect(fired, [pendingTask.id]);
      async.elapse(const Duration(minutes: 2));
      expect(fired, [pendingTask.id]);

      coordinator.dispose();
      async.flushMicrotasks();
    });
  });
}

T unwrap<T>(Result<T, dynamic> result) {
  return switch (result) {
    Success(:final value) => value,
    Failure(:final error) => throw StateError('$error'),
  };
}
