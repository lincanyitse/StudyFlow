import 'dart:convert';

import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/data/backup/snapshot_integrity.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

enum SnapshotDecodeFailure { corrupt, newerVersion }

Result<StudySnapshot, SnapshotDecodeFailure> decodeStudySnapshot(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException {
    return const Failure(SnapshotDecodeFailure.corrupt);
  }
  if (json is! Map) {
    return const Failure(SnapshotDecodeFailure.corrupt);
  }
  final map = json.map((key, value) => MapEntry(key.toString(), value));
  final goals = _decodeList(
    map['goals'],
    LearningGoal.decode,
    (item) => _versionOf(item),
  );
  if (goals is Failure<List<LearningGoal>, SnapshotDecodeFailure>) {
    return Failure(goals.error);
  }
  final tasks = _decodeList(
    map['tasks'],
    StudyTask.decode,
    (item) => _versionOf(item),
  );
  if (tasks is Failure<List<StudyTask>, SnapshotDecodeFailure>) {
    return Failure(tasks.error);
  }
  final events = _decodeList(
    map['studyEvents'],
    StudyEvent.decode,
    (item) => _versionOf(item),
  );
  if (events is Failure<List<StudyEvent>, SnapshotDecodeFailure>) {
    return Failure(events.error);
  }
  final cards = _decodeList(
    map['cards'],
    Flashcard.decode,
    (item) => _versionOf(item),
  );
  if (cards is Failure<List<Flashcard>, SnapshotDecodeFailure>) {
    return Failure(cards.error);
  }
  final reviews = _decodeList(
    map['reviewEvents'],
    ReviewEvent.decode,
    (item) => _versionOf(item),
  );
  if (reviews is Failure<List<ReviewEvent>, SnapshotDecodeFailure>) {
    return Failure(reviews.error);
  }
  final rules = _decodeList(
    map['reminderRules'],
    ReminderRule.decode,
    (item) => _versionOf(item),
  );
  if (rules is Failure<List<ReminderRule>, SnapshotDecodeFailure>) {
    return Failure(rules.error);
  }
  final snapshot = StudySnapshot(
    goals: (goals as Success<List<LearningGoal>, SnapshotDecodeFailure>).value,
    tasks: (tasks as Success<List<StudyTask>, SnapshotDecodeFailure>).value,
    studyEvents:
        (events as Success<List<StudyEvent>, SnapshotDecodeFailure>).value,
    cards: (cards as Success<List<Flashcard>, SnapshotDecodeFailure>).value,
    reviewEvents:
        (reviews as Success<List<ReviewEvent>, SnapshotDecodeFailure>).value,
    reminderRules:
        (rules as Success<List<ReminderRule>, SnapshotDecodeFailure>).value,
  );
  final valid = validateSnapshot(snapshot);
  if (valid is Failure<StudySnapshot, String>) {
    return const Failure(SnapshotDecodeFailure.corrupt);
  }
  return Success(snapshot);
}

int? _versionOf(Object? item) {
  if (item is Map && item['schemaVersion'] is int) {
    return item['schemaVersion'] as int;
  }
  return null;
}

Result<List<T>, SnapshotDecodeFailure> _decodeList<T>(
  Object? value,
  Result<T, String> Function(Object? json) decode,
  int? Function(Object? item) versionOf,
) {
  if (value is! List) {
    return const Failure(SnapshotDecodeFailure.corrupt);
  }
  final items = <T>[];
  for (final item in value) {
    final version = versionOf(item);
    if (version != null && version > supportedSchemaVersion) {
      return const Failure(SnapshotDecodeFailure.newerVersion);
    }
    final decoded = decode(item);
    if (decoded is Failure<T, String>) {
      return const Failure(SnapshotDecodeFailure.corrupt);
    }
    items.add((decoded as Success<T, String>).value);
  }
  return Success(items);
}
