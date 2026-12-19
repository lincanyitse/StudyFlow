import 'package:meta/meta.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/domain/common/audit.dart';

@immutable
final class Flashcard {
  const Flashcard({
    required this.id,
    required this.schemaVersion,
    required this.goalId,
    required this.front,
    required this.back,
    required this.tags,
    required this.archived,
    required this.audit,
  });

  final String id;
  final int schemaVersion;
  final String? goalId;
  final String front;
  final String back;
  final List<String> tags;
  final bool archived;
  final Audit audit;

  DateTime get updatedAt => audit.updatedAt;

  String get updatedByDeviceId => audit.updatedByDeviceId;

  bool get isDeleted => audit.isDeleted;

  static Result<Flashcard, String> decode(Object? json) {
    return JsonObject.parse(json, {
      'id',
      'schemaVersion',
      'goalId',
      'front',
      'back',
      'tags',
      'archived',
      ...auditKeys,
    }).flatMap(_build);
  }

  static Result<Flashcard, String> _build(JsonObject json) {
    final schema = readSchema(json);
    if (schema case Failure(:final error)) {
      return Failure(error);
    }
    final id = json.string('id');
    if (id case Failure(:final error)) {
      return Failure(error);
    }
    final front = json.string('front');
    if (front case Failure(:final error)) {
      return Failure(error);
    }
    final back = json.string('back');
    if (back case Failure(:final error)) {
      return Failure(error);
    }
    final frontText = (front as Success<String, String>).value.trim();
    final backText = (back as Success<String, String>).value.trim();
    if (frontText.isEmpty || backText.isEmpty) {
      return const Failure('卡片的问题和答案都不能为空');
    }
    final tags = json.stringList('tags');
    if (tags case Failure(:final error)) {
      return Failure(error);
    }
    final archived = json.optionalBoolean('archived');
    if (archived case Failure(:final error)) {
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
    return Success(
      Flashcard(
        id: (id as Success<String, String>).value,
        schemaVersion: (schema as Success<int, String>).value,
        goalId: (goalId as Success<String?, String>).value,
        front: frontText,
        back: backText,
        tags: List.unmodifiable((tags as Success<List<String>, String>).value),
        archived: (archived as Success<bool?, String>).value ?? false,
        audit: (audit as Success<Audit, String>).value,
      ),
    );
  }

  Flashcard copyWith({
    String? goalId,
    String? front,
    String? back,
    List<String>? tags,
    bool? archived,
    Audit? audit,
  }) {
    return Flashcard(
      id: id,
      schemaVersion: schemaVersion,
      goalId: goalId ?? this.goalId,
      front: front ?? this.front,
      back: back ?? this.back,
      tags: tags ?? this.tags,
      archived: archived ?? this.archived,
      audit: audit ?? this.audit,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'schemaVersion': schemaVersion,
      'goalId': goalId,
      'front': front,
      'back': back,
      'tags': tags,
      'archived': archived,
      ...audit.toJson(),
    };
  }
}
