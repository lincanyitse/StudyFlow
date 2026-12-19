import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

import '../../support/unwrap.dart';

void main() {
  test('documented goal, task, event, card, and review fixtures decode', () {
    final goal = _ok(LearningGoal.decode(jsonDecode(_goalFixture)));
    expect(goal.title, '英语听力');
    expect(goal.weeklyTargetMinutes, 150);
    expect(goal.targetDate, isNull);

    final task = _ok(StudyTask.decode(jsonDecode(_taskFixture)));
    expect(task.title, '精听一段 5 分钟材料');
    expect(task.estimatedMinutes, 25);
    expect(task.goalId, 'goal-uuid');

    final event = _ok(StudyEvent.decode(jsonDecode(_eventFixture)));
    expect(event.type, StudyEventType.taskCompleted);
    expect(event.durationMinutes, 28);

    final card = _ok(Flashcard.decode(jsonDecode(_cardFixture)));
    expect(card.front, 'Java volatile 解决什么问题？');
    expect(card.tags, ['java', 'concurrency']);

    final review = _ok(ReviewEvent.decode(jsonDecode(_reviewFixture)));
    expect(review.rating, ReviewRating.good);
    expect(review.algorithmVersion, 'sm2-inspired-v1');

    expect(
      LearningGoal.decode(goal.toJson()),
      isA<Success<LearningGoal, String>>(),
    );
    expect(StudyTask.decode(task.toJson()), isA<Success<StudyTask, String>>());
  });

  test('invalid documents are rejected', () {
    expect(
      LearningGoal.decode({'schemaVersion': 2, 'id': 'g', 'title': '英语'}),
      isA<Failure<LearningGoal, String>>(),
    );
    expect(
      LearningGoal.decode({
        'schemaVersion': 1,
        'id': 'g',
        'title': '   ',
        'description': '',
        'status': 'active',
      }),
      isA<Failure<LearningGoal, String>>(),
    );
    expect(
      StudyTask.decode({
        'schemaVersion': 1,
        'id': 't',
        'title': '听写',
        'plannedDate': '2026-02-31',
        'estimatedMinutes': 25,
        'priority': 'normal',
      }),
      isA<Failure<StudyTask, String>>(),
    );
    expect(
      StudyEvent.decode({
        'schemaVersion': 1,
        'id': 'e',
        'taskId': 't',
        'type': 'task_completed',
        'occurredAt': '2026-12-19T12:15:00Z',
        'durationMinutes': -1,
        'deviceId': 'device',
      }),
      isA<Failure<StudyEvent, String>>(),
    );
    expect(
      LearningGoal.decode({
        'schemaVersion': 1,
        'id': 'g',
        'title': '英语',
        'mystery': true,
      }),
      isA<Failure<LearningGoal, String>>(),
    );
  });
}

T _ok<T>(Result<T, String> result) {
  return unwrapOrFail(result, (error) => error);
}

const _goalFixture = '''
{
  "id": "goal-uuid",
  "schemaVersion": 1,
  "title": "英语听力",
  "description": "每周进行听力训练",
  "status": "active",
  "startDate": "2026-12-18",
  "targetDate": null,
  "weeklyTargetMinutes": 150,
  "colorKey": "green",
  "createdAt": "2026-12-18T10:00:00Z",
  "updatedAt": "2026-12-18T10:00:00Z"
}
''';

const _taskFixture = '''
{
  "id": "task-uuid",
  "schemaVersion": 1,
  "goalId": "goal-uuid",
  "title": "精听一段 5 分钟材料",
  "plannedDate": "2026-12-19",
  "estimatedMinutes": 25,
  "priority": "normal",
  "status": "open",
  "reminderRuleId": "reminder-uuid",
  "createdAt": "2026-12-18T10:00:00Z",
  "updatedAt": "2026-12-18T10:00:00Z"
}
''';

const _eventFixture = '''
{
  "id": "event-uuid",
  "schemaVersion": 1,
  "taskId": "task-uuid",
  "type": "task_completed",
  "occurredAt": "2026-12-19T12:15:00Z",
  "durationMinutes": 28,
  "note": "完成第一轮精听",
  "deviceId": "device-id"
}
''';

const _cardFixture = '''
{
  "id": "card-uuid",
  "schemaVersion": 1,
  "goalId": "goal-uuid",
  "front": "Java volatile 解决什么问题？",
  "back": "可见性与一定的有序性保证，不保证复合操作原子性。",
  "tags": ["java", "concurrency"],
  "archived": false
}
''';

const _reviewFixture = '''
{
  "id": "review-event-uuid",
  "schemaVersion": 1,
  "cardId": "card-uuid",
  "rating": "good",
  "reviewedAt": "2026-12-19T12:30:00Z",
  "algorithmVersion": "sm2-inspired-v1",
  "deviceId": "device-id"
}
''';
