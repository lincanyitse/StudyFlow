import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/utc_instant.dart';
import 'package:studyflow/domain/common/audit.dart';
import 'package:studyflow/domain/common/json_fields.dart';

enum ReviewRating {
  again('again'),
  hard('hard'),
  good('good'),
  easy('easy');

  const ReviewRating(this.wire);

  final String wire;

  static Result<ReviewRating, String> parse(String text) {
    final rating = values.firstWhereOrNull((rating) => rating.wire == text);
    return rating == null ? Failure('未知的复习结果：$text') : Success(rating);
  }
}

@immutable
final class ReviewEvent {
  const ReviewEvent({
    required this.id,
    required this.schemaVersion,
    required this.cardId,
    required this.rating,
    required this.reviewedAt,
    required this.algorithmVersion,
    required this.deviceId,
  });

  final String id;
  final int schemaVersion;
  final String cardId;
  final ReviewRating rating;
  final DateTime reviewedAt;
  final String algorithmVersion;
  final String deviceId;

  static Result<ReviewEvent, String> decode(Object? json) {
    return JsonObject.parse(json, {
      'id',
      'schemaVersion',
      'cardId',
      'rating',
      'reviewedAt',
      'algorithmVersion',
      'deviceId',
    }).flatMap(_build);
  }

  static Result<ReviewEvent, String> _build(JsonObject json) {
    final schema = readSchema(json);
    if (schema case Failure(:final error)) {
      return Failure(error);
    }
    final id = json.string('id');
    if (id case Failure(:final error)) {
      return Failure(error);
    }
    final cardId = json.string('cardId');
    if (cardId case Failure(:final error)) {
      return Failure(error);
    }
    final ratingText = json.string('rating');
    if (ratingText case Failure(:final error)) {
      return Failure(error);
    }
    final rating = ReviewRating.parse(
      (ratingText as Success<String, String>).value,
    );
    if (rating case Failure(:final error)) {
      return Failure(error);
    }
    final reviewed = requiredInstant(json, 'reviewedAt');
    if (reviewed case Failure(:final error)) {
      return Failure(error);
    }
    final algorithm = json.string('algorithmVersion');
    if (algorithm case Failure(:final error)) {
      return Failure(error);
    }
    final deviceId = json.string('deviceId');
    if (deviceId case Failure(:final error)) {
      return Failure(error);
    }
    return Success(
      ReviewEvent(
        id: (id as Success<String, String>).value,
        schemaVersion: (schema as Success<int, String>).value,
        cardId: (cardId as Success<String, String>).value,
        rating: (rating as Success<ReviewRating, String>).value,
        reviewedAt: (reviewed as Success<DateTime, String>).value,
        algorithmVersion: (algorithm as Success<String, String>).value,
        deviceId: (deviceId as Success<String, String>).value,
      ),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'schemaVersion': schemaVersion,
      'cardId': cardId,
      'rating': rating.wire,
      'reviewedAt': UtcInstant.format(reviewedAt),
      'algorithmVersion': algorithmVersion,
      'deviceId': deviceId,
    };
  }
}

int compareReviewEvents(ReviewEvent left, ReviewEvent right) {
  final time = left.reviewedAt.compareTo(right.reviewedAt);
  if (time != 0) {
    return time;
  }
  return left.id.compareTo(right.id);
}
