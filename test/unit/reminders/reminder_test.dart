import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/application/services/in_process_reminder_scheduler.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/core/platform_capabilities/platform_capabilities.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';

void main() {
  test('a daily rule expands inside the rolling window with stable ids', () {
    final occurrences = const ReminderExpander().expand(
      rules: [_daily()],
      from: DateTime.utc(2026, 12, 18),
    );
    expect(occurrences, hasLength(14));
    expect(occurrences.first.at, DateTime.utc(2026, 12, 18, 12));
    expect(occurrences.last.at, DateTime.utc(2026, 12, 31, 12));
    expect(occurrences.first.taskId, 'task-1');
    final again = const ReminderExpander().expand(
      rules: [_daily()],
      from: DateTime.utc(2026, 12, 18),
    );
    expect(
      again.map((item) => item.localNotificationId),
      occurrences.map((item) => item.localNotificationId),
    );
  });

  test('AT-04 replans local notifications and ignores another device id', () {
    final original = const ReminderExpander().expand(
      rules: [_daily()],
      from: DateTime.utc(2026, 12, 18),
    );
    final device = DeviceReminderState(
      enabled: true,
      permission: PermissionState.granted,
      notificationIds: {
        for (final item in original)
          item.occurrenceKey: item.localNotificationId,
        'foreign-rule|2026-12-18T12:00:00.000Z': '999999',
      },
    );
    final moved = _daily().copyWith(timeOfDay: const LocalTime(21, 0));
    final upcoming = const ReminderExpander().expand(
      rules: [moved],
      from: DateTime.utc(2026, 12, 18),
    );
    final change = planReminders(upcoming: upcoming, device: device);
    expect(change.cancelIds, contains(original.first.localNotificationId));
    expect(
      change.schedule.map((item) => item.localNotificationId),
      isNot(contains('999999')),
    );
    final applied = applyScheduleChange(device, change);
    expect(applied.notificationIds.values, isNot(contains('999999')));
    expect(
      applied.notificationIds.keys.toSet(),
      upcoming.map((item) => item.occurrenceKey).toSet(),
    );
  });

  test(
    'the in-process scheduler fires a due reminder on the next poll only',
    () {
      fakeAsync((async) {
        final scheduler = InProcessReminderScheduler(
          clock: const SystemClock(),
          platform: PlatformCapabilities.linux,
        );
        final fired = <ReminderOccurrence>[];
        scheduler.fires.listen(fired.add);
        final at = const SystemClock().now().add(const Duration(seconds: 45));
        scheduler.scheduleOneShot(
          ReminderOccurrence(
            ruleId: 'rule',
            at: at,
            taskId: 'task',
            goalId: null,
            localNotificationId: '7',
          ),
        );
        async.elapse(const Duration(seconds: 30));
        expect(fired, isEmpty);
        async.elapse(const Duration(seconds: 30));
        expect(fired, hasLength(1));
        async.elapse(const Duration(seconds: 30));
        expect(fired, hasLength(1));
        scheduler.dispose();
      });
    },
  );

  test('platform capabilities match the documented gaps', () {
    expect(PlatformCapabilities.linux.hasSystemScheduleQueue, isFalse);
    expect(
      PlatformCapabilities.windows.supportsRepeatingNotifications,
      isFalse,
    );
    expect(PlatformCapabilities.ios.pendingNotificationLimit, 64);
    expect(PlatformCapabilities.android.hasSystemScheduleQueue, isTrue);
  });
}

ReminderRule _daily() {
  return ReminderRule(
    id: 'rule-1',
    schemaVersion: 1,
    taskId: 'task-1',
    goalId: null,
    timeOfDay: const LocalTime(20, 0),
    repeat: ReminderRepeat.daily,
    daysOfWeek: const [],
    onDate: null,
    timezone: 'Asia/Shanghai',
    enabled: true,
    audit: Audit(
      createdAt: DateTime.utc(2026, 12, 18),
      updatedAt: DateTime.utc(2026, 12, 18),
      createdByDeviceId: 'device',
      updatedByDeviceId: 'device',
      deletedAt: null,
    ),
  );
}
