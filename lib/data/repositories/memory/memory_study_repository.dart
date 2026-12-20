import 'dart:async';

import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

final class MemoryStudyRepository implements StudyRepository {
  final Map<String, LearningGoal> _goals = {};
  final Map<String, StudyTask> _tasks = {};
  final Map<String, StudyEvent> _studyEvents = {};
  final Map<String, Flashcard> _cards = {};
  final Map<String, ReviewEvent> _reviewEvents = {};
  final Map<String, ReminderRule> _rules = {};
  final StreamController<StudySnapshot> _updates =
      StreamController<StudySnapshot>.broadcast();
  StudySnapshot? _cached;

  @override
  StudySnapshot read() {
    final cached = _cached;
    if (cached != null) {
      return cached;
    }
    final goals = _goals.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final tasks = _tasks.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final cards = _cards.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final rules = _rules.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final studyEvents = _studyEvents.values.toList()..sort(compareStudyEvents);
    final reviewEvents = _reviewEvents.values.toList()
      ..sort(compareReviewEvents);
    return _cached = StudySnapshot(
      goals: goals,
      tasks: tasks,
      studyEvents: studyEvents,
      cards: cards,
      reviewEvents: reviewEvents,
      reminderRules: rules,
    );
  }

  @override
  Stream<StudySnapshot> watch() async* {
    yield read();
    yield* _updates.stream;
  }

  @override
  Future<void> saveGoal(LearningGoal goal) async {
    _save(_goals, goal, goal.id, (g) => (g.updatedAt, g.updatedByDeviceId));
  }

  @override
  Future<void> saveTask(StudyTask task) async {
    _save(_tasks, task, task.id, (t) => (t.updatedAt, t.updatedByDeviceId));
  }

  @override
  Future<void> saveCard(Flashcard card) async {
    _save(_cards, card, card.id, (c) => (c.updatedAt, c.updatedByDeviceId));
  }

  @override
  Future<void> saveRule(ReminderRule rule) async {
    _save(_rules, rule, rule.id, (r) => (r.updatedAt, r.updatedByDeviceId));
  }

  @override
  Future<void> appendStudyEvent(StudyEvent event) async {
    if (_studyEvents.containsKey(event.id)) {
      return;
    }
    _studyEvents[event.id] = event;
    _emit();
  }

  @override
  Future<void> appendReviewEvent(ReviewEvent event) async {
    if (_reviewEvents.containsKey(event.id)) {
      return;
    }
    _reviewEvents[event.id] = event;
    _emit();
  }

  @override
  Future<void> replaceAll(StudySnapshot snapshot) async {
    _goals
      ..clear()
      ..addAll({for (final goal in snapshot.goals) goal.id: goal});
    _tasks
      ..clear()
      ..addAll({for (final task in snapshot.tasks) task.id: task});
    _cards
      ..clear()
      ..addAll({for (final card in snapshot.cards) card.id: card});
    _rules
      ..clear()
      ..addAll({for (final rule in snapshot.reminderRules) rule.id: rule});
    _studyEvents
      ..clear()
      ..addAll({for (final event in snapshot.studyEvents) event.id: event});
    _reviewEvents
      ..clear()
      ..addAll({for (final event in snapshot.reviewEvents) event.id: event});
    _emit();
  }

  @override
  Future<void> clear() async {
    _goals.clear();
    _tasks.clear();
    _cards.clear();
    _rules.clear();
    _studyEvents.clear();
    _reviewEvents.clear();
    _emit();
  }

  var _disposed = false;

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _updates.close();
  }

  void _save<T>(
    Map<String, T> store,
    T incoming,
    String id,
    (DateTime, String) Function(T document) revisionOf,
  ) {
    final existing = store[id];
    if (existing != null) {
      final existingRevision = revisionOf(existing);
      final incomingRevision = revisionOf(incoming);
      final compare = compareRevision(
        leftAt: existingRevision.$1,
        leftDeviceId: existingRevision.$2,
        rightAt: incomingRevision.$1,
        rightDeviceId: incomingRevision.$2,
      );
      if (compare >= 0) {
        return;
      }
    }
    store[id] = incoming;
    _emit();
  }

  void _emit() {
    _cached = null;
    if (!_updates.isClosed) {
      _updates.add(read());
    }
  }
}
