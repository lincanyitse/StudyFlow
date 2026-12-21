import 'package:studyflow/application/use_cases/study_actions.dart';
import 'package:studyflow/application/use_cases/study_failure.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/domain/plans/plan_import.dart';
import 'package:studyflow/domain/goals/learning_goal.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';
import 'package:studyflow/domain/tasks/study_task.dart';

final class PlanImportResult {
  const PlanImportResult({
    required this.goalId,
    required this.createdTasks,
    required this.createdReminders,
  });

  final String goalId;
  final int createdTasks;
  final int createdReminders;
}

/// Writes a validated [PlanImportDraft] through [StudyActions] so audit,
/// validation, and reminder coordination stay identical to manual entry.
final class PlanImporter {
  const PlanImporter({required this.actions});

  final StudyActions actions;

  Future<Result<PlanImportResult, StudyFailure>> importPlan({
    required PlanImportDraft draft,
    required LocalDate startDate,
    required PlanReminderMode reminderMode,
    LocalTime? uniformReminderTime,
  }) async {
    final goalResult = await actions.createGoal(
      title: draft.title,
      description: draft.description,
      startDate: startDate,
      weeklyTargetMinutes: draft.weeklyTargetMinutes,
    );
    if (goalResult case Failure(:final error)) {
      return Failure(error);
    }
    final goal = (goalResult as Success<LearningGoal, StudyFailure>).value;

    var createdTasks = 0;
    var createdReminders = 0;
    for (final task in draft.tasks) {
      final plannedDate = draft.plannedDateFor(task, startDate);
      final taskResult = await actions.createTask(
        title: task.title,
        goalId: goal.id,
        plannedDate: plannedDate,
        estimatedMinutes: task.estimatedMinutes,
        priority: task.priority,
      );
      if (taskResult case Failure(:final error)) {
        return Failure(error);
      }
      createdTasks += 1;
      final createdTask =
          (taskResult as Success<StudyTask, StudyFailure>).value;

      final reminderTime = draft.reminderTimeFor(
        task,
        mode: reminderMode,
        uniformTime: uniformReminderTime,
      );
      if (reminderTime == null) {
        continue;
      }
      final reminderResult = await actions.setTaskReminder(
        taskId: createdTask.id,
        timeOfDay: reminderTime,
        repeat: ReminderRepeat.once,
        onDate: plannedDate,
      );
      if (reminderResult case Failure(:final error)) {
        return Failure(error);
      }
      createdReminders += 1;
    }

    return Success(
      PlanImportResult(
        goalId: goal.id,
        createdTasks: createdTasks,
        createdReminders: createdReminders,
      ),
    );
  }
}
