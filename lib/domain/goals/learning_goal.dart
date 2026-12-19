import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/common/json_fields.dart';

enum GoalStatus {
  active('active'),
  archived('archived');

  const GoalStatus(this.wire);

  final String wire;

  static Result<GoalStatus, String> parse(String text) {
    final status = values.firstWhereOrNull((status) => status.wire == text);
    return status == null ? Failure('未知的目标状态：$text') : Success(status);
  }
}

@immutable
final class LearningGoal {
  const LearningGoal({
    required this.id,
    required this.schemaVersion,
    required this.title,
    required this.description,
    required this.status,
    required this.startDate,
    required this.targetDate,
    required this.weeklyTargetMinutes,
    required this.colorKey,
    required this.audit,
  });

  final String id;
  final int schemaVersion;
  final String title;
  final String description;
  final GoalStatus status;
  final LocalDate? startDate;
  final LocalDate? targetDate;
  final int? weeklyTargetMinutes;
  final String? colorKey;
  final Audit audit;

  DateTime get updatedAt => audit.updatedAt;

  String get updatedByDeviceId => audit.updatedByDeviceId;

  bool get isDeleted => audit.isDeleted;

  static Result<LearningGoal, String> decode(Object? json) {
    return JsonObject.parse(json, {
      'id',
      'schemaVersion',
      'title',
      'description',
      'status',
      'startDate',
      'targetDate',
      'weeklyTargetMinutes',
      'colorKey',
      ...auditKeys,
    }).flatMap(_build);
  }

  static Result<LearningGoal, String> _build(JsonObject json) {
    final schema = readSchema(json);
    if (schema case Failure(:final error)) {
      return Failure(error);
    }
    final id = json.string('id');
    if (id case Failure(:final error)) {
      return Failure(error);
    }
    final title = nonEmptyTitle(json.string('title'), '目标名称');
    if (title case Failure(:final error)) {
      return Failure(error);
    }
    final description = json.optionalString('description');
    if (description case Failure(:final error)) {
      return Failure(error);
    }
    final statusText = json.optionalString('status');
    if (statusText case Failure(:final error)) {
      return Failure(error);
    }
    final status = GoalStatus.parse(
      (statusText as Success<String?, String>).value ?? 'active',
    );
    if (status case Failure(:final error)) {
      return Failure(error);
    }
    final start = optionalLocalDate(json, 'startDate');
    if (start case Failure(:final error)) {
      return Failure(error);
    }
    final target = optionalLocalDate(json, 'targetDate');
    if (target case Failure(:final error)) {
      return Failure(error);
    }
    final minutes = json.optionalInteger('weeklyTargetMinutes');
    if (minutes case Failure(:final error)) {
      return Failure(error);
    }
    final weekly = (minutes as Success<int?, String>).value;
    if (weekly != null && weekly < 0) {
      return const Failure('每周目标分钟数不能为负');
    }
    final color = json.optionalString('colorKey');
    if (color case Failure(:final error)) {
      return Failure(error);
    }
    final audit = readAudit(json);
    if (audit case Failure(:final error)) {
      return Failure(error);
    }
    return Success(
      LearningGoal(
        id: (id as Success<String, String>).value,
        schemaVersion: (schema as Success<int, String>).value,
        title: (title as Success<String, String>).value,
        description: (description as Success<String?, String>).value ?? '',
        status: (status as Success<GoalStatus, String>).value,
        startDate: (start as Success<LocalDate?, String>).value,
        targetDate: (target as Success<LocalDate?, String>).value,
        weeklyTargetMinutes: weekly,
        colorKey: (color as Success<String?, String>).value,
        audit: (audit as Success<Audit, String>).value,
      ),
    );
  }

  LearningGoal copyWith({
    String? title,
    String? description,
    GoalStatus? status,
    LocalDate? startDate,
    LocalDate? targetDate,
    int? weeklyTargetMinutes,
    String? colorKey,
    Audit? audit,
  }) {
    return LearningGoal(
      id: id,
      schemaVersion: schemaVersion,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      startDate: startDate ?? this.startDate,
      targetDate: targetDate ?? this.targetDate,
      weeklyTargetMinutes: weeklyTargetMinutes ?? this.weeklyTargetMinutes,
      colorKey: colorKey ?? this.colorKey,
      audit: audit ?? this.audit,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'schemaVersion': schemaVersion,
      'title': title,
      'description': description,
      'status': status.wire,
      'startDate': startDate?.toJson(),
      'targetDate': targetDate?.toJson(),
      'weeklyTargetMinutes': weeklyTargetMinutes,
      'colorKey': colorKey,
      ...audit.toJson(),
    };
  }
}
