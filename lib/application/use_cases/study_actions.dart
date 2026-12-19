import 'dart:typed_data';

import 'package:collection/collection.dart';
import 'package:studyflow/application/use_cases/study_failure.dart';
import 'package:studyflow/core/ids/id_generator.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/backup/backup_archive.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/review/review_algorithm.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

final class StudyActions {
  StudyActions({
    required this.repository,
    required this.clock,
    required this.ids,
    required this.deviceId,
    required this.zone,
  });

  final StudyRepository repository;
  final Clock clock;
  final IdGenerator ids;
  final String deviceId;
  final ZoneId zone;
  final BackupArchive backups = const BackupArchive();

  Future<Result<LearningGoal, StudyFailure>> createGoal({
    required String title,
    String description = '',
    LocalDate? startDate,
    LocalDate? targetDate,
    int? weeklyTargetMinutes,
    String? colorKey,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      return const Failure(StudyFailure.emptyTitle);
    }
    if (weeklyTargetMinutes != null && weeklyTargetMinutes < 0) {
      return const Failure(StudyFailure.negativeNumber);
    }
    final goal = LearningGoal(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      title: trimmed,
      description: description.trim(),
      status: GoalStatus.active,
      startDate: startDate,
      targetDate: targetDate,
      weeklyTargetMinutes: weeklyTargetMinutes,
      colorKey: colorKey,
      audit: _freshAudit(),
    );
    await repository.saveGoal(goal);
    return Success(goal);
  }

  Future<Result<LearningGoal, StudyFailure>> archiveGoal(String id) {
    return _updateGoal(
      id,
      (goal) => goal.copyWith(status: GoalStatus.archived),
    );
  }

  Future<Result<LearningGoal, StudyFailure>> deleteGoal(String id) {
    final now = clock.now();
    return _updateGoal(
      id,
      (goal) => goal.copyWith(
        audit: goal.audit.revised(
          updatedAt: now,
          deviceId: deviceId,
          deletedAt: now,
        ),
      ),
    );
  }

  Future<Result<StudyTask, StudyFailure>> createTask({
    required String title,
    String? goalId,
    LocalDate? plannedDate,
    int? estimatedMinutes = 25,
    TaskPriority priority = TaskPriority.normal,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      return const Failure(StudyFailure.emptyTitle);
    }
    if (goalId != null && _visibleGoal(repository.read(), goalId) == null) {
      return const Failure(StudyFailure.notFound);
    }
    if (estimatedMinutes != null && estimatedMinutes < 0) {
      return const Failure(StudyFailure.negativeNumber);
    }
    final task = StudyTask(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      goalId: goalId,
      title: trimmed,
      plannedDate: plannedDate ?? zone.localDate(clock.now()),
      estimatedMinutes: estimatedMinutes,
      priority: priority,
      reminderRuleId: null,
      audit: _freshAudit(),
    );
    await repository.saveTask(task);
    return Success(task);
  }

  Future<Result<StudyEvent, StudyFailure>> completeTask(
    String taskId, {
    int? durationMinutes,
    String? note,
  }) async {
    final snapshot = repository.read();
    final task = _visibleTask(snapshot, taskId);
    if (task == null) {
      return const Failure(StudyFailure.notFound);
    }
    if (durationMinutes != null && durationMinutes < 0) {
      return const Failure(StudyFailure.negativeNumber);
    }
    final events = _eventsFor(snapshot, taskId).toList();
    if (projectTask(events).progress == TaskProgress.completed) {
      final existing = events
          .where((event) => event.type == StudyEventType.taskCompleted)
          .last;
      return Success(existing);
    }
    final event = StudyEvent(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      taskId: taskId,
      type: StudyEventType.taskCompleted,
      occurredAt: clock.now(),
      durationMinutes: durationMinutes,
      note: note,
      deviceId: deviceId,
      correctsEventId: null,
    );
    await repository.appendStudyEvent(event);
    return Success(event);
  }

  Future<Result<StudyEvent, StudyFailure>> reopenTask(String taskId) async {
    final snapshot = repository.read();
    final task = _visibleTask(snapshot, taskId);
    if (task == null) {
      return const Failure(StudyFailure.notFound);
    }
    final events = _eventsFor(snapshot, taskId).toList()
      ..sort(compareStudyEvents);
    if (projectTask(events).progress != TaskProgress.completed) {
      return const Failure(StudyFailure.notCompleted);
    }
    final corrected = correctedEventIds(events);
    final completion = events.lastWhere(
      (event) =>
          event.type == StudyEventType.taskCompleted &&
          !corrected.contains(event.id),
    );
    final event = StudyEvent(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      taskId: taskId,
      type: StudyEventType.taskReopened,
      occurredAt: clock.now(),
      durationMinutes: null,
      note: null,
      deviceId: deviceId,
      correctsEventId: completion.id,
    );
    await repository.appendStudyEvent(event);
    return Success(event);
  }

  Future<Result<StudyEvent, StudyFailure>> recordDuration({
    required String taskId,
    required int minutes,
    String? note,
  }) async {
    if (_visibleTask(repository.read(), taskId) == null) {
      return const Failure(StudyFailure.notFound);
    }
    if (minutes < 0) {
      return const Failure(StudyFailure.negativeNumber);
    }
    final event = StudyEvent(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      taskId: taskId,
      type: StudyEventType.manualDurationRecorded,
      occurredAt: clock.now(),
      durationMinutes: minutes,
      note: note,
      deviceId: deviceId,
      correctsEventId: null,
    );
    await repository.appendStudyEvent(event);
    return Success(event);
  }

  Future<Result<Flashcard, StudyFailure>> createCard({
    required String front,
    required String back,
    String? goalId,
    List<String> tags = const [],
  }) async {
    final question = front.trim();
    final answer = back.trim();
    if (question.isEmpty || answer.isEmpty) {
      return const Failure(StudyFailure.emptyCard);
    }
    if (goalId != null && _visibleGoal(repository.read(), goalId) == null) {
      return const Failure(StudyFailure.notFound);
    }
    final card = Flashcard(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      goalId: goalId,
      front: question,
      back: answer,
      tags: tags,
      archived: false,
      audit: _freshAudit(),
    );
    await repository.saveCard(card);
    return Success(card);
  }

  Future<Result<ReviewEvent, StudyFailure>> reviewCard({
    required String cardId,
    required ReviewRating rating,
  }) async {
    final card = repository.read().cards.firstWhereOrNull(
      (item) => item.id == cardId && !item.isDeleted,
    );
    if (card == null) {
      return const Failure(StudyFailure.notFound);
    }
    final event = ReviewEvent(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      cardId: cardId,
      rating: rating,
      reviewedAt: clock.now(),
      algorithmVersion: reviewAlgorithmVersion,
      deviceId: deviceId,
    );
    await repository.appendReviewEvent(event);
    return Success(event);
  }

  Future<Result<ReminderRule, StudyFailure>> createReminder({
    String? taskId,
    String? goalId,
    required LocalTime timeOfDay,
    required ReminderRepeat repeat,
    List<int> daysOfWeek = const [],
    LocalDate? onDate,
    String? timezone,
  }) async {
    final snapshot = repository.read();
    if (taskId != null && _visibleTask(snapshot, taskId) == null) {
      return const Failure(StudyFailure.notFound);
    }
    if (goalId != null && _visibleGoal(snapshot, goalId) == null) {
      return const Failure(StudyFailure.notFound);
    }
    final zoneName = timezone ?? zone.id;
    final zoneCheck = ZoneId.parse(zoneName);
    if (zoneCheck case Failure()) {
      return const Failure(StudyFailure.invalidTimezone);
    }
    final created = ReminderRule.create(
      id: ids.next(),
      schemaVersion: supportedSchemaVersion,
      taskId: taskId,
      goalId: goalId,
      timeOfDay: timeOfDay,
      repeat: repeat,
      daysOfWeek: daysOfWeek,
      onDate: onDate,
      timezone: zoneName,
      enabled: true,
      audit: _freshAudit(),
    );
    if (created case Failure()) {
      return const Failure(StudyFailure.invalidSchedule);
    }
    final rule = (created as Success<ReminderRule, String>).value;
    await repository.saveRule(rule);
    return Success(rule);
  }

  Future<Result<void, StudyFailure>> clearLocalData({
    required bool confirmed,
  }) async {
    if (!confirmed) {
      return const Failure(StudyFailure.confirmationRequired);
    }
    await repository.clear();
    return const Success(null);
  }

  Future<Result<RestorePreview, StudyFailure>> inspectBackup(
    Uint8List bytes,
  ) async {
    final preview = backups.inspect(bytes);
    if (preview is Failure<RestorePreview, String>) {
      return const Failure(StudyFailure.invalidBackup);
    }
    return Success((preview as Success<RestorePreview, String>).value);
  }

  Future<Result<void, StudyFailure>> restoreBackup({
    required Uint8List bytes,
    required bool confirmed,
    required void Function(Uint8List currentBackup) saveCurrent,
  }) async {
    if (!confirmed) {
      return const Failure(StudyFailure.confirmationRequired);
    }
    final decoded = backups.decodeSnapshot(bytes);
    if (decoded is Failure<StudySnapshot, String>) {
      return const Failure(StudyFailure.invalidBackup);
    }
    saveCurrent(
      backups.export(
        snapshot: repository.read(),
        createdAt: clock.now(),
        deviceId: deviceId,
      ),
    );
    await repository.replaceAll(
      (decoded as Success<StudySnapshot, String>).value,
    );
    return const Success(null);
  }

  Future<Result<LearningGoal, StudyFailure>> _updateGoal(
    String id,
    LearningGoal Function(LearningGoal goal) change,
  ) async {
    final existing = repository.read().goals.firstWhereOrNull(
      (goal) => goal.id == id,
    );
    if (existing == null) {
      return const Failure(StudyFailure.notFound);
    }
    if (existing.isDeleted) {
      return const Failure(StudyFailure.deleted);
    }
    final changed = change(existing);
    final updated = changed.copyWith(
      audit: existing.audit.revised(
        updatedAt: clock.now(),
        deviceId: deviceId,
        deletedAt: changed.audit.deletedAt,
      ),
    );
    await repository.saveGoal(updated);
    return Success(updated);
  }

  Audit _freshAudit() {
    final now = clock.now();
    return Audit(
      createdAt: now,
      updatedAt: now,
      createdByDeviceId: deviceId,
      updatedByDeviceId: deviceId,
      deletedAt: null,
    );
  }

  LearningGoal? _visibleGoal(StudySnapshot snapshot, String id) {
    return snapshot.goals.firstWhereOrNull(
      (goal) => goal.id == id && !goal.isDeleted,
    );
  }

  StudyTask? _visibleTask(StudySnapshot snapshot, String id) {
    return snapshot.tasks.firstWhereOrNull(
      (task) => task.id == id && !task.isDeleted,
    );
  }

  Iterable<StudyEvent> _eventsFor(StudySnapshot snapshot, String taskId) {
    return snapshot.studyEvents.where((event) => event.taskId == taskId);
  }
}
