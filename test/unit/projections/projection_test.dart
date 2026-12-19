import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/projections/study_projections.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/domain/review/review_algorithm.dart';
import 'package:studyflow/domain/review/review_event.dart';
import 'package:studyflow/domain/study_events/study_event.dart';

void main() {
  final zone = ZoneId('Asia/Shanghai');

  test('sm2-inspired-v1 follows the documented rating steps', () {
    final reviews = [
      _review('r1', ReviewRating.good, DateTime.utc(2026, 1, 1)),
      _review('r2', ReviewRating.good, DateTime.utc(2026, 1, 2)),
      _review('r3', ReviewRating.good, DateTime.utc(2026, 1, 8)),
      _review('r4', ReviewRating.easy, DateTime.utc(2026, 1, 23)),
      _review('r5', ReviewRating.again, DateTime.utc(2026, 3, 13)),
      _review('r6', ReviewRating.hard, DateTime.utc(2026, 3, 14)),
    ];
    final state = projectReviewState(reviews, zone);
    expect(state.intervalDays, 1);
    expect(state.streak, 0);
    expect(state.ease, 2.3);
    expect(state.dueOn, const LocalDate(2026, 3, 15));
    expect(state.unsupportedAlgorithm, isFalse);
  });

  test('an unknown algorithm version is kept but not applied', () {
    final state = projectReviewState([
      _review('known', ReviewRating.good, DateTime.utc(2026, 1, 1)),
      _review(
        'unknown',
        ReviewRating.easy,
        DateTime.utc(2026, 1, 2),
        algorithm: 'other',
      ),
    ], zone);
    expect(state.intervalDays, 1);
    expect(state.streak, 1);
    expect(state.unsupportedAlgorithm, isTrue);
  });

  test('shuffled and repeated events project to the same task state', () {
    final events = [
      _event('b', StudyEventType.taskCompleted, DateTime.utc(2026, 1, 2), 25),
      _event(
        'a',
        StudyEventType.taskReopened,
        DateTime.utc(2026, 1, 2),
        null,
        corrects: 'b',
      ),
      _event(
        'c',
        StudyEventType.manualDurationRecorded,
        DateTime.utc(2026, 1, 3),
        10,
      ),
      _event('d', StudyEventType.taskCompleted, DateTime.utc(2026, 1, 3, 1), 5),
    ];
    final expected = projectTask(events);
    for (var seed = 1; seed <= 20; seed++) {
      final shuffled = [...events, events.first]..shuffle(Random(seed));
      expect(projectTask(shuffled).progress, expected.progress);
      expect(projectTask(shuffled).minutes, expected.minutes);
    }
    expect(expected.progress, TaskProgress.completed);
    expect(expected.minutes, 15);
  });

  test('the same timestamp resolves by event id', () {
    final completedFirst = projectTask([
      _event('a', StudyEventType.taskCompleted, DateTime.utc(2026, 1, 1), 20),
      _event(
        'b',
        StudyEventType.taskReopened,
        DateTime.utc(2026, 1, 1),
        null,
        corrects: 'a',
      ),
    ]);
    final reopenedFirst = projectTask([
      _event(
        'a',
        StudyEventType.taskReopened,
        DateTime.utc(2026, 1, 1),
        null,
        corrects: 'b',
      ),
      _event('b', StudyEventType.taskCompleted, DateTime.utc(2026, 1, 1), 20),
    ]);
    expect(completedFirst.progress, TaskProgress.open);
    expect(completedFirst.minutes, 0);
    expect(reopenedFirst.progress, TaskProgress.completed);
    expect(reopenedFirst.minutes, 0);
  });

  test('a week boundary follows the zone, not UTC', () {
    final event = _event(
      'e',
      StudyEventType.manualDurationRecorded,
      DateTime.utc(2026, 12, 20, 16),
      30,
    );
    final shanghai = projectWeek(
      events: [event],
      anyDayInWeek: const LocalDate(2026, 12, 21),
      zone: ZoneId('Asia/Shanghai'),
    );
    final newYork = projectWeek(
      events: [event],
      anyDayInWeek: const LocalDate(2026, 12, 20),
      zone: ZoneId('America/New_York'),
    );
    expect(shanghai.weekStart, const LocalDate(2026, 12, 21));
    expect(shanghai.totalMinutes, 30);
    expect(newYork.weekStart, const LocalDate(2026, 12, 14));
    expect(newYork.totalMinutes, 30);
  });
}

ReviewEvent _review(
  String id,
  ReviewRating rating,
  DateTime at, {
  String algorithm = reviewAlgorithmVersion,
}) {
  return ReviewEvent(
    id: id,
    schemaVersion: 1,
    cardId: 'card',
    rating: rating,
    reviewedAt: at,
    algorithmVersion: algorithm,
    deviceId: 'device',
  );
}

StudyEvent _event(
  String id,
  StudyEventType type,
  DateTime at,
  int? minutes, {
  String? corrects,
}) {
  return StudyEvent(
    id: id,
    schemaVersion: 1,
    taskId: 'task',
    type: type,
    occurredAt: at,
    durationMinutes: minutes,
    note: null,
    deviceId: 'device',
    correctsEventId: corrects,
  );
}
