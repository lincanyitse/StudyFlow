import 'dart:async';

import 'package:studyflow/application/services/in_process_reminder_scheduler.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

/// Keeps the device-local schedule in sync with snapshot reminder rules and
/// the device reminder switch.
final class ReminderCoordinator {
  ReminderCoordinator({
    required ReminderScheduler scheduler,
    required StudyRepository repository,
    required Clock clock,
    required bool enabled,
    ReminderExpander expander = const ReminderExpander(),
  }) : this._(scheduler, repository, clock, enabled, expander);

  ReminderCoordinator._(
    this._scheduler,
    this._repository,
    this._clock,
    bool enabled,
    this._expander,
  ) : _enabled = enabled {
    _subscription = _repository.watch().listen((_) => _reschedule());
    _reschedule();
  }

  final ReminderScheduler _scheduler;
  final StudyRepository _repository;
  final Clock _clock;
  final ReminderExpander _expander;
  late final StreamSubscription<StudySnapshot> _subscription;
  bool _enabled;
  var _disposed = false;

  bool get enabled => _enabled;

  Stream<ReminderOccurrence> get fires => _scheduler.fires;

  List<ReminderOccurrence> upcoming({int limit = 5}) {
    if (!_enabled) {
      return const [];
    }
    final rules = _activeRules(_repository.read());
    final occurrences = _expander.expand(rules: rules, from: _clock.now());
    return occurrences.take(limit).toList();
  }

  void setEnabled(bool enabled) {
    if (_enabled == enabled || _disposed) {
      return;
    }
    _enabled = enabled;
    _reschedule();
  }

  Future<void> refresh() => _reschedule();

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _subscription.cancel();
    await _scheduler.dispose();
  }

  List<ReminderRule> _activeRules(StudySnapshot snapshot) {
    final tasksById = {for (final task in snapshot.tasks) task.id: task};
    final eventsByTask = <String, List<StudyEvent>>{};
    for (final event in snapshot.studyEvents) {
      eventsByTask.putIfAbsent(event.taskId, () => []).add(event);
    }
    return [
      for (final rule in snapshot.reminderRules)
        if (_isActionable(rule, tasksById, eventsByTask)) rule,
    ];
  }

  bool _isActionable(
    ReminderRule rule,
    Map<String, StudyTask> tasksById,
    Map<String, List<StudyEvent>> eventsByTask,
  ) {
    if (!rule.enabled || rule.isDeleted) {
      return false;
    }
    final taskId = rule.taskId;
    if (taskId == null) {
      return true;
    }
    final task = tasksById[taskId];
    if (task == null || task.isDeleted) {
      return false;
    }
    if (rule.repeat == ReminderRepeat.once &&
        projectTask(eventsByTask[taskId] ?? const []).progress ==
            TaskProgress.completed) {
      return false;
    }
    return true;
  }

  Future<void> _reschedule() async {
    if (_disposed) {
      return;
    }
    if (!_enabled) {
      await _scheduler.rebuildSchedule(const []);
      return;
    }
    await _scheduler.rebuildSchedule(_activeRules(_repository.read()));
  }
}
