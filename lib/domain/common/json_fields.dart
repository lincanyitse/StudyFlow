import 'package:studyflow/core/json/strict_json.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/core/time/utc_instant.dart';

Result<LocalDate?, String> optionalLocalDate(JsonObject json, String key) {
  return json
      .optionalString(key)
      .flatMap(
        (text) => text == null
            ? const Success(null)
            : LocalDate.parse(text).map((value) => value),
      );
}

Result<LocalDate, String> requiredLocalDate(JsonObject json, String key) {
  return json.string(key).flatMap(LocalDate.parse);
}

Result<LocalTime, String> requiredLocalTime(JsonObject json, String key) {
  return json.string(key).flatMap(LocalTime.parse);
}

Result<DateTime, String> requiredInstant(JsonObject json, String key) {
  return json.string(key).flatMap(UtcInstant.parse);
}

Result<String, String> nonEmptyTitle(
  Result<String, String> result,
  String label,
) {
  return result.flatMap((text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? Failure('$label不能为空') : Success(trimmed);
  });
}
