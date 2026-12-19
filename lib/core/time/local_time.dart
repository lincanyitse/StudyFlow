import 'package:meta/meta.dart';
import 'package:studyflow/core/result/result.dart';

/// A wall-clock time with no date and no timezone.
@immutable
final class LocalTime implements Comparable<LocalTime> {
  const LocalTime(this.hour, this.minute, [this.second = 0]);

  final int hour;
  final int minute;
  final int second;

  static Result<LocalTime, String> parse(String text) {
    final match = RegExp(r'^(\d{2}):(\d{2})(?::(\d{2}))?$').firstMatch(text);
    if (match == null) {
      return Failure('时间格式必须是 HH:mm 或 HH:mm:ss：$text');
    }
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final second = int.parse(match.group(3) ?? '0');
    if (hour > 23 || minute > 59 || second > 59) {
      return Failure('不存在的时间：$text');
    }
    return Success(LocalTime(hour, minute, second));
  }

  String toJson() {
    String two(int value) => value.toString().padLeft(2, '0');
    if (second == 0) {
      return '${two(hour)}:${two(minute)}';
    }
    return '${two(hour)}:${two(minute)}:${two(second)}';
  }

  @override
  int compareTo(LocalTime other) {
    final hourCompare = hour.compareTo(other.hour);
    if (hourCompare != 0) {
      return hourCompare;
    }
    final minuteCompare = minute.compareTo(other.minute);
    if (minuteCompare != 0) {
      return minuteCompare;
    }
    return second.compareTo(other.second);
  }

  @override
  bool operator ==(Object other) {
    return other is LocalTime &&
        hour == other.hour &&
        minute == other.minute &&
        second == other.second;
  }

  @override
  int get hashCode => Object.hash(hour, minute, second);

  @override
  String toString() => toJson();
}
