import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/data/repositories/memory/memory_study_repository.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';

void main() {
  test('the first watch event is the current snapshot', () async {
    final repository = MemoryStudyRepository();
    final seen = repository.watch();
    expect(await seen.first, repository.read());
    await repository.dispose();
  });

  test('an older edit does not resurrect a deleted goal', () async {
    final repository = MemoryStudyRepository();
    final created = _goal(DateTime.utc(2026, 12, 18), deletedAt: null);
    await repository.saveGoal(created);
    final deleted = _goal(
      DateTime.utc(2026, 12, 19),
      deletedAt: DateTime.utc(2026, 12, 19),
    );
    await repository.saveGoal(deleted);
    await repository.saveGoal(
      _goal(DateTime.utc(2026, 12, 18, 12), deletedAt: null),
    );
    expect(repository.read().goals.single.isDeleted, isTrue);
    await repository.saveGoal(
      _goal(DateTime.utc(2026, 12, 20), deletedAt: null),
    );
    expect(repository.read().goals.single.isDeleted, isFalse);
    await repository.dispose();
  });

  test('saving the same revision twice keeps one goal', () async {
    final repository = MemoryStudyRepository();
    final event = _goal(DateTime.utc(2026));
    await repository.saveGoal(event);
    await repository.saveGoal(event);
    expect(repository.read().goals, hasLength(1));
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
