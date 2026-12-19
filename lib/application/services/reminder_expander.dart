import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/utc_instant.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';

/// One future notification expanded from a [ReminderRule].
final class ReminderOccurrence {
  const ReminderOccurrence({
    required this.ruleId,
    required this.at,
    required this.taskId,
    required this.goalId,
    required this.localNotificationId,
  });

  final String ruleId;
  final DateTime at;
  final String? taskId;
  final String? goalId;
  final String localNotificationId;

  String get occurrenceKey => '$ruleId|${UtcInstant.format(at)}';
}

const defaultReminderWindow = Duration(days: 14);
const defaultReminderCap = 50;

final class ReminderExpander {
  const ReminderExpander({
    this.window = defaultReminderWindow,
    this.maxCount = defaultReminderCap,
  });

  final Duration window;
  final int maxCount;

  List<ReminderOccurrence> expand({
    required Iterable<ReminderRule> rules,
    required DateTime from,
  }) {
    final start = from.toUtc();
    final until = start.add(window);
    final occurrences = <ReminderOccurrence>[];
    final zones = <String, ZoneId>{};
    for (final rule in rules) {
      if (!rule.enabled || rule.isDeleted) {
        continue;
      }
      final zone = zones.putIfAbsent(
        rule.timezone,
        () => ZoneId(rule.timezone),
      );
      final startDate = zone.localDate(start).addDays(-1);
      final endDate = zone.localDate(until).addDays(1);
      for (
        var date = startDate;
        date.compareTo(endDate) <= 0;
        date = date.addDays(1)
      ) {
        if (!_matches(rule, date)) {
          continue;
        }
        final at = zone.resolve(date, rule.timeOfDay);
        if (at.isBefore(start) || !at.isBefore(until)) {
          continue;
        }
        occurrences.add(
          ReminderOccurrence(
            ruleId: rule.id,
            at: at,
            taskId: rule.taskId,
            goalId: rule.goalId,
            localNotificationId: '',
          ),
        );
      }
    }
    occurrences.sort((left, right) {
      final time = left.at.compareTo(right.at);
      if (time != 0) {
        return time;
      }
      return left.ruleId.compareTo(right.ruleId);
    });
    final limited = occurrences.take(maxCount).toList();
    final used = <int>{};
    return [
      for (final occurrence in limited)
        ReminderOccurrence(
          ruleId: occurrence.ruleId,
          at: occurrence.at,
          taskId: occurrence.taskId,
          goalId: occurrence.goalId,
          localNotificationId: _assignId(occurrence.occurrenceKey, used),
        ),
    ];
  }

  bool _matches(ReminderRule rule, LocalDate date) {
    return switch (rule.repeat) {
      ReminderRepeat.once => rule.onDate == date,
      ReminderRepeat.daily => true,
      ReminderRepeat.weekly => rule.daysOfWeek.contains(
        DateTime.utc(date.year, date.month, date.day).weekday,
      ),
    };
  }

  String _assignId(String key, Set<int> used) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = (hash ^ unit) & 0xffffffff;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    var id = hash & 0x7fffffff;
    if (id == 0) {
      id = 1;
    }
    while (used.contains(id)) {
      id = (id + 1) & 0x7fffffff;
      if (id == 0) {
        id = 1;
      }
    }
    used.add(id);
    return id.toString();
  }
}
