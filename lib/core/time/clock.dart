import 'package:clock/clock.dart';

/// Source of "now". Tests pass a [FixedClock]; production uses [SystemClock].
///
/// [SystemClock] reads `package:clock`, so `fakeAsync` can move it during tests.
abstract interface class Clock {
  DateTime now();
}

final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => clock.now().toUtc();
}

final class FixedClock implements Clock {
  FixedClock(DateTime instant) : instant = instant.toUtc();

  DateTime instant;

  @override
  DateTime now() => instant;
}
