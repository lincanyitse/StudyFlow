import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/application/services/sync_status.dart';
import 'package:studyflow/application/use_cases/study_actions.dart';
import 'package:studyflow/application/use_cases/study_failure.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';
import 'package:studyflow/data/repositories/snapshot_merge.dart';
import 'package:studyflow/domain/review/review_event.dart';

import '../../support/unwrap.dart';

void main() {
  test(
    'AT-01 creates a goal and two tasks without waiting on a network',
    () async {
      final harness = _Harness();
      final goal = await harness.actions.createGoal(title: '英语听力');
      final first = await harness.actions.createTask(title: '精听');
      final second = await harness.actions.createTask(
        title: '跟读',
        goalId: _value(goal).id,
      );
      expect(first, isA<Success<dynamic, StudyFailure>>());
      expect(second, isA<Success<dynamic, StudyFailure>>());
      expect(harness.repository.read().goals, hasLength(1));
      expect(harness.repository.read().tasks, hasLength(2));
      final today = buildTodayOverview(
        snapshot: harness.repository.read(),
        zone: harness.zone,
        now: harness.clock.instant,
      );
      expect(today.tasks, hasLength(2));
      final menu = buildQuickMenu(
        snapshot: harness.repository.read(),
        zone: harness.zone,
        now: harness.clock.instant,
        syncStatus: SyncStatus.localHealthy,
      );
      expect(menu.openTasks, hasLength(2));
      expect(menu.dueReviewCount, 0);
      expect(menu.nextReminderAt, isNull);
    },
  );

  test('AT-02 records completion and study minutes', () async {
    final harness = _Harness();
    final task = _value(await harness.actions.createTask(title: '精听'));
    final event = _value(
      await harness.actions.completeTask(task.id, durationMinutes: 25),
    );
    await harness.actions.completeTask(task.id, durationMinutes: 25);
    expect(harness.repository.read().studyEvents, hasLength(1));
    expect(event.durationMinutes, 25);
    final today = buildTodayOverview(
      snapshot: harness.repository.read(),
      zone: harness.zone,
      now: harness.clock.instant,
    );
    expect(today.completedCount, 1);
    expect(today.minutes, 25);
  });

  test('AT-03 two copies converge without duplicating events', () async {
    final left = _Harness(deviceId: 'device-a');
    final right = _Harness(deviceId: 'device-b');
    final sharedCard = _value(
      await left.actions.createCard(front: '问题', back: '答案'),
    );
    await right.repository.saveCard(sharedCard);
    left.clock.instant = DateTime.utc(2026, 12, 19, 1);
    right.clock.instant = DateTime.utc(2026, 12, 19, 2);
    await left.actions.createTask(title: '左边的任务');
    await right.actions.createTask(title: '右边的任务');
    final leftEdit = sharedCard.copyWith(
      back: '左边的答案',
      audit: sharedCard.audit.revised(
        updatedAt: left.clock.instant,
        deviceId: 'device-a',
      ),
    );
    final rightEdit = sharedCard.copyWith(
      back: '右边的答案',
      audit: sharedCard.audit.revised(
        updatedAt: right.clock.instant,
        deviceId: 'device-b',
      ),
    );
    await left.repository.saveCard(leftEdit);
    await right.repository.saveCard(rightEdit);
    final event = _value(
      await left.actions.reviewCard(
        cardId: sharedCard.id,
        rating: ReviewRating.good,
      ),
    );
    await right.repository.appendReviewEvent(event);
    await right.repository.appendReviewEvent(event);

    final merged = mergeSnapshots(
      left.repository.read(),
      right.repository.read(),
    );
    final reverse = mergeSnapshots(
      right.repository.read(),
      left.repository.read(),
    );
    expect(merged, reverse);
    expect(
      merged.tasks.map((task) => task.title),
      containsAll(['左边的任务', '右边的任务']),
    );
    expect(merged.cards.single.back, '右边的答案');
    expect(merged.reviewEvents, hasLength(1));
    final twice = mergeSnapshots(merged, reverse);
    expect(twice.reviewEvents, hasLength(1));
  });

  test('AT-05 restores a backup only after confirmation', () async {
    final source = _Harness();
    final goal = _value(await source.actions.createGoal(title: '英语听力'));
    final task = _value(
      await source.actions.createTask(title: '精听', goalId: goal.id),
    );
    await source.actions.completeTask(task.id, durationMinutes: 25);
    await source.actions.createCard(front: '问题', back: '答案', goalId: goal.id);
    final bytes = source.actions.backups.export(
      snapshot: source.repository.read(),
      createdAt: source.clock.instant,
      deviceId: source.deviceId,
    );
    expect(
      source.actions.backups.export(
        snapshot: source.repository.read(),
        createdAt: source.clock.instant,
        deviceId: source.deviceId,
      ),
      bytes,
    );

    final clean = _Harness(deviceId: 'clean');
    Uint8List? saved;
    final refused = await clean.actions.restoreBackup(
      bytes: bytes,
      confirmed: false,
      saveCurrent: (backup) => saved = backup,
    );
    expect(refused, isA<Failure<void, StudyFailure>>());
    expect(saved, isNull);
    expect(clean.repository.read().goals, isEmpty);

    final restored = await clean.actions.restoreBackup(
      bytes: bytes,
      confirmed: true,
      saveCurrent: (backup) => saved = backup,
    );
    expect(restored, isA<Success<void, StudyFailure>>());
    expect(saved, isNotNull);
    expect(clean.repository.read().goals.single.title, '英语听力');
    expect(clean.repository.read().tasks.single.goalId, goal.id);
    expect(clean.repository.read().studyEvents, hasLength(1));
    expect(clean.repository.read().cards, hasLength(1));

    final broken = Uint8List.fromList(bytes);
    broken[broken.length ~/ 2] ^= 0xff;
    final rejected = await clean.actions.restoreBackup(
      bytes: broken,
      confirmed: true,
      saveCurrent: (_) {},
    );
    expect(rejected, isA<Failure<void, StudyFailure>>());
    expect(clean.repository.read().goals.single.title, '英语听力');
  });
}

final class _Harness {
  _Harness({String deviceId = 'device-a'})
    : deviceId = deviceId,
      clock = FixedClock(DateTime.utc(2026, 12, 18, 1)),
      zone = ZoneId('Asia/Shanghai'),
      repository = MemoryStudyRepository() {
    actions = StudyActions(
      repository: repository,
      clock: clock,
      ids: SequenceIdGenerator(prefix: deviceId),
      deviceId: deviceId,
      zone: zone,
    );
  }

  final String deviceId;
  final FixedClock clock;
  final ZoneId zone;
  final MemoryStudyRepository repository;
  late final StudyActions actions;
}

T _value<T>(Result<T, StudyFailure> result) {
  return unwrapOrFail(result, (error) => error.message);
}
