import 'package:meta/meta.dart';
import 'package:studyflow/core/result/result.dart';

/// A calendar date with no time and no timezone, encoded as `YYYY-MM-DD`.
@immutable
final class LocalDate implements Comparable<LocalDate> {
  const LocalDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static Result<LocalDate, String> parse(String text) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (match == null) {
      return Failure('日期格式必须是 YYYY-MM-DD：$text');
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final resolved = DateTime.utc(year, month, day);
    if (resolved.year != year ||
        resolved.month != month ||
        resolved.day != day) {
      return Failure('不存在的日期：$text');
    }
    return Success(LocalDate(year, month, day));
  }

  LocalDate addDays(int days) {
    final shifted = DateTime.utc(year, month, day + days);
    return LocalDate(shifted.year, shifted.month, shifted.day);
  }

  String toJson() {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${year.toString().padLeft(4, '0')}-${two(month)}-${two(day)}';
  }

  @override
  int compareTo(LocalDate other) {
    final yearCompare = year.compareTo(other.year);
    if (yearCompare != 0) {
      return yearCompare;
    }
    final monthCompare = month.compareTo(other.month);
    if (monthCompare != 0) {
      return monthCompare;
    }
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) {
    return other is LocalDate &&
        year == other.year &&
        month == other.month &&
        day == other.day;
  }

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toJson();
}
