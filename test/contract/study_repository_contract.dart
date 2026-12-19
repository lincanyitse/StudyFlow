import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/study_events/study_event.dart';

void runStudyRepositoryContract(
  String name,
  Future<StudyRepository> Function() create,
) {
  test('$name publishes the current snapshot to a new listener', () async {
    final repository = await create();
    expect(await repository.watch().first, repository.read());
    await repository.dispose();
  });

  test('$name keeps a tombstone ahead of an older edit', () async {
    final repository = await create();
    await repository.saveGoal(_goal(DateTime.utc(2026, 12, 18)));
    await repository.saveGoal(
      _goal(DateTime.utc(2026, 12, 19), deletedAt: DateTime.utc(2026, 12, 19)),
    );
    await repository.saveGoal(_goal(DateTime.utc(2026, 12, 18, 12)));
    expect(repository.read().goals.single.isDeleted, isTrue);
    await repository.saveGoal(_goal(DateTime.utc(2026, 12, 20)));
    expect(repository.read().goals.single.isDeleted, isFalse);
    await repository.dispose();
  });

  test('$name ignores a repeated revision and a repeated event', () async {
    final repository = await create();
    final goal = _goal(DateTime.utc(2026));
    await repository.saveGoal(goal);
    await repository.saveGoal(goal);
    final event = StudyEvent(
      id: 'event-1',
      schemaVersion: 1,
      taskId: 'missing-task',
      type: StudyEventType.manualDurationRecorded,
      occurredAt: DateTime.utc(2026, 12, 18),
      durationMinutes: 5,
      note: null,
      deviceId: 'device',
      correctsEventId: null,
    );
    await repository.appendStudyEvent(event);
    await repository.appendStudyEvent(event);
    expect(repository.read().goals, hasLength(1));
    expect(repository.read().studyEvents, hasLength(1));
    await repository.dispose();
  });
}

LearningGoal _goal(DateTime updatedAt, {DateTime? deletedAt}) {
  return LearningGoal(
    id: 'goal-1',
    schemaVersion: 1,
    title: '英语',
    description: updatedAt.toIso8601String(),
    status: GoalStatus.active,
    startDate: null,
    targetDate: null,
    weeklyTargetMinutes: null,
    colorKey: null,
    audit: Audit(
      createdAt: DateTime.utc(2026),
      updatedAt: updatedAt,
      createdByDeviceId: 'device',
      updatedByDeviceId: 'device',
      deletedAt: deletedAt,
    ),
  );
}
