import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/common/json_fields.dart';

enum TaskPriority {
  low('low'),
  normal('normal'),
  high('high');

  const TaskPriority(this.wire);

  final String wire;

  static Result<TaskPriority, String> parse(String text) {
    final priority = values.firstWhereOrNull(
      (priority) => priority.wire == text,
    );
    return priority == null ? Failure('未知的优先级：$text') : Success(priority);
  }
}

@immutable
final class StudyTask {
  const StudyTask({
    required this.id,
    required this.schemaVersion,
    required this.goalId,
    required this.title,
    required this.plannedDate,
    required this.estimatedMinutes,
    required this.priority,
    required this.reminderRuleId,
    required this.audit,
  });

  final String id;
  final int schemaVersion;
  final String? goalId;
  final String title;
  final LocalDate plannedDate;
  final int? estimatedMinutes;
  final TaskPriority priority;
  final String? reminderRuleId;
  final Audit audit;

  DateTime get updatedAt => audit.updatedAt;

  String get updatedByDeviceId => audit.updatedByDeviceId;

  bool get isDeleted => audit.isDeleted;

  static Result<StudyTask, String> decode(Object? json) {
    return JsonObject.parse(json, {
      'id',
      'schemaVersion',
      'goalId',
      'title',
      'plannedDate',
      'estimatedMinutes',
      'priority',
      'status',
      'reminderRuleId',
      ...auditKeys,
    }).flatMap(_build);
  }

  static Result<StudyTask, String> _build(JsonObject json) {
    final schema = readSchema(json);
    if (schema case Failure(:final error)) {
      return Failure(error);
    }
    final id = json.string('id');
    if (id case Failure(:final error)) {
      return Failure(error);
    }
    final title = nonEmptyTitle(json.string('title'), '任务标题');
    if (title case Failure(:final error)) {
      return Failure(error);
    }
    final planned = requiredLocalDate(json, 'plannedDate');
    if (planned case Failure(:final error)) {
      return Failure(error);
    }
    final minutes = json.optionalInteger('estimatedMinutes');
    if (minutes case Failure(:final error)) {
      return Failure(error);
    }
    final estimated = (minutes as Success<int?, String>).value;
    if (estimated != null && estimated < 0) {
      return const Failure('预计时长不能为负');
    }
    final priorityText = json.optionalString('priority');
    if (priorityText case Failure(:final error)) {
      return Failure(error);
    }
    final priority = TaskPriority.parse(
      (priorityText as Success<String?, String>).value ?? 'normal',
    );
    if (priority case Failure(:final error)) {
      return Failure(error);
    }
    final goalId = json.optionalString('goalId');
    if (goalId case Failure(:final error)) {
      return Failure(error);
    }
    final reminder = json.optionalString('reminderRuleId');
    if (reminder case Failure(:final error)) {
      return Failure(error);
    }
    final audit = readAudit(json);
    if (audit case Failure(:final error)) {
      return Failure(error);
    }
    return Success(
      StudyTask(
        id: (id as Success<String, String>).value,
        schemaVersion: (schema as Success<int, String>).value,
        goalId: (goalId as Success<String?, String>).value,
        title: (title as Success<String, String>).value,
        plannedDate: (planned as Success<LocalDate, String>).value,
        estimatedMinutes: estimated,
        priority: (priority as Success<TaskPriority, String>).value,
        reminderRuleId: (reminder as Success<String?, String>).value,
        audit: (audit as Success<Audit, String>).value,
      ),
    );
  }

  StudyTask copyWith({
    String? goalId,
    bool clearGoalId = false,
    String? title,
    LocalDate? plannedDate,
    int? estimatedMinutes,
    bool clearEstimatedMinutes = false,
    TaskPriority? priority,
    String? reminderRuleId,
    bool clearReminderRuleId = false,
    Audit? audit,
  }) {
    return StudyTask(
      id: id,
      schemaVersion: schemaVersion,
      goalId: clearGoalId ? null : goalId ?? this.goalId,
      title: title ?? this.title,
      plannedDate: plannedDate ?? this.plannedDate,
      estimatedMinutes: clearEstimatedMinutes
          ? null
          : estimatedMinutes ?? this.estimatedMinutes,
      priority: priority ?? this.priority,
      reminderRuleId: clearReminderRuleId
          ? null
          : reminderRuleId ?? this.reminderRuleId,
      audit: audit ?? this.audit,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'schemaVersion': schemaVersion,
      'goalId': goalId,
      'title': title,
      'plannedDate': plannedDate.toJson(),
      'estimatedMinutes': estimatedMinutes,
      'priority': priority.wire,
      'reminderRuleId': reminderRuleId,
      ...audit.toJson(),
    };
  }
}
