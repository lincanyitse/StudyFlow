import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/core/platform_capabilities/platform_capabilities.dart';

enum PermissionState { unknown, granted, denied, restricted, unsupported }

/// Notification registration that belongs to this device only.
/// It is not synced and is not part of a backup.
final class DeviceReminderState {
  const DeviceReminderState({
    this.enabled = true,
    this.permission = PermissionState.unknown,
    this.scheduleVersion = 0,
    this.notificationIds = const {},
  });

  final bool enabled;
  final PermissionState permission;
  final int scheduleVersion;
  final Map<String, String> notificationIds;

  DeviceReminderState copyWith({
    bool? enabled,
    PermissionState? permission,
    int? scheduleVersion,
    Map<String, String>? notificationIds,
  }) {
    return DeviceReminderState(
      enabled: enabled ?? this.enabled,
      permission: permission ?? this.permission,
      scheduleVersion: scheduleVersion ?? this.scheduleVersion,
      notificationIds: notificationIds ?? this.notificationIds,
    );
  }
}

final class ScheduleChange {
  const ScheduleChange({required this.schedule, required this.cancelIds});

  final List<ReminderOccurrence> schedule;
  final List<String> cancelIds;
}

final class ReminderCapabilities {
  const ReminderCapabilities({
    required this.platform,
    required this.permission,
  });

  final PlatformCapabilities platform;
  final PermissionState permission;

  bool get schedulingAvailable =>
      platform.hasSystemScheduleQueue && permission == PermissionState.granted;
}

ScheduleChange planReminders({
  required List<ReminderOccurrence> upcoming,
  required DeviceReminderState device,
}) {
  if (!device.enabled) {
    return ScheduleChange(
      schedule: const [],
      cancelIds: device.notificationIds.values.toList()..sort(),
    );
  }
  final nextKeys = {for (final item in upcoming) item.occurrenceKey};
  final cancel = <String>[
    for (final entry in device.notificationIds.entries)
      if (!nextKeys.contains(entry.key)) entry.value,
  ]..sort();
  final schedule = [
    for (final item in upcoming)
      if (!device.notificationIds.containsKey(item.occurrenceKey)) item,
  ];
  return ScheduleChange(schedule: schedule, cancelIds: cancel);
}

DeviceReminderState applyScheduleChange(
  DeviceReminderState device,
  ScheduleChange change,
) {
  final ids = <String, String>{
    for (final entry in device.notificationIds.entries)
      if (!change.cancelIds.contains(entry.value)) entry.key: entry.value,
    for (final item in change.schedule)
      item.occurrenceKey: item.localNotificationId,
  };
  return device.copyWith(
    notificationIds: Map.unmodifiable(ids),
    scheduleVersion: device.scheduleVersion + 1,
  );
}
