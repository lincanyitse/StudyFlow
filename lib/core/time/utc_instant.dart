import 'package:studyflow/core/result/result.dart';

/// UTC instants are stored as [DateTime] with `isUtc` true.
/// JSON uses ISO-8601 with milliseconds and a trailing `Z`.
abstract final class UtcInstant {
  static String format(DateTime instant) {
    final utc = instant.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    String three(int value) => value.toString().padLeft(3, '0');
    final year = utc.year.toString().padLeft(4, '0');
    return '$year-${two(utc.month)}-${two(utc.day)}'
        'T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}'
        '.${three(utc.millisecond)}Z';
  }

  static Result<DateTime, String> parse(String text) {
    final match = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,3}))?Z$',
    ).firstMatch(text);
    if (match == null) {
      return Failure('时间必须是 UTC ISO-8601：$text');
    }
    final fraction = match.group(7);
    final millis = fraction == null ? 0 : int.parse(fraction.padRight(3, '0'));
    final parsed = DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
      int.parse(match.group(6)!),
      millis,
    );
    if (parsed.month != int.parse(match.group(2)!) ||
        parsed.day != int.parse(match.group(3)!)) {
      return Failure('不存在的时间：$text');
    }
    return Success(parsed);
  }
}
