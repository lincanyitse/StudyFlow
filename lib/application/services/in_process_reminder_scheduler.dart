import 'dart:async';

import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/reminder_planner.dart';
import 'package:studyflow/core/platform_capabilities/platform_capabilities.dart';
import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/domain/reminders/reminder_rule.dart';

abstract interface class ReminderScheduler {
  Future<ReminderCapabilities> getCapabilities();

  Future<PermissionState> requestPermission();

  Future<void> scheduleOneShot(ReminderOccurrence occurrence);

  Future<void> cancel(String localNotificationId);

  Future<void> rebuildSchedule(List<ReminderRule> rules);

  /// Fires when a scheduled occurrence becomes due (or is tapped by the user).
  Stream<ReminderOccurrence> get fires;

  Future<void> dispose();
}

/// Polls [Clock] every 30 seconds. A single long timer would drift across
/// sleep, so each check compares the current time with the pending instants.
final class InProcessReminderScheduler implements ReminderScheduler {
  InProcessReminderScheduler({
    required this._clock,
    required this._platform,
    ReminderExpander? expander,
  }) : _expander = expander ?? const ReminderExpander();

  final Clock _clock;
  final PlatformCapabilities _platform;
  final ReminderExpander _expander;
  final Map<String, ReminderOccurrence> _pending = {};
  final StreamController<ReminderOccurrence> _fires =
      StreamController<ReminderOccurrence>.broadcast();
  Timer? _timer;
  var _disposed = false;
  PermissionState _permission = PermissionState.unknown;
  DeviceReminderState _device = const DeviceReminderState();

  @override
  Stream<ReminderOccurrence> get fires => _fires.stream;

  DeviceReminderState get deviceState => _device;

  @override
  Future<ReminderCapabilities> getCapabilities() async {
    return ReminderCapabilities(platform: _platform, permission: _permission);
  }

  @override
  Future<PermissionState> requestPermission() async {
    _permission = _platform.canShowNotifications
        ? PermissionState.granted
        : PermissionState.unsupported;
    _device = _device.copyWith(permission: _permission);
    return _permission;
  }

  @override
  Future<void> scheduleOneShot(ReminderOccurrence occurrence) async {
    _pending[occurrence.localNotificationId] = occurrence;
    _ensurePolling();
  }

  @override
  Future<void> cancel(String localNotificationId) async {
    _pending.remove(localNotificationId);
  }

  @override
  Future<void> rebuildSchedule(List<ReminderRule> rules) async {
    final upcoming = _expander.expand(rules: rules, from: _clock.now());
    final change = planReminders(upcoming: upcoming, device: _device);
    for (final id in change.cancelIds) {
      await cancel(id);
    }
    for (final occurrence in change.schedule) {
      await scheduleOneShot(occurrence);
    }
    _device = applyScheduleChange(_device, change);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _timer?.cancel();
    await _fires.close();
  }

  void _ensurePolling() {
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => _poll());
  }

  void _poll() {
    final now = _clock.now();
    final due = _pending.entries
        .where((entry) => !entry.value.at.isAfter(now))
        .map((entry) => entry.key)
        .toList();
    for (final id in due) {
      final occurrence = _pending.remove(id);
      if (occurrence != null && !_fires.isClosed) {
        _fires.add(occurrence);
      }
    }
  }
}
