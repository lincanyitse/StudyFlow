import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';

/// Commutative merge used to imitate two devices exchanging records.
/// Documents use last-write-wins on `(updatedAt, updatedByDeviceId)`.
/// Events with the same id collapse to one record.
StudySnapshot mergeSnapshots(StudySnapshot left, StudySnapshot right) {
  return StudySnapshot(
    goals: _mergeDocs(
      left.goals,
      right.goals,
      (goal) => goal.id,
      (goal) => (goal.updatedAt, goal.updatedByDeviceId),
      (goal) => goal.toJson(),
    ),
    tasks: _mergeDocs(
      left.tasks,
      right.tasks,
      (task) => task.id,
      (task) => (task.updatedAt, task.updatedByDeviceId),
      (task) => task.toJson(),
    ),
    cards: _mergeDocs(
      left.cards,
      right.cards,
      (card) => card.id,
      (card) => (card.updatedAt, card.updatedByDeviceId),
      (card) => card.toJson(),
    ),
    reminderRules: _mergeDocs(
      left.reminderRules,
      right.reminderRules,
      (rule) => rule.id,
      (rule) => (rule.updatedAt, rule.updatedByDeviceId),
      (rule) => rule.toJson(),
    ),
    studyEvents: _union(
      left.studyEvents,
      right.studyEvents,
      (event) => event.id,
      (event) => event.toJson(),
      compareStudyEvents,
    ),
    reviewEvents: _union(
      left.reviewEvents,
      right.reviewEvents,
      (event) => event.id,
      (event) => event.toJson(),
      compareReviewEvents,
    ),
  );
}

List<T> _mergeDocs<T>(
  List<T> left,
  List<T> right,
  String Function(T) id,
  (DateTime, String) Function(T) revision,
  Map<String, Object?> Function(T) json,
) {
  final merged = <String, T>{};
  for (final item in [...left, ...right]) {
    final key = id(item);
    final existing = merged[key];
    if (existing == null) {
      merged[key] = item;
      continue;
    }
    merged[key] = _prefer(existing, item, revision, json);
  }
  final values = merged.values.toList()..sort((a, b) => id(a).compareTo(id(b)));
  return values;
}

T _prefer<T>(
  T left,
  T right,
  (DateTime, String) Function(T) revision,
  Map<String, Object?> Function(T) json,
) {
  final leftRevision = revision(left);
  final rightRevision = revision(right);
  final compare = compareRevision(
    leftAt: leftRevision.$1,
    leftDeviceId: leftRevision.$2,
    rightAt: rightRevision.$1,
    rightDeviceId: rightRevision.$2,
  );
  if (compare > 0) {
    return left;
  }
  if (compare < 0) {
    return right;
  }
  return _preferCanonical(left, right, json);
}

T _preferCanonical<T>(T left, T right, Map<String, Object?> Function(T) json) {
  final leftJson = encodeCanonicalJson(json(left));
  final rightJson = encodeCanonicalJson(json(right));
  return leftJson.compareTo(rightJson) >= 0 ? left : right;
}

List<T> _union<T>(
  List<T> left,
  List<T> right,
  String Function(T) id,
  Map<String, Object?> Function(T) json,
  int Function(T, T) sort,
) {
  final merged = <String, T>{};
  for (final item in [...left, ...right]) {
    final key = id(item);
    final existing = merged[key];
    merged[key] = existing == null
        ? item
        : _preferCanonical(existing, item, json);
  }
  final values = merged.values.toList()..sort(sort);
  return values;
}
