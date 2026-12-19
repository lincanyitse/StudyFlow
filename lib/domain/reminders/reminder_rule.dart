import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/common/json_fields.dart';

enum ReminderRepeat {
  once('once'),
  daily('daily'),
  weekly('weekly');

  const ReminderRepeat(this.wire);

  final String wire;

  static Result<ReminderRepeat, String> parse(String text) {
    final repeat = values.firstWhereOrNull((repeat) => repeat.wire == text);
    return repeat == null ? Failure('未知的重复规则：$text') : Success(repeat);
  }
}

@immutable
final class ReminderRule {
  const ReminderRule({
    required this.id,
    required this.schemaVersion,
    required this.taskId,
    required this.goalId,
    required this.timeOfDay,
    required this.repeat,
    required this.daysOfWeek,
    required this.onDate,
    required this.timezone,
    required this.enabled,
    required this.audit,
  });

  final String id;
  final int schemaVersion;
  final String? taskId;
  final String? goalId;
  final LocalTime timeOfDay;
  final ReminderRepeat repeat;
  final List<int> daysOfWeek;
  final LocalDate? onDate;
  final String timezone;
  final bool enabled;
  final Audit audit;

  DateTime get updatedAt => audit.updatedAt;

  String get updatedByDeviceId => audit.updatedByDeviceId;

  bool get isDeleted => audit.isDeleted;

  static Result<ReminderRule, String> decode(Object? json) {
    return JsonObject.parse(json, {
      'id',
      'schemaVersion',
      'taskId',
      'goalId',
      'timeOfDay',
      'repeat',
      'daysOfWeek',
      'onDate',
      'timezone',
      'enabled',
      ...auditKeys,
    }).flatMap(_build);
  }

  static Result<ReminderRule, String> _build(JsonObject json) {
    final schema = readSchema(json);
    if (schema case Failure(:final error)) {
      return Failure(error);
    }
    final id = json.string('id');
    if (id case Failure(:final error)) {
      return Failure(error);
    }
    final time = requiredLocalTime(json, 'timeOfDay');
    if (time case Failure(:final error)) {
      return Failure(error);
    }
    final repeatText = json.string('repeat');
    if (repeatText case Failure(:final error)) {
      return Failure(error);
    }
    final repeat = ReminderRepeat.parse(
      (repeatText as Success<String, String>).value,
    );
    if (repeat case Failure(:final error)) {
      return Failure(error);
    }
    final days = json.integerList('daysOfWeek');
    if (days case Failure(:final error)) {
      return Failure(error);
    }
    final onDate = optionalLocalDate(json, 'onDate');
    if (onDate case Failure(:final error)) {
      return Failure(error);
    }
    final timezone = json.string('timezone');
    if (timezone case Failure(:final error)) {
      return Failure(error);
    }
    final enabled = json.boolean('enabled');
    if (enabled case Failure(:final error)) {
      return Failure(error);
    }
    final taskId = json.optionalString('taskId');
    if (taskId case Failure(:final error)) {
      return Failure(error);
    }
    final goalId = json.optionalString('goalId');
    if (goalId case Failure(:final error)) {
      return Failure(error);
    }
    final audit = readAudit(json);
    if (audit case Failure(:final error)) {
      return Failure(error);
    }
    return create(
      id: (id as Success<String, String>).value,
      schemaVersion: (schema as Success<int, String>).value,
      taskId: (taskId as Success<String?, String>).value,
      goalId: (goalId as Success<String?, String>).value,
      timeOfDay: (time as Success<LocalTime, String>).value,
      repeat: (repeat as Success<ReminderRepeat, String>).value,
      daysOfWeek: (days as Success<List<int>, String>).value,
      onDate: (onDate as Success<LocalDate?, String>).value,
      timezone: (timezone as Success<String, String>).value,
      enabled: (enabled as Success<bool, String>).value,
      audit: (audit as Success<Audit, String>).value,
    );
  }

  static Result<ReminderRule, String> create({
    required String id,
    required int schemaVersion,
    required String? taskId,
    required String? goalId,
    required LocalTime timeOfDay,
    required ReminderRepeat repeat,
    required List<int> daysOfWeek,
    required LocalDate? onDate,
    required String timezone,
    required bool enabled,
    required Audit audit,
  }) {
    return ZoneId.parse(timezone).flatMap((_) {
      final sortedDays = [...daysOfWeek]..sort();
      final scheduleError = _validateSchedule(repeat, sortedDays, onDate);
      if (scheduleError != null) {
        return Failure(scheduleError);
      }
      return Success(
        ReminderRule(
          id: id,
          schemaVersion: schemaVersion,
          taskId: taskId,
          goalId: goalId,
          timeOfDay: timeOfDay,
          repeat: repeat,
          daysOfWeek: List.unmodifiable(sortedDays),
          onDate: onDate,
          timezone: timezone,
          enabled: enabled,
          audit: audit,
        ),
      );
    });
  }

  ReminderRule copyWith({
    String? taskId,
    String? goalId,
    LocalTime? timeOfDay,
    ReminderRepeat? repeat,
    List<int>? daysOfWeek,
    LocalDate? onDate,
    String? timezone,
    bool? enabled,
    Audit? audit,
  }) {
    return ReminderRule(
      id: id,
      schemaVersion: schemaVersion,
      taskId: taskId ?? this.taskId,
      goalId: goalId ?? this.goalId,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      repeat: repeat ?? this.repeat,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      onDate: onDate ?? this.onDate,
      timezone: timezone ?? this.timezone,
      enabled: enabled ?? this.enabled,
      audit: audit ?? this.audit,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'schemaVersion': schemaVersion,
      'taskId': taskId,
      'goalId': goalId,
      'timeOfDay': timeOfDay.toJson(),
      'repeat': repeat.wire,
      'daysOfWeek': daysOfWeek,
      'onDate': onDate?.toJson(),
      'timezone': timezone,
      'enabled': enabled,
      ...audit.toJson(),
    };
  }
}

String? _validateSchedule(
  ReminderRepeat repeat,
  List<int> days,
  LocalDate? onDate,
) {
  if (days.toSet().length != days.length ||
      days.any((day) => day < 1 || day > 7)) {
    return '星期必须是 1 到 7 且不能重复';
  }
  return switch (repeat) {
    ReminderRepeat.once =>
      onDate == null || days.isNotEmpty ? '单次提醒需要日期，且不能设置星期' : null,
    ReminderRepeat.daily =>
      onDate != null || days.isNotEmpty ? '每日提醒不设置日期和星期' : null,
    ReminderRepeat.weekly =>
      days.isEmpty || onDate != null ? '每周提醒需要至少一个星期，且不能设置单次日期' : null,
  };
}
