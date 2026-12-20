import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// An IANA timezone id. Resolves a civil date and time to one UTC instant.
///
/// A missing civil time, such as a spring-forward gap, moves to the first
/// valid instant after the gap. A repeated civil time, such as a fall-back
/// overlap, uses the earlier instant and therefore fires once.
final class ZoneId {
  ZoneId(this.id) {
    _ensureDatabase();
    location = tz.getLocation(id);
  }

  static Result<ZoneId, String> parse(String id) {
    _ensureDatabase();
    try {
      return Success(ZoneId(id));
    } on Object {
      return Failure('未知的时区：$id');
    }
  }

  static bool _ready = false;

  final String id;
  late final tz.Location location;

  static void _ensureDatabase() {
    if (_ready) {
      return;
    }
    tzdata.initializeTimeZones();
    _ready = true;
  }

  DateTime resolve(LocalDate date, LocalTime time) {
    final wall = DateTime.utc(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
      time.second,
    ).millisecondsSinceEpoch;
    final transitions = location.transitionAt;
    final candidates = <int>[];
    final intervalCount = transitions.isEmpty ? 1 : transitions.length + 1;
    for (var index = 0; index < intervalCount; index++) {
      final start = index == 0 ? tz.minTime : transitions[index - 1];
      final end = transitions.isEmpty || index == transitions.length
          ? tz.maxTime
          : transitions[index];
      final sample = index == 0
          ? (transitions.isEmpty ? 0 : transitions.first - 1)
          : start;
      final offset = location.timeZone(sample).offset.inMilliseconds;
      final utc = wall - offset;
      if (utc >= start && utc < end) {
        candidates.add(utc);
      }
    }
    if (candidates.isNotEmpty) {
      candidates.sort();
      return DateTime.fromMillisecondsSinceEpoch(candidates.first, isUtc: true);
    }

    for (final transition in transitions) {
      final nextOffset = location.timeZone(transition).offset.inMilliseconds;
      final previousOffset = location
          .timeZone(transition - 1)
          .offset
          .inMilliseconds;
      final localStart = transition + nextOffset;
      final previousLocalEnd = transition + previousOffset;
      if (wall >= previousLocalEnd && wall < localStart) {
        return DateTime.fromMillisecondsSinceEpoch(transition, isUtc: true);
      }
    }
    throw StateError('无法把 $date $time 解析到 $id');
  }

  DateTime wallTime(DateTime instant) {
    final utc = instant.toUtc().millisecondsSinceEpoch;
    final offset = location.timeZone(utc).offset.inMilliseconds;
    return DateTime.fromMillisecondsSinceEpoch(utc + offset, isUtc: true);
  }

  LocalDate localDate(DateTime instant) {
    final local = wallTime(instant);
    return LocalDate(local.year, local.month, local.day);
  }

  @override
  bool operator ==(Object other) => other is ZoneId && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}
