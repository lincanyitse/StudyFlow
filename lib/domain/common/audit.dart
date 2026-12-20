import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/utc_instant.dart';

const supportedSchemaVersion = 1;

/// Fields shared by editable documents. Missing timestamps decode as the Unix
/// epoch so the documented fixtures, which omit some of them, still load.
final class Audit {
  const Audit({
    required this.createdAt,
    required this.updatedAt,
    required this.createdByDeviceId,
    required this.updatedByDeviceId,
    required this.deletedAt,
  });

  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdByDeviceId;
  final String updatedByDeviceId;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  Audit revised({
    required DateTime updatedAt,
    required String deviceId,
    DateTime? deletedAt,
  }) {
    final nextUpdatedAt = updatedAt.isAfter(this.updatedAt)
        ? updatedAt
        : this.updatedAt.add(const Duration(microseconds: 1));
    return Audit(
      createdAt: createdAt,
      updatedAt: nextUpdatedAt,
      createdByDeviceId: createdByDeviceId,
      updatedByDeviceId: deviceId,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'createdAt': UtcInstant.format(createdAt),
      'updatedAt': UtcInstant.format(updatedAt),
      'createdByDeviceId': createdByDeviceId,
      'updatedByDeviceId': updatedByDeviceId,
      'deletedAt': deletedAt == null ? null : UtcInstant.format(deletedAt!),
    };
  }
}

Result<int, String> readSchema(JsonObject json) {
  return switch (json.integer('schemaVersion')) {
    Success(:final value) when value == supportedSchemaVersion => Success(
      value,
    ),
    Success(:final value) => Failure('不支持的 schemaVersion：$value'),
    Failure(:final error) => Failure(error),
  };
}

Result<Audit, String> readAudit(JsonObject json) {
  final epoch = DateTime.utc(1970);
  return _optionalInstant(json, 'createdAt').flatMap((createdAt) {
    return _optionalInstant(json, 'updatedAt').flatMap((updatedAt) {
      return _optionalInstant(json, 'deletedAt').flatMap((deletedAt) {
        return json.optionalString('createdByDeviceId').flatMap((createdBy) {
          return json
              .optionalString('updatedByDeviceId')
              .map(
                (updatedBy) => Audit(
                  createdAt: createdAt ?? epoch,
                  updatedAt: updatedAt ?? createdAt ?? epoch,
                  createdByDeviceId: createdBy ?? '',
                  updatedByDeviceId: updatedBy ?? createdBy ?? '',
                  deletedAt: deletedAt,
                ),
              );
        });
      });
    });
  });
}

Result<DateTime?, String> _optionalInstant(JsonObject json, String key) {
  return json
      .optionalString(key)
      .flatMap(
        (text) => text == null
            ? const Success(null)
            : UtcInstant.parse(text).map((value) => value),
      );
}

const auditKeys = {
  'createdAt',
  'updatedAt',
  'createdByDeviceId',
  'updatedByDeviceId',
  'deletedAt',
};
