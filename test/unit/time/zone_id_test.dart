import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/local_time.dart';
import 'package:studyflow/core/time/utc_instant.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('local dates reject impossible calendar days', () {
    expect(LocalDate.parse('2026-02-31'), isA<Failure<LocalDate, String>>());
    expect(LocalDate.parse('2026-12-18'), isA<Success<LocalDate, String>>());
    expect(
      (LocalDate.parse('2026-12-18') as Success<LocalDate, String>).value
          .addDays(20),
      LocalDate.parse('2027-01-07')
          .when(success: (value) => value, failure: (_) => null),
    );
  });

  test('utc instants keep milliseconds and accept the documented form', () {
    final parsed = UtcInstant.parse('2026-12-18T10:00:00Z');
    expect(parsed, isA<Success<DateTime, String>>());
    expect(
      UtcInstant.format((parsed as Success<DateTime, String>).value),
      '2026-12-18T10:00:00.000Z',
    );
    expect(
      UtcInstant.parse('2026-12-18 10:00'),
      isA<Failure<DateTime, String>>(),
    );
  });

  test('Shanghai wall time is a fixed offset', () {
    final resolved = ZoneId('Asia/Shanghai')
        .resolve(const LocalDate(2026, 12, 18), const LocalTime(20, 0));
    expect(resolved, DateTime.utc(2026, 12, 18, 12));
  });

  test('a missing New York time moves to the first valid instant', () {
    final resolved = ZoneId('America/New_York')
        .resolve(const LocalDate(2027, 3, 14), const LocalTime(2, 30));
    expect(resolved, DateTime.utc(2027, 3, 14, 7));
  });

  test('a repeated New York time uses the earlier instant once', () {
    final resolved = ZoneId('America/New_York')
        .resolve(const LocalDate(2027, 11, 7), const LocalTime(1, 30));
    expect(resolved, DateTime.utc(2027, 11, 7, 5, 30));
  });

  test('a 30 minute Lord Howe gap moves forward', () {
    tzdata.initializeTimeZones();
    final location = tz.getLocation('Australia/Lord_Howe');
    int? transition;
    for (var index = 1; index < location.transitionAt.length; index++) {
      final at = location.transitionAt[index];
      final before = location.timeZone(at - 1).offset.inMinutes;
      final after = location.timeZone(at).offset.inMinutes;
      if (after - before == 30 &&
          at > DateTime.utc(2026).millisecondsSinceEpoch) {
        transition = at;
        final missingWall = at + before * 60000 + 15 * 60000;
        final missing = DateTime.fromMillisecondsSinceEpoch(
          missingWall,
          isUtc: true,
        );
        final resolved = ZoneId('Australia/Lord_Howe').resolve(
          LocalDate(missing.year, missing.month, missing.day),
          LocalTime(missing.hour, missing.minute, missing.second),
        );
        expect(resolved.millisecondsSinceEpoch, transition);
        return;
      }
    }
    fail('没有找到 Lord Howe 的 30 分钟间隙');
  });
}
