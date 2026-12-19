import 'dart:async';

import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

/// Persistence port. The memory implementation is the reference for merge
/// behavior; a later engine has to pass the same contract tests.
abstract interface class StudyRepository {
  StudySnapshot read();

  Stream<StudySnapshot> watch();

  Future<void> saveGoal(LearningGoal goal);

  Future<void> saveTask(StudyTask task);

  Future<void> saveCard(Flashcard card);

  Future<void> saveRule(ReminderRule rule);

  Future<void> appendStudyEvent(StudyEvent event);

  Future<void> appendReviewEvent(ReviewEvent event);

  Future<void> replaceAll(StudySnapshot snapshot);

  Future<void> clear();

  Future<void> dispose();
}
