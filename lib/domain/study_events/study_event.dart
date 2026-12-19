import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/utc_instant.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/common/json_fields.dart';

enum StudyEventType {
  studyStarted('study_started', countsMinutes: false),
  studyCompleted('study_completed', countsMinutes: true),
  taskCompleted('task_completed', countsMinutes: true),
  taskReopened('task_reopened', countsMinutes: false),
  manualDurationRecorded('manual_duration_recorded', countsMinutes: true);

  const StudyEventType(this.wire, {required this.countsMinutes});

  final String wire;
  final bool countsMinutes;

  static Result<StudyEventType, String> parse(String text) {
    final type = values.firstWhereOrNull((type) => type.wire == text);
    return type == null ? Failure('未知的学习事件：$text') : Success(type);
  }
}

@immutable
final class StudyEvent {
  const StudyEvent({
    required this.id,
    required this.schemaVersion,
    required this.taskId,
    required this.type,
    required this.occurredAt,
    required this.durationMinutes,
    required this.note,
    required this.deviceId,
    required this.correctsEventId,
  });

  final String id;
  final int schemaVersion;
  final String taskId;
  final StudyEventType type;
  final DateTime occurredAt;
  final int? durationMinutes;
  final String? note;
  final String deviceId;
  final String? correctsEventId;

  static Result<StudyEvent, String> decode(Object? json) {
    return JsonObject.parse(json, {
      'id',
      'schemaVersion',
      'taskId',
      'type',
      'occurredAt',
      'durationMinutes',
      'note',
      'deviceId',
      'correctsEventId',
    }).flatMap(_build);
  }

  static Result<StudyEvent, String> _build(JsonObject json) {
    final schema = readSchema(json);
    if (schema case Failure(:final error)) {
      return Failure(error);
    }
    final id = json.string('id');
    if (id case Failure(:final error)) {
      return Failure(error);
    }
    final taskId = json.string('taskId');
    if (taskId case Failure(:final error)) {
      return Failure(error);
    }
    final typeText = json.string('type');
    if (typeText case Failure(:final error)) {
      return Failure(error);
    }
    final type = StudyEventType.parse(
      (typeText as Success<String, String>).value,
    );
    if (type case Failure(:final error)) {
      return Failure(error);
    }
    final occurred = requiredInstant(json, 'occurredAt');
    if (occurred case Failure(:final error)) {
      return Failure(error);
    }
    final duration = json.optionalInteger('durationMinutes');
    if (duration case Failure(:final error)) {
      return Failure(error);
    }
    final minutes = (duration as Success<int?, String>).value;
    if (minutes != null && minutes < 0) {
      return const Failure('学习时长不能为负');
    }
    final note = json.optionalString('note');
    if (note case Failure(:final error)) {
      return Failure(error);
    }
    final deviceId = json.string('deviceId');
    if (deviceId case Failure(:final error)) {
      return Failure(error);
    }
    final corrects = json.optionalString('correctsEventId');
    if (corrects case Failure(:final error)) {
      return Failure(error);
    }
    final eventType = (type as Success<StudyEventType, String>).value;
    final correctsEventId = (corrects as Success<String?, String>).value;
    if (correctsEventId != null && eventType != StudyEventType.taskReopened) {
      return const Failure('只有撤销完成事件可以指向被更正的事件');
    }
    return Success(
      StudyEvent(
        id: (id as Success<String, String>).value,
        schemaVersion: (schema as Success<int, String>).value,
        taskId: (taskId as Success<String, String>).value,
        type: eventType,
        occurredAt: (occurred as Success<DateTime, String>).value,
        durationMinutes: minutes,
        note: (note as Success<String?, String>).value,
        deviceId: (deviceId as Success<String, String>).value,
        correctsEventId: correctsEventId,
      ),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'schemaVersion': schemaVersion,
      'taskId': taskId,
      'type': type.wire,
      'occurredAt': UtcInstant.format(occurredAt),
      'durationMinutes': durationMinutes,
      'note': note,
      'deviceId': deviceId,
      'correctsEventId': correctsEventId,
    };
  }
}

int compareStudyEvents(StudyEvent left, StudyEvent right) {
  final time = left.occurredAt.compareTo(right.occurredAt);
  if (time != 0) {
    return time;
  }
  return left.id.compareTo(right.id);
}
