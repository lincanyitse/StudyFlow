import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

/// One user's learning records. Derived task status and review queues are not
/// stored here.
final class StudySnapshot {
  const StudySnapshot({
    this.goals = const [],
    this.tasks = const [],
    this.studyEvents = const [],
    this.cards = const [],
    this.reviewEvents = const [],
    this.reminderRules = const [],
  });

  final List<LearningGoal> goals;
  final List<StudyTask> tasks;
  final List<StudyEvent> studyEvents;
  final List<Flashcard> cards;
  final List<ReviewEvent> reviewEvents;
  final List<ReminderRule> reminderRules;

  static const empty = StudySnapshot();

  String get canonical => encodeCanonicalJson({
    'goals': [for (final goal in goals) goal.toJson()],
    'tasks': [for (final task in tasks) task.toJson()],
    'studyEvents': [for (final event in studyEvents) event.toJson()],
    'cards': [for (final card in cards) card.toJson()],
    'reviewEvents': [for (final event in reviewEvents) event.toJson()],
    'reminderRules': [for (final rule in reminderRules) rule.toJson()],
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StudySnapshot && other.canonical == canonical;

  @override
  int get hashCode => canonical.hashCode;
}

int compareRevision({
  required DateTime leftAt,
  required String leftDeviceId,
  required DateTime rightAt,
  required String rightDeviceId,
}) {
  final time = leftAt.compareTo(rightAt);
  if (time != 0) {
    return time;
  }
  return leftDeviceId.compareTo(rightDeviceId);
}
